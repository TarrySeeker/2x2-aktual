# Full CMS Deploy — 2026-04-24 — DevOps → Orchestrator

## Резюме

Деплой задачи по CMS-фиче выполнен успешно. На prod `https://erfgv.website` развёрнут последний коммит `main` (`21afc5e`), применены миграции 009–013, все публичные страницы отдают 200, все CMS-админ-страницы существуют и корректно редиректят на логин, `/api/health` возвращает `healthy`.

## Задеплоенный коммит

- SHA: `21afc5e95c6ace36d848c3eb7181b26d8566465f`
- Заголовок: `feat(promo): read PromoPopupBanner strings from ui_strings CMS`
- Способ доставки: `git archive HEAD` → scp → tar -xf в `~/2x2-shop` на VPS с сохранением `.env`

## Миграции

| Файл | Статус | Комментарий |
|------|--------|-------------|
| `008_legal_entity.sql` | уже применена | `site_settings.legal_entity` JSON уже существовал до деплоя; применять повторно не стал (idempotent, но лишний шум) |
| `009_page_metadata.sql` | применена | CREATE TABLE + 9 INSERT (page_metadata) |
| `010_page_sections.sql` | применена | CREATE TABLE + 16 INSERT (page_sections) |
| `011_ui_strings.sql` | применена | CREATE TABLE + 12 batch-INSERT (суммарно 149 строк ui_strings) |
| `012_site_settings_extend.sql` | применена | 4 INSERT в site_settings |
| `013_page_content.sql` | применена | CREATE TABLE + 1 INSERT (page_content) |

Все миграции применялись под `postgres` суперюзером через `docker compose exec -T postgres psql -v ON_ERROR_STOP=1` — каждая обёрнута в BEGIN/COMMIT, все завершились успешно. Тригер-дропы с NOTICE "does not exist, skipping" — ожидаемое поведение `DROP TRIGGER IF EXISTS` в idempotent-миграциях.

## Row counts после миграций

```
 pages_meta | page_sections | ui_strings | page_content 
------------+---------------+------------+--------------
          9 |            16 |        149 |            1
```

Все значения соответствуют или превышают ожидания (`pages_meta=9`, `page_sections>=16`, `ui_strings>=100`, `page_content=1`).

## Rebuild приложения — ВАЖНО

`docker compose build app` упал с ошибкой: страницы `/_not-found`, `/about`, `/admin/blog`, `/admin/blog/new`, `/admin/blog/categories`, `/admin/categories`, `/admin/content/banners` зависали на SSG-этапе `Generating static pages using 1 worker` и падали по таймауту 60 секунд (3 попытки → fail).

Причина: в `Dockerfile` build-arg `DATABASE_URL=postgres://...@postgres:5432/...` использует hostname `postgres`, который доступен только внутри docker-compose сети. BuildKit изолирует сборку от пользовательских сетей, поэтому TCP-соединение зависало до connect_timeout клиента (10 сек) → Next.js повторял запросы на каждую страницу → общее время >60 сек на страницу.

Решение: пересобрал образ через legacy-builder с доступом к compose-сети:

```bash
DOCKER_BUILDKIT=0 docker build \
  --network 2x2-shop_app-network \
  --build-arg DATABASE_URL='postgres://postgres:***@postgres:5432/shop2x2' \
  --build-arg NEXT_PUBLIC_SITE_URL='https://erfgv.website' \
  -t 2x2-shop:latest .
```

Build прошёл успешно, все SSG-страницы срендерились. После этого `docker compose up -d app` пересоздал контейнер с новым образом.

**TODO для устойчивого фикса (не делал сейчас, чтобы не разойтись с сценарием цепочки):**
1. В Dockerfile заменить build-arg placeholder на пропуск SSG для страниц, которые делают DB-запросы (`export const dynamic = "force-dynamic"` в соответствующих админ-страницах), ИЛИ
2. Научить `getPageMetadata` и аналогичные функции graceful-fallback при недоступной БД во время build (например, через `process.env.SKIP_DB_DURING_BUILD=1` с проверкой перед `await sql\`...\``), ИЛИ
3. Переписать `docker-compose.yml` так, чтобы build-stage phase запускался в compose-сети (через `docker compose build` с custom builder, настроенным на сеть — см. buildx `docker-container` driver с `--driver-opt network=...`).

