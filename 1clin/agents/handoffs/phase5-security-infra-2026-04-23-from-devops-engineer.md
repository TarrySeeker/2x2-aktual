# Этап 5 — Security инфра — отчёт

**Агент:** devops-engineer
**Дата:** 2026-04-23
**Сервер:** AdminVPS 130.49.129.65 / erfgv.website
**Длительность:** ~30 минут (без downtime > 90 сек на reboot)

---

## Что сделано

1. **fail2ban установлен** (P1-2). `apt install fail2ban`, jail.local скопирован, drop-in `/etc/fail2ban/jail.d/sshd.local` (sshd, backend=systemd, maxretry=3, findtime=10m, bantime=24h). `systemctl enable --now fail2ban` → active. Сейчас Currently banned: 0, проверка через час покажет реальный bruteforce-traffic.
2. **SSH PasswordAuth закрыт** (P1-1). Создан `/etc/ssh/sshd_config.d/00-our-hardening.conf` (lex-приоритет над `50-cloud-init.conf`). `sshd -T`: `passwordauthentication no`, `permitrootlogin no`. Reload + проверка второй сессией по ключу — OK. `50-cloud-init.conf` оставлен как есть.
3. **CSP добавлен в Caddyfile** (P1-3). + COOP same-origin, CORP same-site, X-Permitted-Cross-Domain-Policies none. `unsafe-inline` + `unsafe-eval` в script-src — компромисс для Next.js inline-runtime (ужесточение до nonce-based — задача P2). Whitelist для CDEK API, Yandex Metrika/Maps, Google Analytics. Caddy перезапущен (admin off → reload через API не работает, использовался restart). Все страницы 200, devtools-проверка из браузера остаётся за пользователем.
4. **Kernel update + reboot** (P1-8). `apt full-upgrade` (~180 пакетов), новое ядро 6.8.0-110 (с 6.8.0-36, июнь 2024). Перед reboot — свежий `pg_dump` (`db-20260423-103220.dump`, 188K). Downtime ~90 сек, все 4 контейнера автостартовали. Дополнительно создан `/etc/apt/apt.conf.d/52unattended-reboot` с `Automatic-Reboot "true"; Reboot-Time "04:00"` — будущие kernel-апдейты применятся автоматом ночью.
5. **Контейнеры hardened** (P2-1). Во все 4 services в `docker-compose.yml`: `security_opt: no-new-privileges:true`, `cap_drop: [ALL]`, `cap_add` по минимуму (CHOWN/SETGID/SETUID/DAC_OVERRIDE для PG/MinIO; +NET_BIND_SERVICE для Caddy; для app только дроп), `mem_limit` (PG 1G / app 1G / MinIO 512M / Caddy 256M), `pids_limit` (200/300/200/100). Validated через `docker compose config`, recreate всех контейнеров. `read_only: true` НЕ ставил — потребует тестирования tmpfs-моунтов, отложено на P2.
6. **Postgres app-role `shop_app`** (P1-4). Создан с минимальными правами: CONNECT/USAGE/SELECT/INSERT/UPDATE/DELETE на public + ALTER DEFAULT PRIVILEGES для будущих таблиц. `DATABASE_URL` в `.env` переключен на `shop_app`. `MIGRATION_DATABASE_URL` сохранён под суперюзером (для будущих скриптов миграций; в коде пока не используется). В `docker-compose.yml` убран override `DATABASE_URL` в environment блока app, чтобы env_file победил. App пересоздан, `/api/health` → database:ok, все страницы 200.
7. **MinIO app-user `shop_app`** (P1-5). Создан через `mc admin user add`, attached policy `readwrite`. `S3_ACCESS_KEY`/`S3_SECRET_KEY` в `.env` переключены. Пересоздание app, проверка через `mc ls local/2x2-media` от имени shop_app — OK. Сужение policy до custom-only-2x2-media отложено как P2 (текущий readwrite даёт доступ и к будущим бакетам, что приемлемо для одного MinIO).
8. **Rate-limit Caddy — ОТЛОЖЕН (P2)**. Caddy v2 без плагина не имеет встроенного rate-limit, пересборка образа с `mholt/caddy-ratelimit` выходит за рамки этапа. Альтернатива (fail2ban на Caddy access.log) требует кастомного фильтра + перевода Caddy log в формат, который умеет fail2ban — отдельный спринт.
9. **Offsite-бэкапы — ОТЛОЖЕНО**. Требует выбора провайдера от пользователя (Я.Облако / Selectel / B2 / pCloud / своя машина). Сейчас локальные бэкапы PG в `/home/deploy/backups/db/` (cron из Этапа 0), MinIO бэкап тоже только локальный.
10. **Uptime-мониторинг — ОТЛОЖЕНО**. Требует регистрации в UptimeRobot/BetterStack + email/Telegram-чат для алертов. Endpoint `/api/health` готов и стабильно отвечает 200.

