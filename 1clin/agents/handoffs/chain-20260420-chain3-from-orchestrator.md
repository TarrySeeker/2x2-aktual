# Цепочка 3 миграции: Docker Compose + адаптация тестов

**От:** orchestrator
**Кому:** devops-engineer + tester (параллельно) → code-reviewer
**Дата:** 2026-04-20
**Предыдущие коммиты:** `7b8b6d5` (Chain 1) + `691b1c4` (Chain 2)

---

## Контекст

Магазин «2х2» переехал с Supabase на собственный PostgreSQL + Lucia Auth + S3 SDK. Сейчас нужно собрать всё в Docker-стэк для:
1. Локальной разработки (dev compose: Postgres + MinIO + миграции).
2. Продакшена на одном VPS Timeweb (Postgres + MinIO/Timeweb S3 + Next.js + Caddy с auto-SSL).

И параллельно адаптировать тесты под новый стэк (Lucia вместо Supabase Auth, S3 вместо Supabase Storage).

**Финальный стек:**
- VPS: Timeweb Cloud Moscow, 2 vCPU / 4 GB RAM / 60 GB SSD, Ubuntu 24.04
- Reverse proxy: Caddy (auto-SSL через Let's Encrypt) — взамен nginx из старого этапа 11
- Все сервисы в Docker, single docker-compose.yml для prod, отдельный compose.dev.yml для разработки

---

## Task A — devops-engineer (Opus 4.7)

### A.1 Файловая структура

Подготовить:
```
2x2-shop/
├── Dockerfile                      # production multi-stage build (уже есть, переработать)
├── docker-compose.yml              # production stack (Postgres + MinIO + app + Caddy)
├── compose.dev.yml                 # dev stack (только Postgres + MinIO для локальной разработки)
├── Caddyfile                       # auto-SSL reverse proxy
├── .dockerignore                   # обновить
├── scripts/
│   ├── generate-admin-hash.mjs     # уже есть
│   ├── apply-migrations.sh         # применяет db/migrations/*.sql + seed
│   └── backup-db.sh                # ежедневный бэкап Postgres в /var/backups
└── nginx/                          # удалить (заменяется Caddy)
```

### A.2 Dockerfile (Next.js production)

Обновить существующий `Dockerfile` (был под Supabase). Цели:
- Multi-stage: deps → builder → runner.
- `output: "standalone"` уже включён в `next.config.ts` — финальный образ только с `.next/standalone` + `.next/static` + `public`.
- `USER nextjs` (UID 1001) — non-root.
- ENV: `NODE_ENV=production`, `NEXT_TELEMETRY_DISABLED=1`.
- HEALTHCHECK: `curl -f http://localhost:3000/api/health || exit 1`.

Удалить мёртвый `deps` stage, который не использовался (P2 из Chain 1 review).

Базовый образ — `node:20-alpine` (легковесный).

### A.3 docker-compose.yml (production)

Сервисы:

**postgres**
- Image: `postgres:15-alpine`
- Volume: `postgres_data:/var/lib/postgresql/data` (named volume для persistence).
- ENV: `POSTGRES_USER`, `POSTGRES_PASSWORD`, `POSTGRES_DB` — из `.env`.
- Init: после старта применить `db/migrations/*.sql` + `db/seed.sql`. Через `docker-entrypoint-initdb.d` (запускается ТОЛЬКО при первой инициализации пустого volume).
- Healthcheck: `pg_isready -U $POSTGRES_USER -d $POSTGRES_DB`.

**Важно**: `unaccent` extension может потребовать дополнительных пакетов. Если на vanilla `postgres:15-alpine` не работает — собрать кастомный image (`postgres-with-unaccent`) с `RUN apk add --no-cache postgresql-contrib`. Проверь в первый прогон.

**minio**
- Image: `minio/minio:latest` (или фиксированный тэг для стабильности).
- Volume: `minio_data:/data`.
- ENV: `MINIO_ROOT_USER`, `MINIO_ROOT_PASSWORD`.
- Команда: `server /data --console-address ":9001"`.
- Init: создать bucket `2x2-media` с public read через `minio/mc` сайдкар-контейнер (после healthcheck `minio`).
- Healthcheck: `curl -f http://localhost:9000/minio/health/live`.

**app**
- Build: из локального Dockerfile.
- Depends_on: `postgres` (healthy), `minio` (healthy).
- ENV: `DATABASE_URL`, `S3_*` — из `.env`.
- Restart: `unless-stopped`.
- Healthcheck: `curl -f http://localhost:3000/api/health`.

**caddy**
- Image: `caddy:2-alpine`.
- Volume: `caddy_data:/data`, `caddy_config:/config` (хранит TLS сертификаты).
- Volume: `./Caddyfile:/etc/caddy/Caddyfile:ro`.
- Ports: `80:80`, `443:443`.
- Depends_on: `app`.

Сети: одна общая `app-network`.

### A.4 Caddyfile

```
{$DOMAIN:localhost} {
    reverse_proxy app:3000
    encode gzip zstd
    
    @static {
        path /_next/static/* /favicon.ico /robots.txt /sitemap.xml
    }
    header @static Cache-Control "public, max-age=31536000, immutable"
    
    log {
        output file /var/log/caddy/access.log {
            roll_size 100mb
            roll_keep 5
        }
    }
}

# MinIO console (опционально, только в dev — закомментировать в prod)
# minio.{$DOMAIN:localhost} {
#     reverse_proxy minio:9001
# }
```

При первом запуске Caddy сам выпустит Let's Encrypt сертификат (нужен доступный по DNS домен и порты 80/443).

### A.5 compose.dev.yml

Только Postgres + MinIO для локальной разработки (Next.js запускается через `pnpm dev`):
```yaml
services:
  postgres:
    image: postgres:15-alpine
    environment:
      POSTGRES_USER: postgres
      POSTGRES_PASSWORD: postgres
      POSTGRES_DB: shop2x2
    ports: ["5432:5432"]
    volumes:
      - postgres_dev:/var/lib/postgresql/data
      - ./db:/docker-entrypoint-initdb.d:ro
  
  minio:
    image: minio/minio
    environment:
      MINIO_ROOT_USER: minioadmin
      MINIO_ROOT_PASSWORD: minioadmin
    ports: ["9000:9000", "9001:9001"]
    volumes: ["minio_dev:/data"]
    command: server /data --console-address ":9001"

volumes:
  postgres_dev:
  minio_dev:
```

### A.6 scripts/apply-migrations.sh

Идемпотентный скрипт для повторного применения миграций (не через initdb, а явно):
```bash
#!/bin/sh
set -e
PSQL="psql $DATABASE_URL"
for f in /app/db/migrations/*.sql; do
  echo "Applying $f"
  $PSQL -f "$f"
done
if [ "$APPLY_SEED" = "true" ]; then
  echo "Applying seed"
  $PSQL -f /app/db/seed.sql
fi
```

Это позволит при обновлении кода применять новые миграции без пересоздания volume.

### A.7 scripts/backup-db.sh

Cron-задача (вызывается из хост-системы):
```bash
#!/bin/sh
DATE=$(date +%Y%m%d-%H%M)
docker compose exec -T postgres pg_dump -U $POSTGRES_USER $POSTGRES_DB | gzip > /var/backups/2x2-$DATE.sql.gz
# Удалить бэкапы старше 30 дней
find /var/backups -name "2x2-*.sql.gz" -mtime +30 -delete
```

В отчёт — указать пользователю как добавить в crontab: `0 3 * * * /opt/2x2/scripts/backup-db.sh`.

### A.8 .env.example (production)

Полный пример с комментариями:
```
# === Postgres ===
POSTGRES_USER=shop_user
POSTGRES_PASSWORD=<сгенерировать openssl rand -base64 32>
POSTGRES_DB=shop2x2
DATABASE_URL=postgres://shop_user:<password>@postgres:5432/shop2x2

# === MinIO (или Timeweb Object Storage) ===
S3_ENDPOINT=http://minio:9000              # или https://s3.timeweb.cloud
S3_REGION=ru-1
S3_ACCESS_KEY=<MinIO root user или Timeweb access key>
S3_SECRET_KEY=<MinIO root password или Timeweb secret>
S3_BUCKET=2x2-media
S3_PUBLIC_URL=https://shop.example.com/media   # или https://2x2-media.s3.timeweb.cloud
MINIO_ROOT_USER=<тот же что S3_ACCESS_KEY если используется MinIO>
MINIO_ROOT_PASSWORD=<тот же что S3_SECRET_KEY>

# === App ===
DOMAIN=shop.example.com
NODE_ENV=production
NEXT_PUBLIC_SITE_URL=https://shop.example.com

# === CDEK / payments / прочее (опционально) ===
CDEK_CLIENT_ID=
CDEK_CLIENT_SECRET=
# ...
```

### A.9 GitHub Actions deploy workflow

Обновить `.github/workflows/deploy-docker.yml`:
- Триггер: push в `main`.
- Шаги: SSH на VPS → `git pull` → `docker compose build app` → `docker compose up -d` → healthcheck.
- Concurrency группа (не запускать параллельные деплои).
- Не пушить образы в registry — собираем на VPS.

### A.10 Документация

Обновить `db/README.md` или создать `docs/DEPLOY.md`:
1. Как собрать VPS Timeweb (характеристики, выбор Ubuntu 24.04).
2. Как установить Docker (`curl -fsSL https://get.docker.com | sh`).
3. Как настроить DNS (A-запись на IP VPS).
4. Как заполнить `.env`.
5. Как первый раз запустить (`docker compose up -d`).
6. Как делать обновления (`git pull && docker compose up -d --build app`).
7. Как восстановить из бэкапа.

Удалить старые `docs/SUPABASE-SETUP.md`, `docs/DEPLOY-GUIDE.md`, `docs/env-vars.md` если они устарели (P2 из Chain 2 review).

### A.11 Baseline

После всех изменений проверить:
- `docker compose -f compose.dev.yml up -d` поднимает Postgres + MinIO без ошибок.
- Применить миграции через `scripts/apply-migrations.sh` (вручную).
- Проверить что `pnpm dev` подключается к локальному Postgres (через `.env.local`).

Если на текущей машине нет Docker — пропустить раннтайм-проверки, отметить явно в отчёте.

### Отчёт A
Сохрани в `c:\Users\pup\Desktop\WORK\1clin\agents\handoffs\chain-20260420-chain3-step1-from-devops.md`.

---

## Task B — tester (Opus 4.7) — параллельно с A

### B.1 Контекст тестов

Перед миграцией было 286 тестов (из Chain 1 baseline). Многие из них могли сломаться:
- Тесты, мокающие Supabase Auth (`@supabase/supabase-js`, `getCurrentUser`).
- Тесты, использующие `Tables["profiles"]["Row"]`.
- Тесты для `app/api/upload/route.ts` (был stub, теперь реальный S3).
- Интеграционные тесты на API роуты, которые делали реальные запросы к Supabase.

### B.2 Что сделать

1. **Прогнать все тесты** на текущем коммите (`691b1c4`):
   ```
   cd c:/Users/pup/Desktop/2x2/2x2-shop
   pnpm test --run
   ```
   Зафиксируй сколько проходит / падает / скипается.

2. **Адаптировать падающие тесты:**
   - Заменить моки `@supabase/supabase-js` на моки `lib/db/client.ts` (`sql` template).
   - Заменить моки `lib/auth/admin.ts` (`requireAdmin`) — теперь возвращает `{ id, username, role }` вместо Supabase user.
   - Если есть тесты `Tables["profiles"]` — переименовать в `Tables["users"]`.
   - Тесты на upload — мокать `lib/storage/s3.ts` (`uploadFile`, `deleteFile`).
   - Тесты на login/logout — добавить новые на основе `signInAction` / `signOutAction`.

3. **Добавить новые тесты:**
   - `lib/auth/lucia.test.ts` — generateSessionToken (длина, рандомность), hashSessionToken (детерминизм), createSession + validateSessionToken (round-trip), expired session, sliding renewal.
   - `lib/storage/s3.test.ts` — uploadFile (правильный ключ, ContentType), deleteFile, проверка на S3_* env.
   - `features/auth/api.test.ts` — signIn happy path, неверный пароль, несуществующий пользователь, rate-limit (5 попыток).
   - `app/api/upload/route.test.ts` — 401 без auth, 415 на bad MIME, 413 на >10MB, 200 на валидный файл (с моком S3).

4. **Обновить vitest.config.ts** если нужны новые алиасы.

5. **Setup моков** — создать `tests/setup.ts` или `tests/mocks/db.ts` с reusable моком postgres-js `sql` template.

   Пример мока:
   ```ts
   // tests/mocks/db.ts
   import { vi } from "vitest";
   
   export const mockSql = vi.fn() as any;
   mockSql.unsafe = vi.fn();
   
   vi.mock("@/lib/db/client", () => ({
     sql: mockSql,
   }));
   ```

### B.3 Критерий успеха

- `pnpm test --run` → все passing (либо явно skip с TODO для интеграционных тестов, требующих живой БД).
- Coverage не упал относительно baseline (286 тестов).
- `pnpm typecheck` → 0 errors после изменений.

### B.4 Не делать

- Не запускать e2e (Playwright) — они требуют Docker-стэк, это задача Chain 4.
- Не писать integration-тесты на реальную БД — это требует CI с Docker.

### Отчёт B
Сохрани в `c:\Users\pup\Desktop\WORK\1clin\agents\handoffs\chain-20260420-chain3-step2-from-tester.md`.

---

## Task C — code-reviewer (Opus 4.7) — после A и B

После завершения devops + tester:

1. Прочитать оба отчёта.
2. Ревью Dockerfile, docker-compose.yml, compose.dev.yml, Caddyfile, скриптов.
3. Ревью изменений в тестах + новых тестов.
4. Проверки:
   - **Безопасность Docker**: non-root user, нет секретов в Dockerfile, healthchecks везде.
   - **Безопасность Postgres**: пароль из env, не дефолтный.
   - **Безопасность MinIO**: креды из env, bucket policy не open-access.
   - **Caddy**: SSL включён, security headers (HSTS, X-Frame-Options).
   - **Скрипты**: `set -e`, нет race conditions, бэкапы не пишут в публичную директорию.
   - **Тесты**: моки изолированы (нет утечек между тестами), флаки отсутствуют.

5. Verdict + P1/P2 issues.

### Отчёт C
Сохрани в `c:\Users\pup\Desktop\WORK\1clin\agents\handoffs\chain-20260420-chain3-step3-from-code-reviewer.md`.

---

## Финальный baseline Chain 3

После code review должно быть:
- `pnpm typecheck` → 0 errors
- `pnpm lint` → 0 new errors
- `pnpm build` → green
- `pnpm test --run` → all passing
- `docker compose -f compose.dev.yml up -d` (если Docker доступен) — поднимает Postgres + MinIO

Не коммитить — коммитит пользователь после code-review.