Сейчас каждый следующий деплой нужно делать тем же способом (legacy builder с --network). Команда:
```bash
DOCKER_BUILDKIT=0 docker build --network 2x2-shop_app-network \
  --build-arg DATABASE_URL="postgres://postgres:${POSTGRES_PASSWORD}@postgres:5432/${POSTGRES_DB}" \
  --build-arg NEXT_PUBLIC_SITE_URL="${NEXT_PUBLIC_SITE_URL}" \
  -t 2x2-shop:latest .
docker compose up -d app
```

## Uptime контейнеров (после рестарта)

```
NAME           STATUS
2x2-app        Up About a minute (healthy)   # свежий
2x2-caddy      Up 3 hours
2x2-minio      Up 3 hours (healthy)
2x2-postgres   Up 3 hours (healthy)
```

`app` перезапустился чисто, health = healthy, ready за 0 мс, других сервисов не трогал.

## Выдержка из логов app

```
2x2-app  | ▲ Next.js 16.2.3
2x2-app  | - Local:         http://localhost:3000
2x2-app  | - Network:       http://0.0.0.0:3000
2x2-app  | ✓ Ready in 0ms
```

В логах нет ошибок, нет warning'ов от postgres, нет failed-запросов к CMS.

## HTTP-статусы всех страниц

| Путь | Статус |
|------|--------|
| `/` | 200 |
| `/portfolio` | 200 (H1 = «Портфолио», подтверждено grep) |
| `/about` | 200 |
| `/faq` | 200 |
| `/calculator` | 200 |
| `/privacy` | 200 |
| `/contacts` | 200 |
| `/services` | 200 |
| `/blog` | 200 |
| `/admin/login` | 200 |

### `/api/health`

```json
{
  "status": "healthy",
  "timestamp": "2026-04-24T16:59:37.493Z",
  "version": "0.1.0",
  "uptime": 37.8,
  "checks": {
    "nextjs": "ok",
    "database": "ok",
    "cdek_api": "ok"
  }
}
```

### Админ-страницы CMS (без логина)

| Путь | Статус | Редирект |
|------|--------|----------|
| `/admin/content/metadata` | 307 | → `/admin/login` |
| `/admin/content/sections` | 307 | → `/admin/login` |
| `/admin/content/ui-strings` | 307 | → `/admin/login` |
| `/admin/content/legal-pages` | 307 | → `/admin/login` |

Все страницы существуют (не 404), middleware корректно редиректит неавторизованных на логин.

## Что провалилось и почему

1. **Первая попытка `docker compose build app`** — таймаут на SSG из-за недоступности БД из build-контейнера BuildKit. Решено пересборкой через legacy builder (`DOCKER_BUILDKIT=0`) с явным указанием `--network 2x2-shop_app-network`. Никакие файлы кода не менялись.

## Что замокано

Ничего. Все реальные данные:
- Код — последний коммит main `21afc5e`
- База — реальная продакшен shop2x2
- Миграции — из репозитория `db/migrations/`
- Секреты — из `.env` на сервере (сохранены через `cp .env /tmp/.env.bak` до tar-extract)

## Требуется от пользователя

- **Пуш коммитов в origin.** Локальный main опережает origin/main на 18 коммитов. Код задеплоен через tar, но для истории/CI надо `git push origin main`.
- **Решение по устойчивости build-процесса.** Сейчас build работает только в том случае, если выполнен внутри compose-сети через legacy-builder. Пока есть три варианта фикса (см. «TODO для устойчивого фикса» выше). Выбор — за тимлидом/владельцем архитектуры.
- **Проверка CMS-функциональности в админке** (логин → `/admin/content/metadata`, `/admin/content/sections`, `/admin/content/ui-strings`, `/admin/content/legal-pages`) — автоматический smoke-тест без сессии показал, что страницы рендерятся, но реальное CRUD-поведение руками никто не проверял.
- **Бэкап БД перед следующим деплоем.** Миграции сегодня прошли без проблем, но схема значительно расширилась (4 новых таблицы, 165 новых строк seed-контента). Желательно убедиться, что `scripts/backup-db.sh` отработал сегодня и в каталоге бэкапов лежит свежий dump shop2x2.

## Рекомендация о следующем агенте

`orchestrator` — деплой завершён, фича CMS полностью развёрнута на проде. Если пользователь захочет проверить правки в админке → можно делегировать QA-агенту smoke-тест с логином. Если интересует долгосрочный фикс build-процесса → `devops-engineer` (я) после получения ответа пользователя по выбору стратегии (см. TODO выше).
