# Chain 3 — Code Review (devops + tester)

**Reviewer:** code-reviewer (Opus 4.7)
**Date:** 2026-04-20
**Verdict:** **APPROVED для коммита Chain 3** + **NEEDS-CHANGES перед prod-deploy** (4 P1)

## Baseline (verified)
- `pnpm typecheck` — 0 errors
- `pnpm lint` — 0 errors, 25 warnings (pre-existing; новый `vi` warning исправлен после ревью)
- `pnpm test --run` — **341/341 passed** (286 baseline + 55 новых)

## P1 — фиксы перед prod-deploy (Chain 4)

### P1-1: `Caddyfile` `@static` matcher
Несколько `path` директив в named matcher работают как replace, не append. Сейчас матчится только `*.woff` — кэш не ставится для `_next/static/*`, favicon, robots, sitemap.

**Fix:** объединить в одну `path` строку с пробелами (OR-семантика).

### P1-2: `Caddyfile` `header_up X-Forwarded-For`
Затирает цепочку IP, если перед Caddy будет CDN (Cloudflare). rate-limit увидит всех как один IP.

**Fix:** убрать кастомный `header_up X-Forwarded-For` — Caddy проставляет правильно по дефолту. Оставить `X-Real-IP` и `X-Forwarded-Proto`.

### P1-3: `MINIO_BROWSER_REDIRECT_URL` дефолт + console exposure
Дефолт `localhost:9001` бесполезен на VPS. Если оператор раскомментирует `minio.{$DOMAIN}` блок без basicauth — публичный admin к MinIO.

**Fix:** убрать дефолт в compose, в Caddyfile блок `minio.{$DOMAIN}` сделать включённым с обязательным basicauth ИЛИ явно прописать в DEPLOY.md, что доступ только через SSH-туннель.

### P1-4: `S3_PUBLIC_URL` ⇆ Caddyfile mismatch
`.env.example` указывает `https://media.2x2hmao.ru/2x2-media`, но в Caddyfile нет блока `media.*` и нет `handle_path /2x2-media/*` в основном блоке. На старте все картинки → 404.

**Fix (вариант A):** добавить `handle_path /2x2-media/* { reverse_proxy minio:9000 }` в основной `{$DOMAIN}` блок и `S3_PUBLIC_URL=https://${DOMAIN}/2x2-media`.

## P2 — косметика
1. `tests/unit/lucia.test.ts:18` — лишний `vi` импорт ✅ ИСПРАВЛЕНО
2. `docs/DEPLOY.md` — упоминание Caddy метрик противоречит `admin off`
3. `docker-compose.yml` — `image: 2x2-shop:latest` без git-sha (затрудняет rollback)
4. `next.config.ts` — `media.*` wildcard слишком широк
5. MinIO root-creds = S3 credentials (best-practice — отдельный пользователь)
6. rate-limit in-memory (для single-VPS OK)
7. seed admin пароль `admin123` (есть инструкция сменить)
8. test fixture IPs `10.99/10.88` зарезервированы между тестами
9. MinIO bucket public-read для всего бакета — фиксировать в DEPLOY.md что грузить только публичные картинки

## Что хорошо
DevOps: чистый Dockerfile, tini, expose без публикации портов, scram-sha-256, JSON-логи rotation, идемпотентные скрипты, добротный DEPLOY.md.
Tester: reusable моки, edge-cases (timing-attack, XSS в filename), sliding renewal round-trip, per-IP уникальность.

## Финальная рекомендация
Коммит как есть → Chain 4 начнёт с P1-фиксов (5 минут работы) перед раскатом на VPS.
