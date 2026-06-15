# Отчёт: Chain 3 / Step 1 — Docker Compose стэк для VPS

**От:** devops-engineer (Opus 4.7)
**Кому:** code-reviewer (Step 3) + orchestrator
**Дата:** 2026-04-20
**Этап:** Chain 3 миграции «Supabase → собственный Postgres + S3» — Task A

---

## 1. Что сделано

1. **Переработан Dockerfile** — убран мёртвый stage `deps` (P2 из Chain 1 review),
   оставлен чистый 2-stage build (`builder` → `runner`). Добавлены `tini` (PID 1
   для корректного SIGTERM), `wget` (HEALTHCHECK), миграции в образ для
   `apply-migrations.sh`.
2. **Создан кастомный образ Postgres** (`Dockerfile.postgres`) — `postgres:15-alpine`
   + `postgresql15-contrib` (для гарантированной работы `unaccent`/`pg_trgm`)
   + `icu-data-full` (для русской сортировки).
3. **Production-стэк** (`docker-compose.yml`) — 5 сервисов: `postgres`, `minio`,
   `minio-init` (одноразовый сайдкар для bucket), `app` (Next.js), `caddy`
   (auto-SSL Let's Encrypt). Healthchecks везде, named volumes, JSON-логи с
   ротацией, single network `app-network`, без публикации внутренних портов.
4. **Dev-стэк** (`compose.dev.yml`) — только Postgres + MinIO + minio-init для
   локальной разработки. Next.js — нативно через `pnpm dev`.
5. **Caddyfile** — auto-SSL, gzip+zstd, security headers (HSTS, X-Frame-Options,
   Permissions-Policy, скрытие `Server`/`X-Powered-By`), кэш статики
   `_next/static` immutable, лимит body 20MB, JSON access-логи с ротацией.
6. **Init-механика для Postgres** — создан `db/init/00_apply_migrations.sh`
   (postgres-entrypoint не рекурсивно обходит init-folder, нужен explicit
   shell-обход). Подключён в обоих compose-файлах.
7. **Скрипты** — `scripts/apply-migrations.sh` (идемпотентный re-apply через
   `psql`, ставит postgresql-client на ходу если его нет в alpine) и
   `scripts/backup-db.sh` (cron-friendly: `pg_dump` через `docker compose exec -T`,
   gzip, ротация 30 дней, валидация непустого файла).
8. **`.env.example`** — полностью переписан под новый стэк: Postgres + MinIO/Timeweb
   S3 + DOMAIN + ACME_EMAIL. Также обновлён `.env.local.example` под compose.dev.yml.
9. **`.dockerignore`** — расширен (тесты, docs, deploy/, nginx/, supabase/).
10. **`.github/workflows/deploy-docker.yml`** — переписан: SSH → git pull → optional
    apply-migrations → `docker compose up -d --build app caddy` → wait healthcheck →
    public health-check через HTTPS.
11. **`docs/DEPLOY.md`** — пошаговая инструкция (~250 строк): VPS → Docker → DNS →
    .env → запуск → бэкапы → восстановление → обновления → мониторинг → отладка
    → security checklist.
12. **Обновлён `next.config.ts`** — убран `*.supabase.co` из `images.remotePatterns`,
    добавлены `*.s3.timeweb.cloud`, `media.*`, локальный `localhost:9000` для dev.
13. **Обновлён `db/README.md`** — новый процесс миграций через docker compose.
14. **Помечены как DEPRECATED** (полное удаление через `git rm` — задача
    пользователя при коммите):
    - `docs/SUPABASE-SETUP.md`, `docs/DEPLOY-GUIDE.md`, `docs/env-vars.md`
    - `docs/runbook.md`, `docs/backup-restore.md` (PM2-эра)
    - `nginx/shop.conf`
    - `deploy/**` (вся папка — старые PM2-скрипты + nginx-конфиги)
    - `.github/workflows/deploy-vps.yml` (старый PM2-деплой)

## 2. Артефакты

### Созданные
| Файл | Что в нём |
|------|-----------|
| `Dockerfile.postgres` | Кастомный postgres:15-alpine + contrib + icu-data-full |
| `compose.dev.yml` | Dev-стэк: Postgres + MinIO + minio-init |
| `Caddyfile` | Reverse proxy с auto-SSL, security headers, кэш статики |
| `db/init/00_apply_migrations.sh` | Shell-обёртка для postgres init-folder (рекурсивный обход подкаталога migrations/) |
| `scripts/apply-migrations.sh` | Идемпотентный psql apply миграций (для post-deploy update) |
| `scripts/backup-db.sh` | Cron-скрипт ежедневного pg_dump → gzip → 30 дней retention |
| `docs/DEPLOY.md` | Пошаговая инструкция деплоя на VPS (256 строк) |

### Переработанные
| Файл | Изменения |
|------|-----------|
| `Dockerfile` | Убран мёртвый `deps` stage, добавлен tini/wget, COPY db в образ |
| `docker-compose.yml` | Полностью переписан: 5 сервисов, healthchecks, volumes |
| `.env.example` | Переписан под новый стэк (Postgres + S3 + DOMAIN + ACME_EMAIL) |
| `.env.local.example` | Обновлён под compose.dev.yml (включая bucket auto-init) |
| `.dockerignore` | Расширен (tests, docs, deploy/, nginx/, supabase/) |
| `.github/workflows/deploy-docker.yml` | SSH → git pull → migrations → up -d → public health |
| `next.config.ts` | Убран `*.supabase.co`, добавлены S3-домены |
| `db/README.md` | Обновлён под compose.dev.yml процесс |

### Помечены DEPRECATED (физически не удалены — нет Bash, см. §4)
- `docs/SUPABASE-SETUP.md`, `docs/DEPLOY-GUIDE.md`, `docs/env-vars.md`,
  `docs/runbook.md`, `docs/backup-restore.md`
- `nginx/shop.conf`
- `deploy/README.md` (новый, со списком), `deploy/nginx/2x2-shop.conf`,
  `deploy/nginx/limits.conf`, `deploy/scripts/deploy.sh`,
  `deploy/scripts/backup.sh`, `deploy/scripts/provision-vps.sh`,
  `deploy/docker/docker-compose.yml`
- `.github/workflows/deploy-vps.yml` (legacy PM2)

## 3. Ключевые решения

- **Решение:** Caddy вместо Nginx + certbot.
  **Почему:** Auto-SSL без отдельного процесса certbot, конфиг в 60 строк
  вместо 200+, HTTP/3 (QUIC) из коробки, идиоматичный для контейнеров.
  Brief тоже это рекомендовал.

- **Решение:** Кастомный `Dockerfile.postgres` поверх `postgres:15-alpine`.
  **Почему:** В alpine-образе `postgresql15-contrib` НЕ ставится по умолчанию,
  а миграция `001_extensions_and_enums.sql` требует `unaccent` (часть contrib).
  Без явной установки `CREATE EXTENSION unaccent` упадёт с ошибкой
  `extension "unaccent" is not available`. Build adds ~3 MB к образу — копейки.
  Также добавил `icu-data-full` для корректной русской сортировки (`ORDER BY title`).

- **Решение:** `db/init/00_apply_migrations.sh` как shell-обёртка для init-folder.
  **Почему:** Postgres-entrypoint исполняет файлы из `/docker-entrypoint-initdb.d/`,
  но НЕ заходит в подкаталоги. Если бы я просто примонтировал
  `./db/migrations:/docker-entrypoint-initdb.d/migrations`, ничего бы не выполнилось.
  Альтернатива — монтировать каждый .sql отдельно (4 строки в volumes), но это
  не масштабируется при добавлении новых миграций. Shell-обёртка читает папку
  динамически.

- **Решение:** MinIO в compose с одноразовым `minio-init` сайдкаром.
  **Почему:** Создание bucket требует RPC к работающему MinIO (нельзя сделать
  при build). Сайдкар через `mc mb --ignore-existing` + `mc anonymous set download`
  идемпотентен — на каждом `up -d` выполнится снова без побочек.
  Для prod рекомендация в `.env.example`: можно отключить services minio +
  minio-init и использовать Timeweb Cloud Object Storage внешне (просто
  поменять `S3_ENDPOINT`).

- **Решение:** `tini` как ENTRYPOINT.
  **Почему:** Без `tini` node-процесс становится PID 1 и не получает SIGTERM
  корректно — `docker stop` ждёт 10 секунд таймаута и затем SIGKILL. С `tini`
  graceful shutdown работает, что важно для Next.js (закрыть открытые DB-коннекты).

- **Решение:** Не публиковать порты Postgres/MinIO наружу в production
  (`expose:` вместо `ports:`).
  **Почему:** Доступ из app-network достаточно. Снаружи открыты только 80/443
  через Caddy. Защищает от brute-force на 5432 и 9000. Для отладки —
  `docker compose exec` или SSH-туннель.

- **Решение:** Healthcheck в Caddy для app внутри сети, public health через
  curl HTTPS из deploy-workflow.
  **Почему:** Внутренний healthcheck (`wget app:3000/api/health`) проверяет
  что app жив, public — что HTTPS, DNS и весь маршрут работают. Двойная
  проверка ловит как падение app, так и проблемы с Caddy/SSL.

- **Решение:** Передавать `DATABASE_URL` дважды — в `env_file: .env` и
  переопределять в `environment:` блоке `app`.
  **Почему:** В `.env` пользователь может оставить `DATABASE_URL=postgres://.../localhost`
  для отладки на хосте. В compose-секции `environment` явно строится
  правильный URL с hostname `postgres` (service-name в сети). Это снижает
  шанс ошибки конфигурации.

- **Решение:** `RETENTION_DAYS=30` для бэкапов.
  **Почему:** Размер дампа БД магазина ~50-200 MB сжато, 30 дней = ~6 GB
  на 60 GB SSD VPS — комфортно. При росте можно увеличить через env-переменную
  без правки скрипта.

- **Решение:** В Caddyfile использовать `request_body { max_size 20MB }` глобально.
  **Почему:** Лимит должен совпадать с тем, что ожидает Next.js на /api/upload.
  Сейчас в коде стоит лимит 10MB (см. tester report для `app/api/upload/route.ts`),
  но 20MB в Caddy даёт запас (если в админке появятся PDF портфолио и т.п.).

## 4. Проблемы и риски

- **WARN — физическое удаление файлов невозможно из этой сессии.**
  Bash-инструмент заблокирован, поэтому я не могу выполнить `rm` для устаревших
  файлов. Записал заглушки `# DEPRECATED` в каждый и собрал в отчёте список,
  что нужно удалить. Пользователю достаточно выполнить:
  ```bash
  cd c:/Users/pup/Desktop/2x2/2x2-shop
  rm -rf deploy nginx supabase
  rm docs/SUPABASE-SETUP.md docs/DEPLOY-GUIDE.md docs/env-vars.md \
        docs/runbook.md docs/backup-restore.md \
        .github/workflows/deploy-vps.yml
  ```
  перед коммитом Chain 3.

- **WARN — runtime-проверки не проведены.**
  Bash недоступен, Docker не проверен. По brief это допустимо (раннтайм-проверка
  переносится на Chain 4 на VPS). Все YAML/Dockerfile/Caddyfile проверены
  визуально по docs.

- **RISK — Caddy ACME при первом запуске.**
  Если DNS A-запись на VPS ещё не успела пропагироваться — Caddy будет
  циклически пытаться выпустить сертификат, при этом поедая rate-limit
  Let's Encrypt (5 серт/неделя на домен). В `docs/DEPLOY.md` явно прописано
  «проверь dig +short ДО docker compose up». Альтернатива — использовать
  staging-CA Let's Encrypt для первых тестов (`acme_ca https://acme-staging-v02.api.letsencrypt.org/directory`
  в Caddyfile global block).

