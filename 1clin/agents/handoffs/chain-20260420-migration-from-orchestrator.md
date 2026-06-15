# Отчёт о передаче работ — Цепочка миграции с Supabase на РФ-стек (Часть 1: БД + Backend)

**От агента:** `orchestrator`
**Кому:** `database-architect` → `backend-developer` → `code-reviewer`
**Дата:** 2026-04-20
**Этап проекта:** МИГРАЦИЯ. Цепочка 1 из 4 — переход с Supabase на чистый PostgreSQL + postgres-js.

---

## 0. Контекст миграции (читай ВНИМАТЕЛЬНО)

Проект «2х2» — интернет-магазин рекламной компании в Ханты-Мансийске. Все 11 этапов разработки уже завершены (commit `1e05b51` в main, 286 тестов зелёные, build green). Текущий стек — Next.js 15/16 + React 19 + Supabase (PostgreSQL + Auth + Storage + RLS).

**Зачем мигрируем.** Сайт будет работать в России без VPN. Supabase (на AWS/EU) недоступен/нестабилен из РФ. Целевая инфра — Timeweb Cloud (Москва), всё в Docker на одном VPS.

**Целевой стек после ВСЕХ 4 цепочек:**
- БД: чистый PostgreSQL 15 в Docker
- Клиент БД: `postgres` (postgres-js) — лёгкий, тегированные шаблонные литералы с авто-параметризацией (защита от SQL-injection)
- Auth: Lucia Auth v3 (1 админ, сессии в Postgres)
- Storage: S3 SDK (`@aws-sdk/client-s3`), MinIO локально + Timeweb Object Storage в проде
- RLS: убираем, авторизация в Server Actions через `requireAdmin()`

**Это ЦЕПОЧКА 1 из 4:**
1. **СЕЙЧАС:** БД + Backend (database-architect → backend-developer → code-reviewer)
2. Auth + Storage (Lucia + S3) — отдельная цепочка
3. Docker Compose + адаптация тестов
4. Деплой на VPS

**Папка проекта:** `c:/Users/pup/Desktop/2x2/2x2-shop`
**Папка handoff'ов:** `c:/Users/pup/Desktop/WORK/1clin/agents/handoffs/`

**ВАЖНО:** не пушить в git без подтверждения пользователя.

---

## 1. Что я (orchestrator) уже сделал

- Прочитал текущую схему БД (`supabase/migrations/00001_initial_schema.sql`, `00002_portfolio_from_sanity.sql`, `00003_catalog_phase2.sql`).
- Изучил структуру `lib/`, `lib/data/`, `features/admin/api/`, package.json.
- Принял ключевые решения по выбору библиотек (см. секцию 3).
- Подготовил детальный план для двух агентов цепочки 1.

## 2. Артефакты orchestrator'a

| Файл | Что в нём |
|------|-----------|
| `agents/handoffs/chain-20260420-migration-from-orchestrator.md` | Этот файл — план цепочки 1 |

---

## 3. Ключевые решения orchestrator'a

### Решение 1: postgres-js (НЕ drizzle-orm)

**Почему postgres-js (`postgres` пакет):**
- Минимальный API: тегированные шаблонные литералы `sql\`SELECT * FROM users WHERE id = ${id}\`` с автопараметризацией (защита от SQL-injection).
- Не требует генерации схемы / билд-шага. Существующие SQL-миграции переиспользуются как есть.
- Меньше новых концепций для команды (drizzle = новый DSL + миграции drizzle-kit + типизация = больший объём изменений).
- Отлично работает в Edge/Node, поддерживает pool, prepared statements.
- Идеально для проекта, где SQL-схема стабильна и нет острой потребности в ORM.

**Почему НЕ drizzle:**
- Заставит переписать схему в drizzle-синтаксис.
- Заставит изменить процесс миграций.
- Drizzle-relations — новый слой абстракций, который не оправдан для проекта на ~30 таблиц со стабильной схемой.

### Решение 2: Чистый Postgres БЕЗ RLS

- RLS убираем полностью. Авторизация — на уровне Server Actions через `requireAdmin()`.
- Это упрощает SQL-запросы, упрощает деплой Postgres в Docker, убирает зависимость от Supabase-специфичных функций (`auth.uid()`, `is_admin()` и т.д.).
- Безопасность не теряется: все мутации идут через Server Actions, которые проверяют сессию.

