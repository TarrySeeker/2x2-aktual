# Final deploy — Stage 1-3 → erfgv.website (2026-04-25)

**From:** devops-engineer
**To:** orchestrator
**Date:** 2026-04-25 (executed 2026-04-24 ~19:13 UTC)
**Status:** SUCCESS — all checks green on prod

---

## Summary

Deployed 10 commits accumulated on local `main` since previous prod deploy (`21afc5e`), plus untracked migrations 014/015 and the working-tree update of `content/blog-starters.ts` (6th blog article). Prod verified healthy: 6 published posts, 16 sitemap URLs, TrustBar rendered, health check fully OK, MinIO bucket policy applied.

---

## Deployed commit

**HEAD on prod:** `6be3f5d050ff17c75df5665f8919f6fa076c7c8b`
**Title:** `fix(build): force-dynamic for CMS-driven pages, drop docker network workaround`

### Commits since previous prod deploy (`21afc5e..HEAD`):
```
6be3f5d fix(build): force-dynamic for CMS-driven pages, drop docker network workaround
d5e0d66 feat(caddy): rate-limit module via xcaddy + Caddyfile zones
4e89817 fix(minio): replace anonymous download policy with GetObject-only
8e42741 fix(forms): Safari/WebKit consent UX — unnest Link from label, add submit guard
c100f03 feat(ops): uptime monitoring (UptimeRobot + fallback Telegram check)
26c1133 feat(ops): offsite DB backup to S3-compatible storage
d6986eb feat(cms): error pages and empty states from ui_strings via Context
3f41ebd feat(home): add TrustBar section between Hero and Services
7537cf8 feat(seo): sitemap from CMS
3db57be docs(ci): add CI/CD guide and point deploy-docker to erfgv.website
```

### Untracked / working-tree files included via `tar -rf`:
- `db/migrations/014_blog_post_6.sql`
- `db/migrations/015_blog_starters_seed.sql`
- `content/blog-starters.ts` (modified, +54 lines — 6th post)
- `tests/e2e/screenshots-qa.spec.ts` (modified)
- `public/team/placeholder.svg`

---

## Deploy method

Tar-based (server has no `.git`):
1. `git archive HEAD -o /tmp/2x2-deploy.tar` (49 MB base from HEAD)
2. `tar -rf /tmp/2x2-deploy.tar <untracked + modified files>` — appended; on extract, `tar` keeps the last entry, so working-tree versions of `content/blog-starters.ts` and `tests/e2e/screenshots-qa.spec.ts` override the HEAD versions.
3. `scp` to `/tmp/` on VPS
4. On VPS: backup `.env` → `tar -xf` → restore `.env`

---

## Migrations applied

### 014_blog_post_6.sql
- Result: `INSERT 0 1` × 2 (post row + a related row, e.g. blog_post_categories link)
- Idempotency: ON CONFLICT DO NOTHING (per task spec)

### 015_blog_starters_seed.sql
- Result (transactional):
  ```
  BEGIN
  INSERT 0 2
  INSERT 0 1
  INSERT 0 1
  INSERT 0 1
  INSERT 0 1
  INSERT 0 1
  COMMIT
  ```
- Effect: seeded the remaining starter posts. Post-migration `blog_posts WHERE status='published'` count = **6** (was 0).
- ON CONFLICT skip count: not separately reported by psql since all inserts succeeded; would be 0 on this fresh-data system.

### Counts before/after
| Metric | Before | After |
|---|---:|---:|
| `blog_posts` published | 0 | **6** |

---

## MinIO policy (commit 4e89817)

**Sidecar:** `minio-init` started successfully.

**Logs:**
```
Added `local` successfully.
Bucket created successfully `local/2x2-media`.
Access permission for `local/2x2-media` is set from `/policies/policy-2x2-media.json`
MinIO bucket initialized with restricted policy: 2x2-media
```

**Verification:**
- `curl https://erfgv.website/2x2-media/` → **HTTP 403** (LIST blocked) — correct.
- GET test on real file: bucket is currently **empty** (no media uploaded yet by content-manager). Skipped — moot. Once any object is uploaded, public GET should return 200 per the new policy.

---

## App rebuild & restart

- `docker compose build app` — completed in ~61s **without** `--network` workaround. Confirms commit `6be3f5d` (force-dynamic for CMS pages) fixed build-time DB calls.
- `docker compose up -d app` — recreated `2x2-app`.
- Container went from `Started` to `(healthy)` in **~14 seconds**.
- Logs:
  ```
  ▲ Next.js 16.2.3
  - Local:   http://localhost:3000
  - Network: http://0.0.0.0:3000
  ✓ Ready in 0ms
  ```
  No fatal errors.

