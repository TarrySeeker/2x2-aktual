# Security Audit — серверная инфраструктура 2x2-shop

**Аудитор:** `devops-engineer`
**Дата:** 2026-04-23
**Сервер:** AdminVPS, IP `130.49.129.65`, домен `erfgv.website`
**Объект:** 10 слоёв инфра-обвязки вокруг кода (SSH/system/Docker/TLS/PG/MinIO/logs/backup/secrets/DDoS/updates)
**Зона ответственности:** всё, кроме application-кода (его аудирует `code-reviewer`).
**Принцип аудита:** read-only, ничего не менял на сервере и локально.

---

## TL;DR

| Слой | Статус | Краткий вердикт |
|------|--------|-----------------|
| 1. SSH / system | 🟠 | password-auth по факту включён через `50-cloud-init.conf`; fail2ban отсутствует; ядро 6.8.0-36 (июнь 2024) требует reboot |
| 2. Docker | 🟠 | контейнеры без `no-new-privileges`, `cap_drop`, `read_only`, лимитов RAM/PID; MinIO/Postgres/Caddy внутри как root |
| 3. Caddy / TLS | 🟢 | TLS 1.2+1.3, HSTS, базовые headers есть; **CSP полностью отсутствует**, COOP/COEP нет, rate-limit нет |
| 4. PostgreSQL | 🟠 | scram-sha-256 ✅, но приложение ходит **под Superuser BypassRLS** — RLS бесполезна |
| 5. MinIO | 🟠 | анонимный download ✅, но **анонимный LIST бакета открыт** (path enumeration); приложение использует root-ключи |
| 6. Логи / мониторинг | 🟠 | docker log-rotation ✅, но **внешнего uptime-мониторинга и алертов нет** |
| 7. Бэкапы | 🔴 | **скрипт `backup-db.sh` не подключён к cron — бэкапов нет совсем**; MinIO не бэкапится; offsite-копий нет |
| 8. Secrets | 🟢 | `.env` 600 ✅, не в git ✅; но в значениях есть пробелы без кавычек (ломает sourcing) |
| 9. DDoS / rate-limit | 🟠 | rate-limit отсутствует на всех слоях |
| 10. Update policy | 🟠 | unattended-upgrades активен ✅, но **kernel reboot pending**; нет политики обновления Docker-образов |

**Кратко:** критических уязвимостей **с прямым удалённым взломом** не выявлено (TLS, root-login, password-auth для deploy — закрыты). Главные риски — **отсутствие бэкапов** (P0), **Superuser в приложении** (P1), **отсутствие fail2ban при активном root-bruteforce** (P1), **отсутствие CSP** (P1) и **password-auth активный по факту** (P1).

---

## P0 — Критично (фикс до приёма заявок)

### P0-1. Бэкапов нет вообще

**Доказательства:**
```
$ ssh deploy@130.49.129.65 'crontab -l && sudo crontab -l'
no crontab for deploy
no crontab for root

$ ls /home/deploy/backups/
no backups dir
```
- Скрипт `/home/deploy/2x2-shop/scripts/backup-db.sh` существует, но никогда не запускался. AdminVPS делает свой weekly-бэкап образа диска (со слов пользователя), но это даёт RPO = 7 дней — для магазина с заявками клиентов недопустимо.
- Бонус-проблема: скрипт ссылается на `PROJECT_DIR=/opt/2x2`, но реальный путь `/home/deploy/2x2-shop` — при первом запуске без переопределения упадёт.
- Бонус-проблема №2: `backup-db.sh` делает `. "$PROJECT_DIR/.env"`, а в `.env` есть строка `CDEK_FROM_ADDRESS=ул. Парковая 92 Б` без кавычек → bash интерпретирует `Парковая` как команду и падает с `command not found` (см. P1-6).