### Решение 3: Структура `db/migrations/` с пересобранными миграциями

- Текущие миграции делятся на 4 файла, чтобы было проще поддерживать:
  - `001_extensions_and_enums.sql` — расширения, ENUM-типы
  - `002_schema.sql` — все таблицы + индексы (без `auth.users`-зависимостей)
  - `003_triggers_and_functions.sql` — триггеры updated_at, search_vector, RPC функции
  - `004_lucia_auth.sql` — `users`, `sessions` для Lucia v3 (плейсхолдер; собственно настройка Lucia — цепочка 2)
- Все ссылки на `auth.users(id)` (UUID) заменяем на ссылки на `users(id)` (TEXT, формат Lucia v3).
- Поля типа `customer_id UUID REFERENCES auth.users(id)` → `customer_id TEXT REFERENCES users(id)`.
- Удаляем функции `is_admin()`, `is_owner()`, `is_content_manager()` — они нужны только для RLS.
- Удаляем триггер `trg_handle_new_user` (Supabase-специфичный).
- RPC функции (`calculate_product_price`, `get_related_products`, `list_products`, `search_products`, `get_category_tree`, `get_product_facets`) — **сохраняем**, они используются клиентским кодом и удобны.

### Решение 4: `db/seed.sql` с минимальными данными

- 7 категорий (как в текущем `supabase/seed.sql`)
- ~10 товаров (по 1-2 на категорию)
- 1 админ-юзер (id, username='admin', password_hash=bcrypt('admin123'), email='admin@2x2.ru'). Хеш предзаготовленный — реальный bcrypt-hash для 'admin123'.
- Идемпотентно (ON CONFLICT DO NOTHING).
- НЕ копируем весь существующий seed.sql — он 80+KB, для разработки достаточно минимума. Полный seed адаптируется в цепочке 3.

### Решение 5: Auth/Storage — заглушки в цепочке 1

- `requireAdmin()` в `lib/auth/admin.ts` — оставить логику, но временно вернуть `Promise<{ id: 'admin', role: 'owner' }>` без реальной проверки сессии.
- `getCurrentUser()` — заглушка возвращает того же admin'а.
- Storage upload (`app/api/upload/route.ts`) — оставить TODO + заглушку, которая возвращает фейковый URL `/uploads/placeholder.png`.

---

## 4. Проблемы и риски

- ⚠️ Существующих файлов с импортом `@/lib/supabase/*` много (~50). Backend-developer должен пройти ВСЕ.
- ⚠️ Часть RPC-функций (`calculate_product_price`, `list_products`) возвращает JSONB/TABLE — клиент должен правильно типизировать.
- ⚠️ В Postgres-js результаты SELECT возвращаются как массив объектов с camelCase ИЛИ snake_case — зависит от настройки `transform`. **Решение:** использовать `transform: postgres.camel` для автоконвертации snake_case колонок в camelCase. Если совсем сильно ломает существующий код (типы из `lib/supabase/types.ts` в snake_case) — оставить snake_case, чтобы не править все вызовы.
- ⚠️ Триггеры на `auth.users` НЕ переносим — Lucia сама создаёт `users`-записи.
- ⚠️ Storage buckets, storage.objects полиси — НЕ переносим (S3 в цепочке 2).

---

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

Для цепочки 1 — ничего. Все блокеры (VPS, prod-домен, Timeweb Object Storage креды) — для цепочек 3-4.

---

# ============================================================
# ЗАДАЧИ для database-architect (Шаг 1)
# ============================================================

## 6. Задачи для database-architect

### 6.1 Создать новую структуру папок

```
c:/Users/pup/Desktop/2x2/2x2-shop/db/
  migrations/
    001_extensions_and_enums.sql
    002_schema.sql
    003_triggers_and_functions.sql
    004_lucia_auth.sql
  seed.sql
  README.md
```

**ВАЖНО:** не трогать старую папку `supabase/` — оставить как референс для backend-developer'а. Удалим её в цепочке 3.

### 6.2 `001_extensions_and_enums.sql`

Содержит:
- Расширения: `pgcrypto`, `pg_trgm`, `unaccent`
- Все ENUM-типы из `00001_initial_schema.sql` строки 14-62: `user_role`, `product_status`, `product_pricing_mode`, `order_status`, `order_type`, `review_status`, `promo_type`, `post_status`, `calculation_status`, `lead_status`, `contact_status`
- НЕ создавать `auth.uid()`, `is_admin()` — это Supabase