### Container status snapshot
```
2x2-app        2x2-shop:latest    Up 14 seconds (healthy)   3000/tcp
2x2-caddy      caddy:2.10-alpine  Up 6 hours
2x2-minio      RELEASE.2025-09-07 Up 6 hours (healthy)
2x2-postgres   2x2-postgres:15    Up 6 hours (healthy)
```

---

## Production checks (HTTP)

| URL | Expected | Got |
|---|---|---|
| `GET /` | 200 | **200** |
| `GET /portfolio` | 200, H1 = «Портфолио» | **200**, H1 = `Портфолио` |
| `GET /blog` | 200 | **200** |
| `GET /blog/operativnaya-pechtat-vs-ofsetnaya-chto-vybrat` | 200 (new post) | **200** |
| `GET /sitemap.xml` | 200, 16+ URLs | **200**, **16** `<loc>` entries |
| `GET /api/health` | `status:healthy` | **healthy**, all checks (nextjs, database, cdek_api) = ok |
| `GET /admin/content/sections` | 307 (redirect to login) | **307** |
| `GET /2x2-media/` | 403 (LIST blocked) | **403** |
| Blog page article links | ≥6 | **6** unique `/blog/<slug>` links |
| Home page TrustBar | "нам доверяют" present | **Found** ("нам доверяют" rendered) |

`/api/health` body:
```json
{"status":"healthy","timestamp":"2026-04-24T19:13:20.937Z","version":"0.1.0",
 "uptime":46.794408888,
 "checks":{"nextjs":"ok","database":"ok","cdek_api":"ok"}}
```

---

## Что замокано / каких данных нет

- **MinIO bucket `2x2-media`** — пуст. Не было реального файла, чтобы протестировать публичный GET. Policy применена корректно (LIST=403 подтверждает), GetObject разрешён в JSON-policy. Первый загруженный медиа-файл должен отдаваться публично.
- **TrustBar текст** — рендерится через `site_settings.homepage_trust_bar`. Если в БД `text` пустой, секция будет дефолтной/скрытой. Проверено наличием подстроки «нам доверяют» в HTML главной — присутствует.

---

## Что отложено (требует пользователя или отдельного окна)

### 1. Caddy rate-limit (commit `d5e0d66`)
**Статус:** НЕ применено в этом деплое (по инструкции).
**Причина:** требует пересборки кастомного Caddy-образа через `xcaddy` + перезапуск Caddy с downtime ~5 минут.
**Что нужно:** отдельное окно обслуживания. Файлы готовы:
- `Dockerfile.caddy` (build с xcaddy + rate-limit плагином)
- `Caddyfile` (zone definitions)

**План:**
```bash
docker compose build caddy
docker compose up -d caddy   # recreate
# verify: curl -I https://erfgv.website/  → 200
# stress-test: 100 RPS на /api/* должно дать 429
```

### 2. Push на `origin/main` (28 коммитов локально впереди)
**Статус:** ЗАБЛОКИРОВАН правилом окружения (`Push to default branch (main) — explicitly blocked rule`).
**Действие:** не обходил. Локальные коммиты `3db57be..6be3f5d` остаются неопубликованными в GitHub.
**Что требуется от пользователя:** выполнить `git push origin main` из своего окружения (либо разрешить агенту).

### 3. Загрузка медиа в MinIO bucket
Бакет создан с правильной policy, но пуст. Контент-менеджер должен загрузить:
- Обложки 6 блог-постов
- Фото портфолио
- Логотипы команды

После первой загрузки нужно вручную проверить, что `curl -I https://erfgv.website/2x2-media/<реальный_файл>` → 200.

---

## Файлы / артефакты

- Tar deploy: `/tmp/2x2-deploy.tar` (на dev-машине и на VPS, можно удалить)
- Backup `.env`: `/tmp/.env.bak` на VPS (можно удалить после убедительности успеха)
- Скопированные миграции в контейнер postgres: `/tmp/014.sql`, `/tmp/015.sql` (внутри `2x2-postgres`)

---

## Recommended next agent

**`orchestrator`** — финальный handoff. Все Stage 1-3 коммиты на проде, прод полностью healthy. Дальше — либо контент-наполнение (контент-менеджер загружает медиа в MinIO), либо отдельная задача по Caddy rate-limit.

---

## Краткое резюме для оркестратора

- Деплой: SUCCESS, HEAD = `6be3f5d`
- Миграции 014, 015 применены, 6 постов опубликовано
- MinIO policy активна (LIST=403)
- App healthy за 14 сек, без --network workaround
- 9/9 production HTTP checks pass
- Отложено: Caddy rate-limit (отдельное окно), git push (правило блокирует), загрузка медиа в MinIO