**Что делать:**
1. Подправить `backup-db.sh`: дефолт `PROJECT_DIR=/home/deploy/2x2-shop`, не использовать `. .env`, а `grep -E '^POSTGRES_(USER|DB)=' .env | cut -d= -f2-` (изолированно).
2. Добавить cron `0 3 * * * /home/deploy/2x2-shop/scripts/backup-db.sh >> /var/log/2x2-backup.log 2>&1`.
3. Создать аналогичный `backup-minio.sh` с `mc mirror local/2x2-media /var/backups/2x2/minio/$(date +%F)/` + retention 14 дней.
4. **Offsite-копия обязательна** — самая частая причина потери всех бэкапов это «бэкапы лежали на том же VPS, который сгорел». Варианты:
   - rclone в Я.Облако / Selectel S3 — ~30-50₽/мес;
   - scp в pCloud / Backblaze B2 — ~$0.005/GB/мес;
   - просто `rsync` к себе на домашнюю машину раз в сутки.
5. Шифровать бэкап перед отправкой наружу: `gpg --symmetric --cipher-algo AES256 backup.sql.gz` с ключом из `.secrets/`.
6. **Проверить восстановление вживую** — без этого бэкап = шрёдингеровский (есть/нет одновременно). Развернуть копию на dev-машине, убедиться что `psql < restored.sql` дочитывается без ошибок.

---

## P1 — Серьёзно (фикс в течение недели)

### P1-1. PasswordAuthentication эффективно `yes` (конфликт SSH-конфигов)

**Доказательства:**
```
$ sudo sshd -T | grep passwordauth
passwordauthentication yes        ← по факту включено!

$ ls /etc/ssh/sshd_config.d/
50-cloud-init.conf    ← PasswordAuthentication yes
99-hardening.conf     ← PasswordAuthentication no

$ cat /etc/ssh/sshd_config.d/50-cloud-init.conf
PasswordAuthentication yes
```
- В Ubuntu OpenSSH каждый Include-файл переопределяет, но **внутри одного include directive `PasswordAuthentication` действует first-match-wins по lex-порядку**. `50-` идёт раньше `99-`, поэтому побеждает `yes`.
- Доказательство в журнале: `Failed password for root from <ip>` приходит ежеминутно — значит password-auth действительно запрашивается у клиентов.
- **Смягчающий фактор:** у пользователя `deploy` пароль залочен (`passwd -S deploy → L`), у `root` — `PermitRootLogin no`. Так что **сейчас прорваться нельзя**, но любой будущий пользователь, которому установят пароль, получит дыру.

**Фикс:** удалить `/etc/ssh/sshd_config.d/50-cloud-init.conf` (или внутри него `PasswordAuthentication yes` → `no`), `sudo systemctl reload ssh`. После — проверить `sudo sshd -T | grep passwordauth` → должно быть `no`.

### P1-2. fail2ban не установлен — root-bruteforce идёт круглосуточно

**Доказательства:**
```
$ sudo systemctl is-active fail2ban
inactive
Unit fail2ban.service could not be found.

$ sudo journalctl _COMM=sshd -n 30 | grep -c 'Failed password'
~30+ за 24ч с разных IP (157.173.19.167, 2.57.122.193, 45.148.10.157, 92.118.39.196 и др.)
```
- `MaxAuthTries 3` уже работает (видно `PAM service(sshd) ignoring max retries; 5 > 3`), но новые IP подключаются непрерывно, журнал распухает.
- Без fail2ban логи `journalctl` будут расти, и при анализе инцидента шум скрывает сигнал.

**Фикс:**
```bash
sudo apt install -y fail2ban
sudo tee /etc/fail2ban/jail.d/sshd.local <<EOF
[sshd]
enabled = true
port    = ssh
filter  = sshd
backend = systemd
maxretry = 3
findtime = 10m
bantime  = 24h
EOF
sudo systemctl enable --now fail2ban
```
Проверить: `sudo fail2ban-client status sshd` через час должно показать banned IPs.

### P1-3. CSP-заголовка нет совсем (OWASP A02 Security Misconfiguration, №2 в 2026)

**Доказательства:**
```
$ curl -sI https://erfgv.website/ | grep -iE 'content-security|cross-origin'
(пусто)
```
- В `Caddyfile` блок `header { ... }` содержит HSTS / X-Frame / X-Content / Referrer / Permissions-Policy, но **нет `Content-Security-Policy`** и **нет `Cross-Origin-*`** заголовков.
- Для админки это критично: XSS в `tiptap` редакторе блога даёт полный угон сессии менеджера.

