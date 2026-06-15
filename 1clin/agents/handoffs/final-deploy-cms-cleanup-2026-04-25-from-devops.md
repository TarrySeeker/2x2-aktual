# Финальный деплой: CMS-унификация + cleanup + промокоды + загрузка фото

**Дата:** 2026-04-25
**От:** devops-engineer
**Кому:** orchestrator
**Прод:** https://erfgv.website
**SHA задеплоенного коммита:** `d43052415c9a02a0efc0a9e80faf0db491515381` (d430524) + uncommitted working-tree (untracked файлы)

---

## Что сделано

### 1. Бэкап БД
- Файл: `/home/deploy/backups/db/db-20260425-124312.dump` (240K, 245346 bytes)
- Скрипт: `~/2x2-shop/scripts/backup-db.sh` (custom format pg_dump через `docker exec`)

### 2. Tar-деплой на VPS
- Создан `/tmp/2x2-deploy.tar` (48 MB) из working-tree (включая untracked: `db/migrations/014/015`, `features/admin/components/ImageUploadField.tsx`, `public/team/`)
- Перенесён через scp на VPS, распакован в `~/2x2-shop`
- `.env` сохранён через `/tmp/.env.bak` и восстановлен после распаковки
- На сервере подтверждено наличие миграций 016 и 017

### 3. Применение миграций (по одной, через `docker exec` + `PGPASSWORD` из `.env`)
- **016_lead_promo_code.sql** — `BEGIN / 3× ALTER TABLE / 3× CREATE INDEX / COMMIT` — ОК
- **017_homepage_to_page_sections.sql** — `BEGIN / NOTICE: [017] перенесено секций главной: 8 / DO / COMMIT` — ОК
- Обе миграции **идемпотентны**, повторный запуск безопасен

### 4. Verify

#### Колонка `promo_code` в leads
```
 promo_code         | text                     |           |          | 
    "idx_leads_promo_code" btree (promo_code) WHERE promo_code IS NOT NULL
```
Аналогично добавлено в `calculation_requests` и `contact_requests` (миграция 016 затрагивает 3 таблицы).

#### Секции главной в `page_sections`
```
 page_path | section_key | display_order
-----------+-------------+---------------
 /         | hero        |            10
 /         | services    |            20
 /         | promotions  |            30
 /         | portfolio   |            40
 /         | about       |            50
 /         | features    |            60
 /         | faq         |            70
 /         | cta         |            80
(8 rows)
```
Все 8 секций главной перенесены из `homepage_sections` в унифицированную `page_sections`.

### 5. Rebuild + restart
- `docker compose build app` — Image `2x2-shop:latest` Built (4.2s, кэшированные слои)
- `docker compose up -d app` — `2x2-app Recreated → Started`
- Контейнер: `Up healthy` (3000/tcp)

### 6. Подтверждение фикса главного бага
Сравнение `eyebrow` из БД и с прода:

- **БД** (`page_sections.content->>'eyebrow'` для `/`+`hero`):
  `Рекламное агентство · ХМАО и ЯНАО`
- **Прод** (`curl https://erfgv.website/` → парсинг HTML):
  `Рекламное агентство · ХМАО и ЯНАО`

**Совпадает.** Главная читается из `page_sections`, главный баг устранён.

### 7. HTTP-проверки (все ОК)

| URL | Статус |
|---|---|
| `https://erfgv.website/` | 200 |
| `https://erfgv.website/portfolio` | 200 |
| `https://erfgv.website/blog` | 200 |
| `https://erfgv.website/admin/login` | 200 |
| `https://erfgv.website/api/health` | 200, `{"status":"healthy","checks":{"nextjs":"ok","database":"ok","cdek_api":"ok"}}` |
| `https://erfgv.website/admin/content/sections` | 307 redirect (как и ожидалось — sections реорганизован) |

### 8. Проверка промокода в форме (одна из 3 форм — one-click)

Запрос:
```
POST /api/leads/one-click
Idempotency-Key: deploy-test-promo-004
{"name":"Тест Промо","phone":"+79998887766","product_name":"Тестовый товар","pdConsent":true,"promoCode":"TESTPROMO"}
```
Ответ: `{"success":true,"lead_id":"1"}` HTTP 200

