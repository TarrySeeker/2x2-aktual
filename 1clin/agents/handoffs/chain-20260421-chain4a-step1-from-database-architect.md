# Chain 4a · Step 1 — database-architect → orchestrator

**Дата:** 2026-04-21
**Репо:** `c:\Users\pup\Desktop\2x2\2x2-shop`
**Базовая миграция:** `004_lucia_auth.sql`
**Новая:** `005_pricing_and_payment_refactor.sql`

## Что сделано

### Новая миграция (forward-only, идемпотентная)
`db/migrations/005_pricing_and_payment_refactor.sql`:

1. **products**
   - `DROP COLUMN IF EXISTS price_from` (булевый флаг убран).
   - `ADD COLUMN price_to NUMERIC(12,2) NULL`.
   - CHECK `products_price_to_check`: `price_to IS NULL OR price_to >= price`.
   - Partial index `idx_products_price_to` для не-NULL значений.
   - COMMENTы на `price` / `price_to`.

2. **orders**
   - `DROP COLUMN IF EXISTS payment_url, payment_order_number`.
   - `ADD COLUMN metadata JSONB NOT NULL DEFAULT '{}'::jsonb` — для `metadata.requisites` (бриф упоминал это поле, но в схеме его не было; админка во step 2 будет писать сюда).
   - CHECK `orders_payment_method_check`: `payment_method IN ('bank_transfer','cash')` или NULL.
   - CHECK `orders_payment_status_check`: `payment_status IN ('pending','invoiced','paid','cancelled')`.

3. **RPC `list_products`** — DROP+CREATE: возвращаемая колонка `price_from BOOLEAN` заменена на `price_to NUMERIC`. Сигнатура входных параметров не изменена.

Все DDL обёрнуты в `BEGIN..COMMIT`, констрейнты добавляются через `DO $$ … pg_constraint check … $$` для повторной применимости.

### types/database.ts (ручная синхронизация без supabase-cli)
- `Database.public.Tables.products.Row`: `price_from: boolean` → `price_to: number | null`.
- `Database.public.Tables.orders.Row`:
  - удалены `payment_url`, `payment_order_number`;
  - `payment_method` сужен до `"bank_transfer" | "cash" | null`;
  - `payment_status` сужен до `"pending" | "invoiced" | "paid" | "cancelled"`;
  - добавлено `metadata: Json`.
- `Database.public.Functions.list_products.Returns[*]`: `price_from: boolean` → `price_to: number | null`.

### db/seed.sql
- Колонка `price_from` в INSERT заменена на `price_to`.
- Для 5 позиций задан реалистичный диапазон («от 1 700 до 8 500», «от 150 до 450» и т.д.), для остальных `NULL` (показывается только «от X»).
- Никаких упоминаний `payment_url`/`payment_order_number` в seed не было — править нечего.

### Init-скрипт
`db/init/00_apply_migrations.sh` уже использует wildcard `for f in $MIGRATIONS_DIR/*.sql` — `005_*.sql` подхватится автоматически. Править не пришлось.

## Изменённые файлы

| Файл | Действие |
|------|----------|
| `db/migrations/005_pricing_and_payment_refactor.sql` | NEW |
| `types/database.ts` | edit (3 места) |
| `db/seed.sql` | edit (заголовок INSERT + 10 строк значений) |

## Что замокано
- `metadata.requisites` форма не зафиксирована схемой (jsonb). Конкретный shape (`{ company, inn, kpp, address }`) определит frontend-developer step 2 при правке `OrderDetailClient.tsx`.

## Сделанные допущения
- `metadata` решено добавить в этой же миграции, потому что бриф step 2 (frontend-admin) явно ожидает `orders.metadata.requisites`, а исходная схема такой колонки не имела. Добавлено `NOT NULL DEFAULT '{}'::jsonb` — обратная совместимость 100%.
- Diapazones в seed подобраны эмпирически (визитки 1 700–8 500 при разных тиражах, листовки 5 000–25 000 и т.д.) — даст осмысленный UX в каталоге сразу.
- CHECK на `payment_status` включает `cancelled`, хотя бриф упоминал только три значения. Добавлен превентивно — без него любой переход «отмена до оплаты» сломает заказ.

## Что НЕ трогал (по границе зоны)
- `lib/cdek-pay/`, `app/api/payment/`, `lib/checkout/order-schema.ts`, тесты, frontend-компоненты — всё это step 2 (backend + frontend параллельно).

## Требуется от пользователя
Ничего. Миграцию можно применить через `docker compose down -v && docker compose up -d` (init-скрипт прогонит все `*.sql`). На уже-инициализированной БД нужен ручной `psql -f 005_*.sql`.

## Рекомендация о следующем агенте
**Параллельно:** `backend-developer` (CDEK Pay cleanup, order-schema, /api/orders) + `frontend-developer` (PriceTag, ProductDialog, чекаут, OrderDetailClient).

Обоим обязательно прочитать `chain-20260421-chain4a-from-orchestrator.md` и этот отчёт.