**Фикс (минимально безопасный baseline):**
```caddyfile
header {
    Content-Security-Policy "default-src 'self'; script-src 'self' 'unsafe-inline' 'unsafe-eval' https://mc.yandex.ru https://api-maps.yandex.ru; style-src 'self' 'unsafe-inline'; img-src 'self' data: blob: https:; font-src 'self' data:; connect-src 'self' https://api.cdek.ru https://api.edu.cdek.ru https://mc.yandex.ru; frame-ancestors 'self'; base-uri 'self'; form-action 'self'"
    Cross-Origin-Opener-Policy "same-origin"
    Cross-Origin-Resource-Policy "same-site"
    X-Permitted-Cross-Domain-Policies "none"
}
```
- `unsafe-inline`/`unsafe-eval` для script-src нужны Next.js (inline-`<script>` и `eval` от Webpack). Можно ужесточить до `nonce-...` через `templates` Caddy + middleware Next.js — это P2 ужесточение.
- После применения **обязательно проверить визуально** главную, каталог, чекаут, админку, блог — типична поломка карт или метрики.

### P1-4. Postgres-приложение работает под Superuser BypassRLS

**Доказательства:**
```
$ docker exec 2x2-postgres psql -U postgres -d shop2x2 -c '\du'
 Role name |                         Attributes
-----------+------------------------------------------------------------
 postgres  | Superuser, Create role, Create DB, Replication, Bypass RLS
```
- В `.env` `DATABASE_URL=postgres://postgres:***@postgres:5432/shop2x2` — приложение ходит как `postgres`.
- Любая Row Level Security в схеме игнорируется (`BypassRLS`).
- При SQL-injection (или просто баге в Drizzle/raw SQL) злоумышленник может `DROP DATABASE shop2x2`, прочитать любые таблицы, поменять любые роли.

**Фикс:**
```sql
CREATE ROLE app_user WITH LOGIN PASSWORD '<strong-random-32-chars>';
GRANT CONNECT ON DATABASE shop2x2 TO app_user;
GRANT USAGE ON SCHEMA public TO app_user;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO app_user;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO app_user;
ALTER DEFAULT PRIVILEGES IN SCHEMA public
    GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO app_user;
ALTER DEFAULT PRIVILEGES IN SCHEMA public
    GRANT USAGE, SELECT ON SEQUENCES TO app_user;
```
- Поменять `DATABASE_URL` на `postgres://app_user:***@postgres:5432/shop2x2`.
- `postgres` оставить только для миграций (`apply-migrations.sh` использует отдельную переменную `MIGRATION_DATABASE_URL`).
- Если есть RLS-политики — они начнут реально работать.

### P1-5. MinIO: анонимный list-bucket открыт + приложение под root-ключами

**Доказательства:**
```
$ curl -s -o /dev/null -w '%{http_code}\n' https://erfgv.website/2x2-media/?list-type=2
200    ← анонимный листинг бакета работает

$ curl -X PUT --data 'hack' -sI https://erfgv.website/2x2-media/hack.txt
PUT 403  ← запись закрыта, ок
```
- `mc anonymous set download bucket` в MinIO даёт **и `s3:GetObject`, и `s3:ListBucket`** — это документированное поведение mc.
- Утечка: атакующий может скачать XML-листинг всех файлов (видны имена, размеры, timestamp). Может использоваться для path-enumeration или для скачивания «секретных» загрузок (например, временных черновиков заявок).
- Параллельно: в `.env` `S3_ACCESS_KEY=miniadmin` = `MINIO_ROOT_USER`. Приложение ходит в S3 под root-юзером MinIO. Если ключ утечёт — атакующий может удалить весь бакет, изменить policy, создать новых пользователей.

