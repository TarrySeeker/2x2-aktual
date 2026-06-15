# Security Audit Round 2 — infrastructure

**Аудитор:** `devops-engineer` (read-only, ничего не менял)
**Дата:** 2026-04-23
**Сервер:** AdminVPS 130.49.129.65 / erfgv.website

## Verdict
APPROVED (с двумя примечаниями — см. ниже; деплою Этапа 8 они не мешают).

## P0/P1 статус
### Закрыто
- **P0-1 бэкапы.** `/home/deploy/backups/db/` содержит 3 дампа (`db-20260423-100616.dump 154K`, `103220.dump 188K`, новый `130701.dump 188K` от ручного запуска). cron у `deploy`: `0 3 * * *` PG + `30 3 * * *` MinIO — оба активны. `bash backup-db.sh` → exit 0, новый файл создан, ротация 14 дней работает (Deleted 0 old).
- **P1-1 SSH.** `sshd -T`: `passwordauthentication no`, `permitrootlogin no`. `/etc/ssh/sshd_config.d/00-our-hardening.conf` побеждает `50-cloud-init.conf` по lex-приоритету.
- **P1-2 fail2ban.** `active`, jail `sshd` поднят, **5 IP уже забанено** (87.251.64.144/145/147/149, 161.132.4.167) — реально работает. Других jails (`apache`, `nginx`) нет.
- **P1-3 CSP.** Полный набор присутствует: `Content-Security-Policy`, `Cross-Origin-Opener-Policy: same-origin`, `Cross-Origin-Resource-Policy: same-site`, `X-Permitted-Cross-Domain-Policies: none`, HSTS 1y, X-Frame-Options SAMEORIGIN, Referrer-Policy strict-origin, Permissions-Policy. CSP whitelistит CDEK API, Yandex Metrika/Maps, Google Analytics.
- **P1-4 Postgres app-role.** `.env`: `DATABASE_URL=postgres://shop_app:***@postgres:5432/shop2x2`. Суперюзер `postgres` остался только в `MIGRATION_DATABASE_URL`.
- **P1-5 MinIO app-user.** `.env`: `S3_ACCESS_KEY=shop_app`. Root creds (`miniadmin`) больше не используются приложением.
- **P1-6 .env quotes.** `bash -c 'set -a; source .env; echo $CDEK_FROM_ADDRESS'` → `ул. Парковая 92 Б` без ошибок.
- **P1-7 kernel.** `uname -r` = `6.8.0-110-generic` (был 6.8.0-36, +18 мес патчей). `/var/run/reboot-required` отсутствует. `52unattended-reboot` настроен на `04:00` с `Automatic-Reboot true` — будущие апдейты применятся сами.
- **P1-8 containers security.** Все 4 контейнера: `SecurityOpt=[no-new-privileges:true]`, `CapDrop=[ALL]`, минимальные `CapAdd`, `mem_limit` (app/pg 1G, MinIO 512M, Caddy 256M), `pids_limit` (100–300).

### НЕ закрыто / частично
- **MinIO анонимный listing бакета остаётся открытым** (`curl https://erfgv.website/2x2-media/?list-type=2` → **200**, выдаёт XML с именами файлов). В Этапе 5 явно отложено в P2 (требует кастомного `mc anonymous set-json` policy с только `s3:GetObject`). Для деплоя Этапа 8 не блокер (сейчас бакет пустой), но **должно быть закрыто до приёма реальных медиафайлов клиента**.
- **Offsite-бэкапы.** Локальные дампы живут на том же VPS — RPO=0, но при утере диска теряем всё. Ждёт решения пользователя по провайдеру (Я.Облако / Selectel / B2). Не блокер для тех. деплоя.
- **`read_only: true`, non-root внутри контейнеров (UID 1001), rate-limit Caddy, custom MinIO policy, nonce-CSP** — все в P2, осознанно отложены.

## Новые находки
- ⚠️ **`CDEK_WEBHOOK_SECRET` отсутствует в `.env` на сервере** (`grep -c '^CDEK_WEBHOOK_SECRET=' .env` → 0). Если backend (Этап 2, P1-4) добавил HMAC-проверку вебхука и читает этот ключ — деплой кода без добавления переменной приведёт к 500/отбрасыванию вебхуков СДЭК Pay. Перед деплоем Этапа 8 нужно сгенерировать секрет, добавить в `.env`, синхронизировать с CDEK Pay-кабинетом, `docker compose up -d app`. Если этой переменной в коде ещё нет — пометить TODO к Этапу 9.
- ⚠️ **Миграция CMS (006_cms_and_security.sql) ещё не накатана.** В БД нет таблиц `homepage_sections`, `site_settings`, `team_members`, `promotions`. Старые `orders`, `order_items`, `cart_items`, `wishlist_items` всё ещё на месте. Это ожидаемо — миграция Этапа 1 запускается в составе Этапа 8 (`apply-migrations.sh`). Просто фиксирую факт: **до Этапа 8 БД в old-state**.
- ℹ️ Postgres дефолтные настройки (`shared_buffers=128MB`, `work_mem=4MB`, `max_connections=100`) при размере БД 10 MB и RAM 3.8 ГБ дают 50× headroom. Ничего тюнить не нужно.
- ℹ️ После переключения на CMS трафик к БД действительно вырастет, но кеш 60 сек на `getSection` (план Этапа 2) делает запрос редким. Текущих лимитов хватит на ≥10× нагрузки.

## Что хорошо
- TLS-сертификат валиден до 2026-07-21 (Let's Encrypt E8), HTTP→HTTPS 308 работает.
- `/api/health` → `healthy`, все три проверки (nextjs/database/cdek_api) ok, uptime 9232s.
- UFW: только 22/80/443 (v4+v6). MinIO 9000/9001 и Postgres 5432 не торчат на хосте.
- `last -20`: с момента ребута (Apr 23 10:34) посторонних входов нет — только система.
- Disk 8.3G/59G (15%), RAM 713M/3.8G, swap 0/2G — запас огромен.
- В очереди апдейтов всего 2 пакета — система свежая.
- MinIO console (9001) доступен только через SSH-туннель (порт не bind на 0.0.0.0).

## Рекомендация
**Идти в Этап 8 (деплой).** P0 и большинство P1 закрыты. Перед `docker compose up -d` нужно:

1. Если backend добавил HMAC для CDEK webhook → сгенерировать `CDEK_WEBHOOK_SECRET`, добавить в `/home/deploy/2x2-shop/.env`, прописать в личном кабинете CDEK Pay.
2. Прокатить миграцию `006_cms_and_security.sql` через `MIGRATION_DATABASE_URL` (суперюзер) — после этого появятся CMS-таблицы и удалятся старые `orders`/`cart_items`.
3. После деплоя — повторить `curl https://erfgv.website/api/health` + ручной smoke `/admin/login`, `/admin/content/homepage`, форма заявки с согласием.

MinIO-listing закрыть отдельным мини-спринтом до того, как клиент начнёт заливать реальные фото портфолио (~Этап 9).