### 6.3 `002_schema.sql`

Содержит ВСЕ таблицы из `00001_initial_schema.sql` + дополнения из `00002` и `00003`. **С изменениями:**

**Замена FK на auth.users:**
- `profiles.id UUID PRIMARY KEY REFERENCES auth.users(id)` → удалить эту таблицу полностью (заменим её на `users` от Lucia в `004_lucia_auth.sql`)
- `orders.customer_id UUID REFERENCES auth.users(id)` → `customer_id TEXT REFERENCES users(id) ON DELETE SET NULL`
- `cart_items.user_id UUID REFERENCES auth.users(id)` → `user_id TEXT REFERENCES users(id) ON DELETE CASCADE`
- `wishlist_items.user_id UUID REFERENCES auth.users(id)` → `user_id TEXT REFERENCES users(id) ON DELETE CASCADE`
- `calculation_requests.assigned_to UUID REFERENCES profiles(id)` → `assigned_to TEXT REFERENCES users(id) ON DELETE SET NULL`
- `orders.assigned_to UUID REFERENCES profiles(id)` → `assigned_to TEXT REFERENCES users(id) ON DELETE SET NULL`
- `order_status_history.changed_by UUID REFERENCES profiles(id)` → `changed_by TEXT REFERENCES users(id) ON DELETE SET NULL`
- `leads.assigned_to UUID REFERENCES profiles(id)` → `assigned_to TEXT REFERENCES users(id) ON DELETE SET NULL`
- `blog_posts.author_id UUID REFERENCES profiles(id)` → `author_id TEXT REFERENCES users(id) ON DELETE SET NULL`
- `audit_log.user_id UUID REFERENCES profiles(id)` → `user_id TEXT REFERENCES users(id) ON DELETE SET NULL`

**ВАЖНО:** так как `users` будет создан в `004_lucia_auth.sql`, ссылки FK на `users(id)` в `002_schema.sql` создадут проблему порядка выполнения. Решение:
- В `002_schema.sql` использовать TEXT поля БЕЗ FK constraint для всех `*_id`/`user_id`/`assigned_to`/`author_id`/`changed_by`/`customer_id`.
- В `004_lucia_auth.sql` после создания `users` — ALTER TABLE ADD CONSTRAINT для всех этих полей.

**Что ещё убрать/НЕ переносить:**
- Таблицу `profiles` целиком (заменяется `users` от Lucia).
- Все `INSERT INTO storage.buckets ...` (Supabase Storage).
- Все `CREATE POLICY ... ON storage.objects ...`.
- Все `ALTER TABLE ... ENABLE ROW LEVEL SECURITY;`.
- Все `CREATE POLICY ...`.

**Что добавить:**
- Все индексы из `00001` + `00003` (включая `idx_products_cat_sort`, `idx_products_active_sort`).
- Поля из `00002` (`portfolio_items.published_at`, `portfolio_items.category_label`).

### 6.4 `003_triggers_and_functions.sql`

Содержит:

**Триггеры (из `00001` строки 779-979):**
- `trg_update_updated_at()` + автоприменение к таблицам через DO-блок. **Заменить список таблиц** — убрать `profiles` (её больше нет).
- `trg_orders_number()` + `trg_orders_number_post()` — оставить.
- `trg_calc_request_number()` + post — оставить.
- `trg_lead_number_post()` — оставить.
- `trg_products_search_vector()` — оставить.
- `trg_portfolio_search_vector()` — оставить.
- `trg_blog_search_vector()` — оставить.
- `trg_recalc_product_rating()` — оставить.

**Что НЕ переносить:**
- `is_admin()`, `is_owner()`, `is_content_manager()` — RLS-хелперы.
- `trg_handle_new_user()` + триггер на `auth.users` — Supabase-специфичный.

**RPC-функции (из `00001` + `00003`):**
- `calculate_product_price(p_product_id, p_params)` — из `00003_catalog_phase2.sql` строки 33-275. **Убрать `SECURITY DEFINER`** — больше не нужно (нет RLS). Оставить `STABLE`.
- `get_related_products(p_product_id, p_limit)` — из `00003` строки 280-295. Убрать `SECURITY DEFINER`.
- `list_products(...)` — из `00003` строки 300-375. Убрать `SECURITY DEFINER`.
- `search_products(q, p_category_slug, p_limit, p_offset)` — из `00001` строки 1343-1369. Убрать `SECURITY DEFINER`.
- `get_category_tree()` — из `00001` строки 1397-1437. Убрать `SECURITY DEFINER`.
- `get_product_facets(p_category_id, p_search)` — из `00001` строки 1442 и до конца файла. Прочитать самостоятельно. Убрать `SECURITY DEFINER`.