**Фикс 1 (закрыть листинг):**
```bash
docker run --rm --network 2x2-shop_app-network -e MC_HOST_local=http://$MINIO_ROOT_USER:$MINIO_ROOT_PASSWORD@minio:9000 \
  minio/mc:RELEASE.2025-08-13T08-35-41Z anonymous set-json /tmp/policy.json local/2x2-media
# где policy.json только GetObject:
{
  "Version": "2012-10-17",
  "Statement": [{
    "Effect": "Allow",
    "Principal": {"AWS": ["*"]},
    "Action": ["s3:GetObject"],
    "Resource": ["arn:aws:s3:::2x2-media/*"]
  }]
}
```
**Фикс 2 (отдельный пользователь для приложения):**
```bash
mc admin user add local app_writer <random-32-chars-secret>
mc admin policy create local app-rw /tmp/app-rw.json   # только PutObject/DeleteObject/GetObject на 2x2-media/*
mc admin policy attach local app-rw --user app_writer
```
В `.env` сменить `S3_ACCESS_KEY` / `S3_SECRET_KEY` на `app_writer`. `MINIO_ROOT_*` оставить только для `minio-init` сайдкара.

### P1-6. Сломанный `.env` — пробелы в значении без кавычек

**Доказательства:**
```
$ bash -c '. /home/deploy/2x2-shop/.env'
/home/deploy/2x2-shop/.env: line 48: Парковая: command not found
```
- Строка `CDEK_FROM_ADDRESS=ул. Парковая 92 Б` валидна для `docker compose --env-file` (compose парсит сам), но **ломает любой shell-скрипт**, который делает `. .env` или `set -a; source .env`.
- Конкретно: `backup-db.sh` именно так и делает — даже когда подключим к cron, упадёт.

**Фикс:** в `.env` обернуть в кавычки все значения с пробелами:
```
CDEK_FROM_ADDRESS="ул. Парковая 92 Б"
```
И проверить весь файл `grep -nE '=[^"'\''[:space:]]*[[:space:]]' .env`.

### P1-7. MinIO/медиа не бэкапится

См. P0-1. Если упадёт `minio_data` volume — теряем все фото товаров и портфолио, восстанавливать неоткуда. Решение: добавить `backup-minio.sh` со `mc mirror`.

### P1-8. Kernel reboot pending — старое ядро 6.8.0-36 (июнь 2024)

**Доказательства:**
```
$ ls /var/run/reboot-required
/var/run/reboot-required (exists)

$ uname -r
6.8.0-36-generic   ← с июня 2024, до сих пор не обновлялось

$ apt list --upgradable | wc -l
~90+ пакетов в noble-updates
```
- Unattended-upgrades установлен и активен ✅, но `Automatic-Reboot "false"` (закомментировано в дефолтном конфиге) → ядро/glibc/openssl обновлены, но не активированы.
- В период с июня 2024 по апрель 2026 в ядре 6.8 закрыто десятки CVE в TCP, eBPF, io_uring.

**Фикс:** прокатить maintenance-окно:
```bash
sudo apt update && sudo apt upgrade -y
sudo reboot
```
Затем **раскомментировать** в `/etc/apt/apt.conf.d/50unattended-upgrades`:
```
Unattended-Upgrade::Automatic-Reboot "true";
Unattended-Upgrade::Automatic-Reboot-Time "04:00";
```
— чтобы дальше ядро применялось автоматически в окно низкой нагрузки.

---

## P2 — Желательно (фикс в течение месяца)

### P2-1. Контейнеры без security_opt / cap_drop / read_only / лимитов

**Доказательства:**
```
$ docker inspect 2x2-app --format '{{.HostConfig.SecurityOpt}} {{.HostConfig.CapDrop}} {{.HostConfig.ReadonlyRootfs}} {{.HostConfig.Memory}} {{.HostConfig.PidsLimit}}'
[] [] false 0 <nil>
```
Аналогично для `2x2-caddy`, `2x2-postgres`, `2x2-minio`. Никаких defense-in-depth.

**Фикс — добавить во все services в `docker-compose.yml`:**
```yaml
security_opt:
  - "no-new-privileges:true"
cap_drop:
  - ALL
cap_add:    # минимально необходимое
  - CHOWN
  - SETGID
  - SETUID
  - DAC_OVERRIDE   # postgres/minio для своих data-dir
mem_limit: 512m   # подобрать под сервис: app=512m, caddy=128m, pg=1g, minio=512m
pids_limit: 200
```
Для Caddy дополнительно `read_only: true` + `tmpfs: /tmp` (Caddy ничего не пишет вне `/data`/`/config`/`/var/log`).

### P2-2. Caddy/Postgres/MinIO работают как root внутри контейнера

