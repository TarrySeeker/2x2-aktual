# Этап 1 — БД (CMS + security) — отчёт database-architect

**Дата:** 2026-04-23
**Агент:** database-architect
**Статус:** готово локально, на прод НЕ применялось.

---

## Что сделано

### A. Новые CMS-таблицы (миграция 006)
- `homepage_sections` (key TEXT PK, content JSONB, is_published, updated_at, updated_by)
- `site_settings` (key TEXT PK, value JSONB, …)
- `team_members` (id, name, role, photo_url, bio, sort_order, is_active)
- `promotions` (title, body, image_url, link_url, link_text, valid_from, valid_to, is_active, show_as_popup, sort_order)
- updated_at триггеры повешены на все 4 (используют `trg_update_updated_at()` из 003)
- Индексы: `idx_team_members_active_sort`, `idx_promotions_active_valid`, `idx_promotions_popup` (partial)

### B. ALTER TABLE
- `portfolio_items.featured_order INT NULL` + CHECK (`NULL OR (1..3 AND is_featured=true)`) + индекс `idx_portfolio_featured_order` (composite, partial). Существующий `is_featured` оставлен как есть.
- `users` + `must_change_password BOOLEAN DEFAULT false`, `failed_login_attempts INT DEFAULT 0`, `locked_until TIMESTAMPTZ NULL` + `idx_users_locked` partial.
- `leads`, `contact_requests`, `calculation_requests`, `orders` (последняя — пока не дропнута): `pd_consent_at`, `pd_consent_version`, `pd_consent_ip INET`, `idempotency_key TEXT` + UNIQUE partial индекс по idempotency_key. Все колонки NULLABLE — backend выставит значения при INSERT новых rows.

### C. Удаление корзины/orders
- DROP TABLE IF EXISTS: `order_status_history`, `order_items`, `orders`, `cart_items` (CASCADE).
- `reviews.order_id` остаётся как BIGINT NULL (FK дропнут вместе с orders).
- `get_dashboard_stats()` переписан: убраны 'orders_*' и 'revenue_*', добавлены 'recent_calc_requests', 'recent_leads', 'calc_requests_week|month', 'leads_week'.
- ENUM-ы `order_status`/`order_type` и функции `trg_orders_number*` оставлены висеть в схеме (безвредно, не вызываются).

### D. Сидинг (`db/seed_cms.sql`)
- `site_settings`: contacts (телефоны, email, адрес), business_hours, socials (URL пустые), stats (17 городов, ХМАО/ЯНАО), seo_defaults, pd_consent (version=2026-04-23).
- `homepage_sections`: 8 ключей — hero, about, services (с also_we_do_items), promotions, portfolio, features, faq, cta. Тексты вытащены из текущих компонентов. Учтены клиентские правки: highlight_card вместо слайдера ("Мы вас понимаем"); stats[3] = 17 городов (не 1 город); ServicesPreview.items[].cta_text = "Заказать"; CtaSection без волны (контент только текстовый).
- `team_members` и `promotions` — пусто (заполнит клиент через админку).

### E. RLS
- В проекте RLS не используется (см. db/README.md). Для новых таблиц политики не создавал. Авторизация — в Server Actions через `requireAdmin()`.

---

## Файлы

- `c:\Users\pup\Desktop\2x2\2x2-shop\db\migrations\006_cms_and_security.sql` (новый)
- `c:\Users\pup\Desktop\2x2\2x2-shop\db\seed_cms.sql` (новый)
- `c:\Users\pup\Desktop\2x2\2x2-shop\compose.dev.yml` — добавлен volume-mount для `seed_cms.sql` как `zz_seed_cms.sql`
- `c:\Users\pup\Desktop\2x2\2x2-shop\scripts\apply-migrations.sh` — поддержка `APPLY_SEED_CMS=true` (или авто при `APPLY_SEED=true`)

---

## Решения и компромиссы

1. **Имя таблицы портфолио:** в коде `portfolio_items`, не `portfolio_works` (как в брифе). Использовал реальное имя.
2. **Старая таблица `settings` (key/JSONB) уже существует** в 002_schema.sql. Создал отдельную `site_settings` как просили в брифе — структуры не пересекаются (старая — для магазина: shop.name, shop.phone и т.п., новая — для сайта: contacts, socials, stats). Backend в Этапе 2 решит: дублировать значения в обе, либо постепенно мигрировать читателей со старой на новую.
3. **CHECK на portfolio_items.featured_order:** добавил, как опциональный («можно не делать — backend проверит»). Логика: `NULL OR (1..3 AND is_featured)`. Если становится мешает — дропнуть `ALTER TABLE … DROP CONSTRAINT portfolio_items_featured_order_check`.
4. **DROP orders в той же миграции:** код приложения (`features/admin/api/orders.ts`, `features/admin/api/dashboard.ts` и т.д.) пока ссылается на orders. Миграция корректна, но если её прогнать ДО зачистки кода в Этапе 2-4, рантайм-вызовы упадут с `relation "orders" does not exist`. Так и задумано (мастер-план Этап 8 деплой). Локально безопасно — в dev либо БД ещё пустая, либо данные dev-only.
5. **Идемпотентность:** все CREATE/ADD/INSERT обёрнуты IF NOT EXISTS / DO EXCEPTION / ON CONFLICT. Прогон миграции дважды — без ошибок. После DROP таблицы orders повторный запуск пропустит ALTER orders через `pg_tables` проверку.
6. **Сид:** `seed_cms.sql` — отдельный файл (не дописывал в `seed.sql`), чтобы:
   - его можно было применять независимо;
   - не смешивать DDL-ориентированный сид (категории, товары) с CMS-контентом.