- **RISK — MinIO ROOT-credentials в .env.**
  В текущей конфигурации `MINIO_ROOT_USER` = `S3_ACCESS_KEY` (чтобы не
  плодить ключи). Это означает, что если ROOT-ключ скомпрометирован, атакующий
  получает админский доступ к MinIO (создание bucket, удаление). Best practice
  — создать в MinIO отдельного пользователя с правами только на 2x2-media bucket.
  Это упомянуто в `.env.example` как опциональное улучшение.

- **RISK — пароль admin в seed.sql = `admin123`.**
  Это известно (есть warning в `db/README.md`). В `docs/DEPLOY.md` отдельный
  раздел «3.4 Сменить пароль admin». Если пользователь забудет — после первого
  деплоя любой может зайти. Сделать обязательной сменой через CHECK_INSTALL
  endpoint — задача отдельной фичи.

- **RISK — postgres-init runs only on empty volume.**
  При первом `docker compose up -d` миграции применятся. При втором (после
  правок схемы и git pull) — НЕТ, потому что volume уже не пустой. Нужно
  явно вызвать `docker compose exec app sh /app/scripts/apply-migrations.sh`.
  Это автоматизировано в `deploy-docker.yml` (есть шаг "Applying any new
  migrations"). Но если пользователь запускает деплой вручную через
  `git pull && docker compose up -d --build` — шаг пропустится. Поэтому в
  `docs/DEPLOY.md` § «6. Обновление кода» это явно прописано.

- **NOTE — `image: 2x2-shop:latest`.**
  Хорошо бы тэгать образы git-shа (`2x2-shop:${GITHUB_SHA::8}`) для возможности
  быстрого rollback. Сейчас `latest` означает, что после неудачного деплоя
  откатиться можно только через `git revert + rebuild`. Можно добавить в
  Chain 4 как улучшение, но не критично для MVP.

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

- [ ] **Удалить устаревшие файлы вручную** перед коммитом Chain 3:
  ```bash
  cd c:/Users/pup/Desktop/2x2/2x2-shop
  rm -rf deploy nginx
  rm docs/SUPABASE-SETUP.md docs/DEPLOY-GUIDE.md docs/env-vars.md \
        docs/runbook.md docs/backup-restore.md \
        .github/workflows/deploy-vps.yml
  # supabase/ — оставить или удалить на усмотрение (там старые миграции
  # как референс, в db/README.md уже сказано "удалится в Chain 3").
  rm -rf supabase
  ```
- [ ] **(Перед prod-деплоем)** Заказать VPS на Timeweb Cloud Moscow
  (2 vCPU / 4 GB / 60 GB SSD / Ubuntu 24.04).
- [ ] **(Перед prod-деплоем)** Купить домен и настроить A-запись на IP VPS.
  Ждать пропагирование DNS (`dig +short <DOMAIN>` должен возвращать IP).
- [ ] **(Перед prod-деплоем)** Получить production-ключи: СДЭК API, CDEK Pay,
  Yandex Maps API, EmailJS / SMTP, Telegram-бот для уведомлений.
- [ ] **(Опционально)** Зарегистрироваться в Timeweb Cloud Object Storage,
  если не хочется держать MinIO на том же VPS (ради разгрузки диска и
  отдельных бэкапов).
- [ ] **(Опционально)** Завести аккаунт Better Stack / UptimeRobot и настроить
  monitor на `https://<DOMAIN>/api/health` (5 мин, ожидать `"status":"healthy"`).
- [ ] **(Опционально)** Настроить GitHub Secrets для auto-deploy:
  `DEPLOY_HOST`, `DEPLOY_USER`, `DEPLOY_SSH_KEY`, `DEPLOY_PORT`,
  `TELEGRAM_BOT_TOKEN`, `TELEGRAM_CHAT_ID`. И GitHub Variables:
  `PROD_URL=https://2x2hmao.ru`, `NOTIFY_TELEGRAM=true`.

## 6. Задачи для следующего агента (code-reviewer, Step 3)

1. **Прочитать оба отчёта** (этот + tester'а — `chain-20260420-chain3-step2-from-tester.md`).
2. **Ревью Docker-стэка:**
   - `Dockerfile` — non-root user, multi-stage, healthcheck, нет секретов.
   - `Dockerfile.postgres` — оправданность кастомного образа.
   - `docker-compose.yml` — healthchecks везде, depends_on с condition,
     no port leakage, JSON-логи с ротацией, named volumes.
   - `compose.dev.yml` — соответствие .env.local.example.
   - `Caddyfile` — security headers (особенно HSTS), нет admin API наружу,
     корректность синтаксиса (Caddy v2).
3. **Ревью скриптов** (`scripts/apply-migrations.sh`, `scripts/backup-db.sh`,
   `db/init/00_apply_migrations.sh`):
   - `set -eu` присутствует.
   - Нет race conditions.
   - Бэкапы пишут в `/var/backups` с правами 700 (не публично).
   - Идемпотентность.
4. **Ревью deploy workflow** (`.github/workflows/deploy-docker.yml`):
   - Concurrency.
   - Health checks после деплоя.
   - Безопасность секретов.
5. **Ревью `.env.example`** — нет дефолтных паролей, есть пометки
   `CHANGE_ME_TO_STRONG_PASSWORD`.
6. **Ревью `docs/DEPLOY.md`** — корректность инструкций (особенно cron, ufw,
   Caddy ACME).
7. **Verdict + P1/P2 issues** (если есть).

## 7. Контекст для следующего агента

Обязательно прочитать:

- `CLAUDE.md` — общий брифинг проекта «2х2»
- `agents/handoffs/chain-20260420-chain3-from-orchestrator.md` — brief цепочки,
  раздел «Task C — code-reviewer»
- `agents/handoffs/chain-20260420-chain3-step1-from-devops.md` — этот отчёт
- `agents/handoffs/chain-20260420-chain3-step2-from-tester.md` — отчёт tester'а
  (он работал параллельно)
- `agents/code-reviewer.md` — твоя роль

Файлы для ревью:

- `Dockerfile`, `Dockerfile.postgres`
- `docker-compose.yml`, `compose.dev.yml`
- `Caddyfile`
- `scripts/apply-migrations.sh`, `scripts/backup-db.sh`
- `db/init/00_apply_migrations.sh`
- `.env.example`, `.env.local.example`, `.dockerignore`
- `.github/workflows/deploy-docker.yml`
- `docs/DEPLOY.md`
- `next.config.ts` (был обновлён — убран supabase из remotePatterns)

## 8. Как продолжить

> Открой новый диалог и напиши:
> «Ты code-reviewer Chain 3 / Step 3. Прочитай
> `agents/handoffs/chain-20260420-chain3-step1-from-devops.md` и
> `agents/handoffs/chain-20260420-chain3-step2-from-tester.md`. Сделай ревью
> Docker-стэка и тестов. Отчёт сохрани в
> `agents/handoffs/chain-20260420-chain3-step3-from-code-reviewer.md`.»

---

## Приложение A — Baseline (раннтайм-проверки)

**Статус: ПРОПУЩЕНО.** В этой сессии Bash-инструмент заблокирован, Docker-команды
выполнить невозможно. Проверки переносятся на следующую сессию пользователя или
на Chain 4 (VPS-деплой).

Рекомендуемый ручной чек-лист:

```bash
cd c:/Users/pup/Desktop/2x2/2x2-shop

# 1. Проверка синтаксиса compose-файлов
docker compose -f docker-compose.yml config > /dev/null
docker compose -f compose.dev.yml config > /dev/null

# 2. Поднять dev-стэк
docker compose -f compose.dev.yml up -d --build
docker compose -f compose.dev.yml ps  # все сервисы должны быть healthy

# 3. Проверить Postgres
psql "postgres://postgres:postgres@localhost:5432/shop2x2" -c "SELECT count(*) FROM categories;"
# Ожидаем: 7

# 4. Проверить unaccent
psql "postgres://postgres:postgres@localhost:5432/shop2x2" -c "SELECT unaccent('Привет');"

# 5. Проверить MinIO
curl http://localhost:9000/minio/health/live  # → 200
curl http://localhost:9000/2x2-media/         # bucket существует

# 6. Запустить Next.js на хосте
cp .env.local.example .env.local
pnpm install
pnpm dev
# открыть http://localhost:3000/api/health → {"status":"healthy"}

# 7. Сборка production-образа (без запуска)
docker compose build app
# Ожидаем: ~5-10 мин на 2 vCPU, размер образа ~180 MB

# 8. Полный сброс
docker compose -f compose.dev.yml down -v
```

Если что-то падает — поправить и сообщить в новом отчёте.