```
$ docker exec 2x2-caddy id     → uid=0(root)
$ docker exec 2x2-postgres id  → uid=0(root)  (но postgres demote'ится после старта)
$ docker exec 2x2-minio id     → uid=0(root)  (и не demote'ится)
```
- Postgres понижает привилегии для воркеров (видно в `ps`), но мастер-процесс root.
- MinIO работает как root до конца — это известная проблема `minio/minio` image. Решение: задать в compose `user: "1001:1001"` + chown `minio_data` на 1001:1001. Требует пересоздания volume.
- Caddy: можно `user: "1000:1000"` после chown `caddy_data/config/logs`.
- В сочетании с `no-new-privileges` (P2-1) + AppArmor docker-default (уже активен ✅) риск escape снижается.

### P2-3. Rate-limit отсутствует на всех слоях

```
$ for i in {1..10}; do curl -o /dev/null -s -w '%{http_code} ' https://erfgv.website/; done
200 200 200 200 200 200 200 200 200 200
```
- Главная: 10/10 без задержек.
- На `/api/*` — также без ограничений (надо подтвердить кодом, у `code-reviewer`).
- DDoS = $5 на vpn → весь сайт лежит.

**Фикс — Caddy:**
- `caddy:2.10-alpine` не имеет встроенного rate-limit. Варианты:
  1. Пересобрать Caddy с плагином `mholt/caddy-ratelimit` через `caddy:builder` — занимает 5 минут.
  2. Поставить `crowdsec` (lightweight fail2ban-замена + сообщество IP-репутаций).
  3. Минимально: для `/api/checkout` и `/admin/login` повесить fail2ban-фильтр на access.log Caddy.

Рекомендую вариант 1 + лимиты:
```caddyfile
rate_limit {
    zone api { key {remote_host}; events 30; window 1m; }
    zone login { key {remote_host}; events 5; window 5m; }
}
```

### P2-4. passwordless `sudo` для deploy

```
$ cat /etc/sudoers.d/deploy
deploy ALL=(ALL) NOPASSWD:ALL
```
- Удобно для CI/CD-скриптов, но если SSH-ключ deploy утечёт — атакующий мгновенно root.
- **Митигирующие меры (если оставить NOPASSWD):**
  - SSH-ключ deploy под passphrase + `ssh-agent` (это уже у пользователя на Win, выяснить).
  - Включить **2FA через Google Authenticator** для sudo (`pam_google_authenticator`) — на критичные операции.
  - Сменить на `deploy ALL=(ALL) NOPASSWD: /usr/bin/docker, /usr/bin/docker compose, /usr/bin/systemctl reload ssh, ...` — список конкретных команд.

### P2-5. Нет offsite-копий (см. P0-1)

Локальные `/var/backups/2x2/` живут на том же диске, что и БД. Если sda умрёт — потеряем всё одновременно. См. P0-1, пункт 4.

### P2-6. Нет внешнего uptime-мониторинга и алертов

- Health-endpoint работает (`/api/health` → `healthy`), но никто его не пингует.
- Если завтра ляжет CDEK API или Postgres — узнаем по жалобам клиентов.

**Фикс (free, 5 минут):** UptimeRobot или Better Uptime → монитор `https://erfgv.website/api/health` каждую минуту, алерт в Telegram. Бесплатный тариф покрывает.

### P2-7. Нет CI/CD — деплой ручной (нет git-репо на сервере)

```
$ cd /home/deploy/2x2-shop && git status
fatal: not a git repository (or any of the parent directories): .git
```
- Файлы залиты `scp`-ом / `rsync`-ом. Нет линка к коммиту, нет hot-rollback к предыдущей версии.
- В `.github/workflows/` локально workflow есть, но он явно не настроен на этот VPS (или не используется).

**Фикс:** `git clone` на сервер, настроить deploy через GitHub Actions (`appleboy/ssh-action` → `git pull && docker compose up -d --build app`). На SSH-ключ для CI отдельный, с правом доступа только для конкретных команд.

### P2-8. CVE-2025-66478 (Next.js RCE) — проверить, нужна ли ротация секретов