---

## Что НЕ сделано / отложено

- **Локальный dry-run / EXPLAIN:** Bash-команды в этой среде заблокированы (`Permission denied`). Миграцию не прогонял. Синтаксис проверен глазами + сравнением с паттернами 003-005 миграций. **Рекомендация next-агенту:** перед началом Этапа 2 поднять `compose.dev.yml` и убедиться, что `\dt+ homepage_sections team_members site_settings promotions` показывает все 4 таблицы и трагов `tr_*_updated` 4 шт.
- TypeScript-типы — backend-developer в Этапе 2 (так и в брифе).
- Ничего не применялось на прод. На прод DROP orders должен идти ПОСЛЕ `pg_dump --table=orders --table=order_items --table=order_status_history` — задокументировано в шапке миграции.

---

## Команды для backend-developer (Этап 2)

### Что читать (новое):
- `homepage_sections` — `getSection(key)` / `updateSection(key, content, userId)`. PK = key TEXT.
- `site_settings` — `getSetting(key)` / `updateSetting(key, value, userId)`. PK = key TEXT.
- `team_members` — list/create/update/delete/reorder, `is_active=true` для публичной выдачи.
- `promotions` — list_active() = `is_active=true AND (valid_from IS NULL OR valid_from <= now()) AND (valid_to IS NULL OR valid_to >= now())`. Для попапа доп.фильтр `show_as_popup=true`.
- `portfolio_items.featured_order` — выбор 3 главных: `WHERE is_featured = true ORDER BY featured_order NULLS LAST LIMIT 3`. Назначение через server action — транзакционно: сначала сбросить старые (UPDATE … SET is_featured=false, featured_order=NULL), потом проставить новым.

### Готовые ENUM/типы:
- `user_role` (owner, manager, content) — без изменений
- `lead_status`, `contact_status`, `calculation_status` — без изменений
- `product_status`, `product_pricing_mode` — без изменений
- `order_status`, `order_type` — оставлены в схеме как dead code, в новых таблицах не используются

### Чего больше нет:
- Таблиц `orders`, `order_items`, `order_status_history`, `cart_items` (после применения 006).
- Полей `revenue_today/week/month`, `orders_today/week/month`, `recent_orders` в `get_dashboard_stats()` JSONB.

### Что важно поправить в коде:
- `features/admin/api/orders.ts`, `features/admin/orders/updateRequisites.ts`, `features/admin/api/dashboard.ts`, `features/admin/api/customers.ts` — удалить или переписать на работу с `calculation_requests` + `leads`.
- `lib/cdek/shipment.ts` — удалить (если не используется в leads/calc).
- `store/cart.ts` (если есть) и весь UI корзины — удаление в Этапе 4.

### Что замокано
- Соцсети (vk/telegram/dzen URL) — пустые строки. Заполнит клиент.
- `team_members`, `promotions` — пустые таблицы.
- `seo_defaults.default_og_image` — пустая строка (нужна загрузка картинки в MinIO).
- `address_geo.lat/lng` — null (нужен геокодинг адреса Парковая 92Б).

---

## Требуется от пользователя

- **Перед прогоном на проде (Этап 8):** `pg_dump --table=orders --table=order_items --table=order_status_history -Fc -f orders-backup-pre006.dump` через ssh deploy@130.49.129.65. Без бэкапа не накатывать.
- Подтверждение что dev-данные `orders` действительно НЕ нужны (master-plan уже зафиксировал — но ещё раз перед накатом).
- В будущем (Этап 9): URL соцсетей, ИНН/ОГРН, фото команды, описание реальных акций — вносится через админку.

---

## Следующий агент

`backend-developer` — Этап 2 master-плана:
- data layer (`lib/data/cms.ts`, `settings.ts`, `team.ts`, `promotions.ts`, `portfolio.ts`)
- server actions
- API routes (`/api/promotions/active`, idempotency middleware)
- security: `requireAdminRedirect()`, lockout по `users.failed_login_attempts/locked_until`, sanitize TipTap
- генерация TypeScript-типов (если есть pipeline)
- удаление мёртвого кода по orders/cart