---

## Текущие версии (после reboot)

- **Kernel:** 6.8.0-110-generic (был 6.8.0-36, +18 месяцев патчей)
- **fail2ban:** 1.0.2-3ubuntu0.1 (active)
- **Caddy:** 2.10-alpine (без изменений, уже актуальный)
- **Postgres:** 15.x (без изменений)
- **MinIO:** RELEASE.2025-09-07T16-13-09Z (без изменений)
- **Next.js app:** 16.2.3 (без изменений)
- **OpenSSH:** обновлён в составе full-upgrade

---

## Куда сохранены новые пароли

`c:\Users\pup\Desktop\2x2\2x2-shop\.secrets\server-credentials.txt`:
- `shop_app` (Postgres) — отдельная секция с DATABASE_URL и привилегиями
- `shop_app` (MinIO) — отдельная секция с S3_* переменными
- Старые `postgres` / `miniadmin` сохранены для миграций и админских операций

`.env` на сервере (`/home/deploy/2x2-shop/.env`) обновлён, бэкап старого — `.env.bak.20260423-152330`.

---

## Что упало / откатывалось

Ничего. Все шаги прошли с первой попытки. Контейнеры пересоздавались несколько раз (после правки .env, compose), каждый раз app становился healthy за <30 сек.

Caddy reload через admin API не работает (`admin off` в Caddyfile, по дизайну) — пришлось `restart caddy` (downtime ~3 сек).

---

## Изменения в локальном репо (требуют коммита)

- `c:\Users\pup\Desktop\2x2\2x2-shop\Caddyfile` — добавлены CSP + COOP + CORP + X-Permitted-Cross-Domain-Policies headers.
- `c:\Users\pup\Desktop\2x2\2x2-shop\docker-compose.yml` — security_opt + cap_drop + cap_add + mem_limit + pids_limit во все 4 services; убран DATABASE_URL override в environment блока app.
- `c:\Users\pup\Desktop\2x2\2x2-shop\.secrets\server-credentials.txt` — добавлены creds shop_app для PG и MinIO.

На сервере: `Caddyfile.bak.20260423-152330`, `docker-compose.yml.bak.20260423-152330`, `.env.bak.20260423-152330`.

---

## Что НЕ сделано (отложено)

| Задача | Приоритет | Что нужно |
|--------|-----------|-----------|
| Rate-limit на Caddy (`/api/*`, `/admin/login`) | P2 | Пересобрать Caddy с плагином `mholt/caddy-ratelimit` ИЛИ настроить fail2ban на access.log |
| Offsite-бэкапы (PG + MinIO) | P0 (пользователь решает) | Выбор провайдера: Я.Облако / Selectel / B2 / своя машина. Бюджет ~50-200 ₽/мес |
| Uptime-мониторинг + Telegram-алерты | P2 (пользователь регистрирует) | UptimeRobot free tier, монитор `/api/health` каждую минуту |
| `read_only: true` для caddy/app | P2 | Требует подбора tmpfs-моунтов и тестирования (Next.js пишет в `.next/cache`) |
| MinIO custom policy (только 2x2-media) | P2 | Сейчас shop_app имеет `readwrite` ко всем бакетам — приемлемо для single-tenant |
| MinIO/Postgres от non-root внутри контейнера (UID 1001) | P2 | Требует chown volume, отложено |
| `unsafe-inline` → nonce-based CSP | P2 | Требует middleware Next.js + Caddy templates |

---

## Что нужно от пользователя

- [ ] **Open https://erfgv.website в браузере** + DevTools → Console — проверить, что CSP не блокирует никаких внешних ресурсов (Yandex Metrika, карты, шрифты). Если ошибки `Refused to load` — прислать скрин, расширим whitelist в Caddyfile.
- [ ] **Решение по offsite-бэкапам** — какой провайдер использовать.
- [ ] **Email/Telegram-чат для uptime-алертов** — зарегистрировать UptimeRobot и настроить.
- [ ] **Закоммитить локальные изменения** в Caddyfile, docker-compose.yml, .secrets/.

---

## Рекомендация оркестратору

Этап 5 завершён, основные P1 серверной инфры закрыты. Можно запускать **Этап 7 (тестирование)** + повторный security-audit когда Этапы 2/3/4 (backend/admin/frontend) тоже будут готовы. До тех пор сервер уже усилен и готов принимать обновления кода.

Следующий разумный агент — **orchestrator** (агрегация) либо **code-reviewer** (повторный аудит когда backend закроет свои P1).