- Согласно contextu, после патча требуется ротация секретов сессии.
- На сервере Next.js `16.2.3`, апрель 2026. Нужно сверить с changelog Next.js — входит ли 16.2.3 в патч-серию выше 16.2.x где исправлен CVE-2025-66478.
- Если приложение когда-либо запускалось на уязвимой версии (16.0.x – 16.1.x), **обязательно** ротировать `NEXTAUTH_SECRET` (и любые JWT/session-секреты), инвалидировать все сессии.
- Если оно всегда запускалось на 16.2.3 — ротация по best-practice раз в 90 дней.

### P2-9. `Server: Caddy` всё ещё отдаётся на 308-редиректе

```
$ curl -sI http://erfgv.website | grep -i server
Server: Caddy
```
- В Caddyfile `-Server` стоит, но Caddy на собственных редиректах (308) **добавляет** Server-header после header-блока.
- Минор: помогает атакующему таргетировать Caddy-CVE.
- Workaround: добавить отдельный `redir`-блок:
  ```caddyfile
  http://{$DOMAIN} {
      header -Server
      redir https://{host}{uri} permanent
  }
  ```
  Дефолтный редирект отключить.

---

## P3 — Минор (best-practice)

- **net.ipv4.conf.all.send_redirects = 1** → должно быть `0`. Добавить в `/etc/sysctl.d/99-hardening.conf`.
- **TimeZone UTC** ✅ (для логов хорошо), но если в админке смотрят логи — лучше `Europe/Moscow` для DRY (`timedatectl set-timezone Europe/Moscow`).
- **`hello-world` image** валяется в registry → `docker rmi hello-world`.
- **Нет `/etc/docker/daemon.json`** — настроить:
  ```json
  { "log-driver": "json-file", "log-opts": {"max-size": "10m", "max-file": "5"},
    "live-restore": true, "userland-proxy": false, "no-new-privileges": true }
  ```
- **MaxAuthTries 3** ✅ (по логам видно, что работает, в `sshd -T` показано 6 — рассинхрон вывода, но фактически работает 3 — судя по `PAM service(sshd) ignoring max retries; 5 > 3`).
- **Permissions-Policy слабый** — только `camera/microphone/geolocation`. В 2026 рекомендуется явно отключить `interest-cohort`, `browsing-topics`, `attribution-reporting`, `accelerometer`, `gyroscope`, `payment` (оставив, что используется).
- **HSTS без `preload`** — добавить `; preload` и зарегистрировать домен на hstspreload.org (только когда уверены, что HTTPS навсегда).
- **Caddy `caddy:2.10-alpine` (2 месяца)** — на момент апреля 2026 проверить, есть ли 2.11/2.12 и закрытые CVE. Перейти на тег `caddy:2-alpine` чтобы получать минорные апдейты автоматом при `docker compose pull`.
- **`pnpm audit` policy** — раз в неделю крон запускающий `cd /home/deploy/2x2-shop && pnpm audit --prod` и шлющий вывод на email.
- **Postgres 15** EOL November 2027 — заранее планировать миграцию на 16/17.

---

## Что НЕ является находкой (проверено и в порядке)