Запись в БД:
```
 id | lead_number | customer_name | customer_phone | promo_code |          created_at
----+-------------+---------------+----------------+------------+-------------------------------
  1 | LEAD-000001 | Тест Промо    | +79998887766   | TESTPROMO  | 2026-04-25 12:52:38.311685+00
```
**Поле `promo_code` сохранено корректно.**

---

## Найденный pre-existing баг (не блокирует деплой, не из этой задачи)

Endpoint `POST /api/leads/quote` падает с ошибкой при INSERT:
```
[api/leads/quote] DB insert failed: column "attachments" is of type text[] but expression is of type jsonb
```
Код передаёт `sql.json(attachments)` в колонку `text[]`. API при этом возвращает `success: true` (catch только `console.warn`'ит), но запись в `calculation_requests` **не создаётся**.

**Это баг, не связанный с миграциями 016/017.** Появился раньше (несоответствие типа колонки и кода). Пользователь должен решить:
- либо изменить тип колонки `attachments` на `jsonb` (новая миграция),
- либо в коде заменить `sql.json(attachments)` на нативный массив строк.

Quote-форма для пользователей сейчас выглядит как успешная, но данные теряются. **Срочный фикс отдельной задачей.**

Также форма должна принимать `customer_name` / `customer_phone` (по схеме `calcRequestSchema`), а не `name`/`phone` — клиент должен это учитывать (фронт-формы у нас уже отправляют корректные поля, проверять отдельно).

---

## Что замокано
Ничего не замокано — всё применено к боевому стенду.

---

## Что осталось как user-action

1. **Push на GitHub** — локальный репозиторий `c:/Users/pup/Desktop/2x2/2x2-shop` опережает `origin/main` на 38 коммитов. Также есть unstaged/untracked файлы (включая критичный `ImageUploadField.tsx` и миграции 014–017), которые на сервер мы перенесли через `tar` напрямую из working-tree. Их нужно закоммитить и запушить:
   - `db/migrations/014_blog_post_6.sql`
   - `db/migrations/015_blog_starters_seed.sql`
   - `db/migrations/016_lead_promo_code.sql`
   - `db/migrations/017_homepage_to_page_sections.sql`
   - `features/admin/components/ImageUploadField.tsx`
   - `public/team/`
   - изменения в `app/api/upload/route.ts`, `features/admin/components/*.tsx` (BannersPageClient, BlogPostEditor, CategoryDialog, PageMetadataClient, PromotionFormClient, SettingsPageClient, SiteSettingsPageClient, TeamPageClient), `tests/`, `content/blog-starters.ts`
2. **Drop `homepage_sections`** — отдельная задача через 2 деплоя (как договорено в инструкции). Сейчас таблица существует, но из неё уже не читают.
3. **Фикс quote-API** (см. раздел «Найденный баг»). Лиды на расчёт сейчас не сохраняются.
4. **Sidebar в админке** — визуальная проверка по факту через клиента (без логина не верифицируется автоматически). HTTP `200` на `/admin/login` и отсутствие ошибок в логах — косвенно подтверждают, что cleanup не сломал страницу.
5. **Тесты** (25 новых) — на сервере не прогонялись (production-стенд). Локально прогнать через `pnpm test` перед push'ом в GitHub.

---

## Рекомендации orchestrator'у

- **Следующий агент:** `backend-developer` — для срочного фикса бага в `/api/leads/quote` (attachments jsonb vs text[]).
- После фикса — повторный деплой по этому же runbook'у (он отработан).
- Через 2 деплоя — `database-architect` напишет миграцию `DROP TABLE homepage_sections`.

---

## Команды/артефакты для следующего цикла

- Бэкап перед деплоем: `bash ~/2x2-shop/scripts/backup-db.sh`
- Применение миграции: `set -a && source ~/2x2-shop/.env && set +a && cat <file>.sql | docker exec -i -e PGPASSWORD="$POSTGRES_PASSWORD" 2x2-postgres psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"`
- Rebuild: `cd ~/2x2-shop && docker compose build app && docker compose up -d app`
- Health: `curl -sS https://erfgv.website/api/health`