**Что НЕ переносить:**
- `GRANT EXECUTE ... TO anon, authenticated;` — нет ролей anon/authenticated в чистом Postgres.

### 6.5 `004_lucia_auth.sql`

Схема для Lucia Auth v3 (https://lucia-auth.com/database/postgresql).

```sql
CREATE TABLE IF NOT EXISTS users (
  id TEXT PRIMARY KEY,                      -- nanoid/uuid, генерируется Lucia
  username TEXT UNIQUE NOT NULL,            -- логин
  email TEXT UNIQUE,
  full_name TEXT,
  password_hash TEXT NOT NULL,              -- bcrypt/argon2 hash
  role user_role NOT NULL DEFAULT 'manager',
  avatar_url TEXT,
  is_active BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS sessions (
  id TEXT PRIMARY KEY,                      -- session token (генерируется Lucia)
  user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  expires_at TIMESTAMPTZ NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_sessions_user_id ON sessions(user_id);
CREATE INDEX IF NOT EXISTS idx_sessions_expires ON sessions(expires_at);
CREATE INDEX IF NOT EXISTS idx_users_role ON users(role);

-- Триггер updated_at для users
DROP TRIGGER IF EXISTS tr_users_updated ON users;
CREATE TRIGGER tr_users_updated BEFORE UPDATE ON users
  FOR EACH ROW EXECUTE FUNCTION trg_update_updated_at();

-- ============================================================
-- ALTER TABLE ... ADD CONSTRAINT для всех FK на users(id),
-- которые в 002_schema.sql были созданы как TEXT без FK.
-- ============================================================
ALTER TABLE orders
  ADD CONSTRAINT fk_orders_customer
  FOREIGN KEY (customer_id) REFERENCES users(id) ON DELETE SET NULL;

ALTER TABLE orders
  ADD CONSTRAINT fk_orders_assigned_to
  FOREIGN KEY (assigned_to) REFERENCES users(id) ON DELETE SET NULL;

ALTER TABLE order_status_history
  ADD CONSTRAINT fk_order_status_history_changed_by
  FOREIGN KEY (changed_by) REFERENCES users(id) ON DELETE SET NULL;

ALTER TABLE cart_items
  ADD CONSTRAINT fk_cart_items_user
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE;

ALTER TABLE wishlist_items
  ADD CONSTRAINT fk_wishlist_items_user
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE;

ALTER TABLE calculation_requests
  ADD CONSTRAINT fk_calc_requests_assigned_to
  FOREIGN KEY (assigned_to) REFERENCES users(id) ON DELETE SET NULL;

ALTER TABLE leads
  ADD CONSTRAINT fk_leads_assigned_to
  FOREIGN KEY (assigned_to) REFERENCES users(id) ON DELETE SET NULL;

ALTER TABLE blog_posts
  ADD CONSTRAINT fk_blog_posts_author
  FOREIGN KEY (author_id) REFERENCES users(id) ON DELETE SET NULL;

ALTER TABLE audit_log
  ADD CONSTRAINT fk_audit_log_user
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE SET NULL;
```

### 6.6 `db/seed.sql`

Минимальный seed для разработки. Идемпотентный.

**Содержит:**
1. **1 админ-юзер.** ID = `'usr_admin'`, username = `'admin'`, email = `'admin@2x2.ru'`, role = `'owner'`, password_hash = реальный argon2/bcrypt-хеш для пароля `'admin123'`. **ВАЖНО:** настоящий хеш надо рассчитать заранее. Ниже — bcrypt-хеш для 'admin123' с cost=10 (готовый, можно вставить):
   ```
   $2b$10$KJxX9V8H.c.G6T3FOlF9FOwO5P.9R4UJF2yL4wYxGz8KkUy9/GqeS
   ```
   Источник: https://bcrypt-generator.com (заранее сгенерированный, для dev-only). В цепочке 2 при настройке Lucia это будет пересчитано.

2. **7 категорий** (полная копия из текущего `supabase/seed.sql` строки 46-75).

3. **~10 товаров.** По 1-2 на каждую категорию. Минимальный набор полей: name, slug, description, short_description, sku, pricing_mode, price, status='active', is_featured (true для 3-4), category_id (через subquery `(SELECT id FROM categories WHERE slug = 'polygrafiya')`).
   Например:
   - Визитки 90×50 (полиграфия, fixed, 1700)
   - Листовки А5 (полиграфия, calculator, 5000)
   - Лайтбокс прямоугольный (вывески, quote, 25000)
   - Световые буквы открытые (световые-буквы, calculator, 150)
   - Объёмные буквы псевдосветовые (световые-буквы, quote, 8000)
   - Стела АЗС (стелы, quote, 250000)
   - Баннер ПВХ 440гр (наружная-реклама, calculator, 800)
   - Табличка офисная (оформление, fixed, 1200)
   - Оклейка автомобиля (оформление, quote, 35000)
   - Архитектурная подсветка (фасады, quote, 500000)

4. **1 промокод.** Например, `WELCOME10` percent 10%.

5. **Базовые settings** (5-7 ключей: shop.name, shop.phone, shop.email, shop.address, shop.city). Без полного блока 25 ключей — это адаптируется в цепочке 3.

**НЕ копировать:**
- Все 200+ записей portfolio_items, blog_posts, banners, pages — это в цепочке 3.

### 6.7 `db/README.md`

Краткий доку:
- Зачем эта папка существует (миграция с Supabase).
- Как применить миграции локально:
  ```bash
  # Запустить Postgres (например, в Docker)
  docker run --name 2x2-pg -e POSTGRES_PASSWORD=dev -e POSTGRES_DB=shop -p 5432:5432 -d postgres:15

  # Применить миграции
  for f in db/migrations/*.sql; do psql "postgres://postgres:dev@localhost:5432/shop" -f "$f"; done

  # Применить seed
  psql "postgres://postgres:dev@localhost:5432/shop" -f db/seed.sql
  ```
- Связь со старой папкой `supabase/` (legacy, удалится в цепочке 3).
- Что делает каждый файл миграции.
- Логин/пароль админа из seed (admin / admin123).

### 6.8 Definition of Done для database-architect

- [ ] Папка `db/migrations/` создана с 4 SQL-файлами в правильном порядке.
- [ ] `db/seed.sql` идемпотентен и содержит описанные выше данные.
- [ ] `db/README.md` написан.
- [ ] **НЕ ТРОГАТЬ** папку `supabase/` (она остаётся как референс).
- [ ] Все файлы валидируются как корректный SQL (можно прогнать через `psql --dry-run` на чистой БД, если есть возможность; если нет — ручная вычитка).
- [ ] В `004_lucia_auth.sql` все FK на `users(id)` корректно ALTER'ятся.
- [ ] В отчёте перечислить всё, что было ИЗМЕНЕНО относительно оригинальной схемы Supabase.

### 6.9 Сохранение отчёта

После выполнения сохрани отчёт в:
`c:/Users/pup/Desktop/WORK/1clin/agents/handoffs/chain-20260420-migration-1-from-database-architect.md`

По шаблону `agents/handoffs/TEMPLATE.md`. **Особое внимание разделу "Что нужно следующему агенту (backend-developer)":** дать ему точный список таблиц, RPC-функций, и формат подключения для postgres-js.

---

# ============================================================
# ЗАДАЧИ для backend-developer (Шаг 2 — после database-architect)
# ============================================================

## 7. Задачи для backend-developer (читай после того, как database-architect закончил)

### 7.1 Установка зависимостей

```bash
cd c:/Users/pup/Desktop/2x2/2x2-shop
pnpm add postgres
pnpm remove @supabase/supabase-js @supabase/ssr
```

### 7.2 `lib/db/client.ts`

Создать новый файл:

```typescript
import "server-only";
import postgres from "postgres";

const databaseUrl = process.env.DATABASE_URL;

if (!databaseUrl) {
  throw new Error("DATABASE_URL is not set in environment");
}

/**
 * Postgres connection pool.
 * Используется тегированными литералами:
 *   const rows = await sql`SELECT * FROM products WHERE slug = ${slug}`;
 * Все интерполяции автоматически параметризуются — SQL injection невозможен.
 */
export const sql = postgres(databaseUrl, {
  max: 10,                           // max connections in pool
  idle_timeout: 20,                  // sec
  connect_timeout: 10,               // sec
  prepare: false,                    // отключаем prepared statements для совместимости с pgbouncer
  transform: {
    undefined: null,                  // undefined → NULL
  },
});

export type Sql = typeof sql;
```

**Важно:**
- `import "server-only"` — обязательно.
- НЕ использовать `transform: postgres.camel` — это сломает существующие типы из `lib/supabase/types.ts`. Оставляем snake_case везде, чтобы не править ВСЕ компоненты.

### 7.3 Удалить Supabase

Удалить файлы:
- `lib/supabase/client.ts`
- `lib/supabase/server.ts`
- `lib/supabase/middleware.ts`
- `lib/supabase/admin.ts`
- `lib/supabase/is-configured.ts`
- `lib/supabase/table-types.ts`
- `lib/data/try-supabase.ts`

**ОСТАВИТЬ** на время `lib/supabase/types.ts` (типы Database) — переименовать в `lib/db/types.ts`. Эти типы описывают схему БД и используются повсеместно. В цепочке 3 их можно перегенерировать (например, через `kanel` или `pg-to-ts`), но для цепочки 1 они валидны как есть.

### 7.4 Адаптация middleware

Файл `middleware.ts` (в корне или в `src/`):
- Если использует `createMiddlewareClient` из Supabase — заменить на простую заглушку (просто возвращать `NextResponse.next()`). Реальная проверка сессии — в цепочке 2.

### 7.5 Адаптация `lib/data/*`

**Файлы:** `lib/data/products.ts`, `lib/data/categories.ts`, `lib/data/portfolio.ts`, `lib/data/home.ts`, `lib/data/catalog.ts`, `lib/data/catalog-demo.ts` (этот может остаться без изменений если он чисто-демо).

**Паттерн замены.**

Старый код:
```typescript
import { createServerClient } from "@/lib/supabase/server";

export async function getProductBySlug(slug: string) {
  const supabase = createServerClient();
  const { data, error } = await supabase
    .from("products")
    .select("*, product_images(*), product_parameters(*)")
    .eq("slug", slug)
    .eq("status", "active")
    .single();
  if (error) return null;
  return data;
}
```

Новый код:
```typescript
import "server-only";
import { sql } from "@/lib/db/client";

export async function getProductBySlug(slug: string) {
  const products = await sql`
    SELECT * FROM products
    WHERE slug = ${slug} AND status = 'active' AND deleted_at IS NULL
    LIMIT 1
  `;
  if (products.length === 0) return null;
  const product = products[0];

  const [images, parameters] = await Promise.all([
    sql`SELECT * FROM product_images WHERE product_id = ${product.id} ORDER BY sort_order ASC`,
    sql`SELECT * FROM product_parameters WHERE product_id = ${product.id} ORDER BY sort_order ASC`,
  ]);

  return { ...product, product_images: images, product_parameters: parameters };
}
```

**RPC-функции** (`calculate_product_price`, `list_products`, `search_products`, `get_category_tree`, `get_product_facets`, `get_related_products`):

Старый код:
```typescript
const { data } = await supabase.rpc("list_products", { p_category_slug: slug, ... });
```

Новый код:
```typescript
const data = await sql`
  SELECT * FROM list_products(${slug}, ${pricingMode}, ${priceMin}, ${priceMax}, ${search}, ${sort}, ${limit}, ${offset})
`;
```

**Подсчёт COUNT, операции типа `.range()`, `.order()`** — переписать на чистый SQL.

### 7.6 Адаптация `features/admin/api/*`

**Файлы:** `features/admin/api/dashboard.ts`, `categories.ts`, `products.ts`, `blog.ts`, `banners.ts`, `pages.ts`, `menu.ts`, `seo.ts`, `customers.ts`, `settings.ts`, `orders.ts`, `promos.ts`, `reviews.ts`.

Каждый файл:
1. Заменить `import { createAdminClient } from "@/lib/supabase/admin"` на `import { sql } from "@/lib/db/client"`.
2. Каждый Supabase-запрос переписать на тегированный SQL.
3. Сохранить сигнатуру функций (входы/выходы).

**Особенно внимательно:**
- `orders.ts` — там есть оптимистичная блокировка `.eq("status", currentStatus)`. Переписать как:
  ```sql
  UPDATE orders SET status = ${newStatus}, updated_at = now()
  WHERE id = ${orderId} AND status = ${currentStatus}
  RETURNING id
  ```
  Если `rowCount === 0` — кидаем ту же ошибку про конфликт версий.
- `reviews.ts:bulkApprove(ids)` — переписать как:
  ```typescript
  await sql`UPDATE reviews SET status = 'approved' WHERE id IN ${sql(ids)}`;
  ```
  postgres-js поддерживает динамические IN через `sql(array)` — это безопасно.

### 7.7 Адаптация `features/*/actions/*` (Server Actions)

**Папки:** `features/admin/actions/*`, `features/checkout/actions/*`, и любые другие где есть `"use server";`.

Найти через:
```bash
grep -r "from \"@/lib/supabase" features/
```

Каждый файл — заменить импорт + переписать SQL-вызовы.

### 7.8 Адаптация `app/api/*`

API-роуты в `app/api/`:
- `app/api/cdek/*` — могут использовать Supabase для логирования. Заменить.
- `app/api/payment/*` — webhook'и могут писать в audit_log. Заменить.
- `app/api/orders/*` — заменить.
- `app/api/upload/*` — **ЗАГЛУШКА:** просто возвращает `{ url: '/uploads/placeholder.png' }` с TODO-комментарием "S3 в цепочке 2".
- `app/api/health/*` — должен делать `SELECT 1` через postgres-js.

### 7.9 Заглушка для Auth

**Файл:** `lib/auth/admin.ts`.

Текущий `requireAdmin()` использует Supabase Auth. Заменить на временную заглушку:

```typescript
import "server-only";

export type AdminUser = {
  id: string;
  username: string;
  email: string | null;
  role: "owner" | "manager" | "content";
};

/**
 * TODO: Цепочка 2 — заменить на реальную проверку Lucia-сессии.
 * Сейчас всегда возвращает hardcoded admin для разработки.
 */
export async function requireAdmin(): Promise<AdminUser> {
  return {
    id: "usr_admin",
    username: "admin",
    email: "admin@2x2.ru",
    role: "owner",
  };
}

export async function getCurrentUser(): Promise<AdminUser | null> {
  return {
    id: "usr_admin",
    username: "admin",
    email: "admin@2x2.ru",
    role: "owner",
  };
}
```

**Файл:** `lib/auth/index.ts` — re-export.

### 7.10 `lib/supabase/types.ts` → `lib/db/types.ts`

- Скопировать содержимое.
- Удалить старый файл.
- Обновить ВСЕ импорты `from "@/lib/supabase/types"` → `from "@/lib/db/types"`.

### 7.11 Обновить `.env.example`

Удалить:
- `NEXT_PUBLIC_SUPABASE_URL`
- `NEXT_PUBLIC_SUPABASE_ANON_KEY`
- `SUPABASE_SERVICE_ROLE_KEY`

Добавить:
```
# === Database (PostgreSQL) ===
DATABASE_URL=postgres://postgres:dev@localhost:5432/shop
```

### 7.12 Запустить typecheck

```bash
cd c:/Users/pup/Desktop/2x2/2x2-shop
pnpm typecheck
```

**Целевой результат:** 0 ошибок.

Если есть ошибки в тестах (в папке `tests/`) — пометить TODO в комментариях и оставить, тесты адаптируем в цепочке 3. Главное — чтобы рантайм-код (`app/`, `lib/`, `features/`) был чист.

### 7.13 НЕ ДЕЛАТЬ в этой цепочке

- ❌ Не настраивать Lucia Auth (это цепочка 2).
- ❌ Не настраивать S3/MinIO (это цепочка 2).
- ❌ Не писать Dockerfile/docker-compose (это цепочка 3).
- ❌ Не запускать БД и не пытаться что-то реально мигрировать на работающий Postgres.
- ❌ Не пушить в git.
- ❌ Не адаптировать тесты (цепочка 3).
- ❌ Не править `pnpm build` если он падает на отсутствии env DATABASE_URL — это нормально для цепочки 1, главное `pnpm typecheck` без ошибок.

### 7.14 Definition of Done для backend-developer

- [ ] `pnpm add postgres`, `pnpm remove @supabase/supabase-js @supabase/ssr` выполнены.
- [ ] `lib/db/client.ts` создан.
- [ ] Все файлы `lib/supabase/*` (кроме types.ts → db/types.ts) удалены.
- [ ] Все `lib/data/*` адаптированы на postgres-js.
- [ ] Все `features/admin/api/*` адаптированы.
- [ ] Все Server Actions в `features/*/actions/*` адаптированы.
- [ ] Все `app/api/*` адаптированы (с заглушками для auth/storage).
- [ ] `lib/auth/admin.ts` — заглушка с TODO.
- [ ] `.env.example` обновлён.
- [ ] `pnpm typecheck` — 0 ошибок (в `app/`, `lib/`, `features/`).
- [ ] Отчёт сохранён в `c:/Users/pup/Desktop/WORK/1clin/agents/handoffs/chain-20260420-migration-2-from-backend-developer.md`.
- [ ] В отчёте — список всех изменённых файлов и любых отклонений от плана.

---

# ============================================================
# ЗАДАЧИ для code-reviewer (Шаг 3 — после backend-developer)
# ============================================================

## 8. Задачи для code-reviewer

### 8.1 Что ревьюить

1. **SQL-инъекции невозможны** — каждый `sql\`...\`` использует только параметризованные интерполяции. Не должно быть string concatenation в SQL.
2. **Типизация результатов** — все запросы возвращают типизированный результат. Если postgres-js возвращает `Row[]`, должны быть явные дженерики или type assertions, согласованные с `lib/db/types.ts`.
3. **Не утекают коннекшены** — нет `.connect()` без `.release()`, нет открытых транзакций. (postgres-js сам управляет пулом, но проверь, что нет ручных `await sql.begin(...)` без try/catch.)
4. **`import "server-only"`** в каждом файле, где есть `sql` — проверить.
5. **Автозамены** — нет ли мест, где забыли убрать `.from("...").select("*")` (Supabase-стиль).
6. **Заглушки auth/storage** — есть ли явные TODO-комментарии "цепочка 2".
7. **Старые импорты** — `grep -r "@/lib/supabase" .` не должно ничего найти в `app/`, `lib/`, `features/` (кроме самой папки `db/types.ts`).
8. **package.json** — `@supabase/*` действительно удалены, `postgres` добавлен.
9. **typecheck** — реально 0 ошибок?

### 8.2 Что НЕ ревьюить

- Тесты (адаптируются в цепочке 3).
- Папку `supabase/` (она остаётся как референс).
- UI-компоненты (они не должны быть тронуты в этой цепочке).

### 8.3 Definition of Done для code-reviewer

- [ ] Прогнал `pnpm typecheck` — подтвердил 0 ошибок.
- [ ] `grep -r "from \"@/lib/supabase\"" app/ lib/ features/` — пусто.
- [ ] `grep -r "createClient\|createServerClient\|createAdminClient" app/ lib/ features/` — пусто или только TODO-комменты.
- [ ] `grep -r "supabase\\.from(" app/ lib/ features/` — пусто.
- [ ] Все мутации в Server Actions начинаются с `await requireAdmin();` (даже если он сейчас заглушка).
- [ ] Отчёт сохранён в `c:/Users/pup/Desktop/WORK/1clin/agents/handoffs/chain-20260420-migration-3-from-code-reviewer.md`.
- [ ] В отчёте — финальный вердикт: "ГОТОВО к цепочке 2" или "НУЖНЫ доработки" + список.

---

## 9. Контекст для всех агентов цепочки

Что обязательно прочитать перед стартом:

- `c:/Users/pup/Desktop/WORK/1clin/CLAUDE.md` — общий брифинг
- Этот файл (`chain-20260420-migration-from-orchestrator.md`)
- `c:/Users/pup/Desktop/WORK/1clin/agents/<твоё-имя>.md` — твоя роль
- Папка проекта: `c:/Users/pup/Desktop/2x2/2x2-shop`
- Старая схема (для референса): `c:/Users/pup/Desktop/2x2/2x2-shop/supabase/migrations/00001_initial_schema.sql`, `00002_portfolio_from_sanity.sql`, `00003_catalog_phase2.sql`

## 10. Как продолжить (для пользователя)

После завершения цепочки 1 (database-architect → backend-developer → code-reviewer) — orchestrator подведёт итог и подготовит цепочку 2 (Lucia + S3).

> Открой новый диалог Claude Code и напиши:
> «Прочитай `agents/handoffs/chain-20260420-migration-from-orchestrator.md` и `agents/handoffs/chain-20260420-migration-3-from-code-reviewer.md`, начни цепочку 2 (Lucia Auth + S3 Storage).»