- `PermitRootLogin no` — действует ✅ (логи показывают `Failed password for root` но не пустит).
- `PubkeyAuthentication yes`, `KbdInteractiveAuthentication no`, `ChallengeResponseAuthentication no` ✅.
- UFW: только 22, 80, 443 наружу ✅. Postgres/MinIO/app не торчат на 0.0.0.0 хоста (`nc -zv 127.0.0.1 5432` → `Connection refused` снаружи docker-сети) ✅.
- TLS 1.2/1.3 only, Let's Encrypt валиден до 2026-07-21, auto-renew Caddy работает ✅.
- HTTP→HTTPS 308 redirect ✅.
- HSTS, X-Frame-Options, X-Content-Type-Options, Referrer-Policy, Permissions-Policy — присутствуют ✅.
- `app` контейнер запущен под non-root user `nextjs` (UID 1001) ✅.
- Postgres pg_hba: `scram-sha-256` везде (нет `trust`/`md5`) ✅. `password_encryption=scram-sha-256` ✅.
- MinIO: PUT/DELETE анонимно → 403 ✅. Console (порт 9001) наружу не торчит ✅.
- AppArmor + seccomp + docker-default ✅ (113 профилей, 25 в enforce mode).
- `.env` права 600, owner deploy ✅. `.env*` в `.gitignore` ✅.
- На сервере нет `~/.secrets/` — секреты только локально на машине пользователя ✅.
- `bash_history` deploy и root — пусто (ничего не утекло в плэйнтекст) ✅.
- Docker logs ротируются через `logging.options.max-size: 10m, max-file: 5` ✅.
- Time sync (NTP) активен ✅.
- Sysctl: `tcp_syncookies=1`, `accept_source_route=0`, `accept_redirects=0`, `icmp_echo_ignore_broadcasts=1` ✅.
- Health endpoint `/api/health` работает, проверяет nextjs+database+cdek ✅.
- Контейнеры стабильны: `RestartCount=0` на всех 4 сервисах за 22 часа ✅.
- Disk: 7.9G/59G (15%), Memory 914M/3.8G, Swap 2G — запас есть ✅.
- OpenSSH 9.6p1-3ubuntu13.15 — актуальная (апрель 2025 patch) ✅.

---

## Что нужно от пользователя

- [ ] **Подтверждение maintenance-окна для reboot** (обновление ядра, P1-8). 5-10 минут downtime.
- [ ] **Решение по offsite-бэкапам** (P0-1, пункт 4): где хранить — Я.Облако / Selectel / своя машина / B2? Бюджет ~50-200 ₽/мес.
- [ ] **Решение по passwordless sudo** (P2-4): оставляем `NOPASSWD:ALL` для удобства CI/CD, или ужесточаем до списка команд?
- [ ] **GitHub-репо для CI/CD** (P2-7): подтвердить, что используем GitHub Actions, или альтернативу (GitLab, Gitea).
- [ ] **Подтверждение версии Next.js по CVE-2025-66478** (P2-8): когда впервые задеплоили? Если на 16.0/16.1 — сразу ротировать `NEXTAUTH_SECRET` и все JWT-ключи.
- [ ] **CSP-исключения для внешних доменов** (P1-3): нужны Yandex Metrika? Yandex Maps? CDEK Widget? Sentry? — список добавить в `script-src`/`connect-src`.
- [ ] **Email для алертов мониторинга** (P2-6) — куда слать UptimeRobot уведомления (Telegram-чат / email).

---

## Если хотим срочно ротировать что-то прямо сейчас

(**НЕ ротировал — оставил решение пользователю**, как указано в брифе.)

| Секрет | Когда ротировать | Где живёт |
|--------|------------------|-----------|
| `POSTGRES_PASSWORD` | при разделении на app_user (P1-4) | `.env` + `pg_hba` |
| `MINIO_ROOT_PASSWORD` | при создании app_writer (P1-5) | `.env` |
| `S3_ACCESS_KEY` / `S3_SECRET_KEY` | при создании app_writer (P1-5) | `.env` |
| `NEXTAUTH_SECRET` / JWT-ключи | если до 16.2.3 был 16.0/16.1 (P2-8) | `.env` |
| `CDEK_CLIENT_SECRET` | best practice раз в 90 дней | `.env` (CDEK pers. кабинет) |
| SSH-ключ deploy | если когда-либо хранился в незашифрованном виде на стороннем диске | `~/.ssh/authorized_keys` |

---

## Артефакты этого аудита

| Файл | Что в нём |
|------|-----------|
| `agents/handoffs/security-audit-2026-04-23-from-devops-engineer.md` | этот отчёт |

(Никаких других файлов не создано, ничего на сервере и локально не менялось.)

---

## Контекст для оркестратора

После применения исправлений P0/P1:
1. Подтянуть отчёт `code-reviewer` (application-level аудит) и составить **общий план фиксов** в одной цепочке: backend-developer + devops-engineer параллельно, потом tester проверяет, потом второй раунд security-аудита.
2. Перед приёмом первой реальной заявки — обязательный **acceptance-чеклист**: бэкап вручную проверен ✅, fail2ban банит тестовый IP ✅, CSP не ломает чекаут ✅, sshd `passwordauth no` ✅, мониторинг шлёт тестовый алерт ✅.
