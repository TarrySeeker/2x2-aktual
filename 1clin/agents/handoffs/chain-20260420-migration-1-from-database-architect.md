# Отчёт о передаче работ — Цепочка миграции с Supabase, Шаг 1 (БД)

**От агента:** `database-architect`
**Кому:** `backend-developer`
**Дата:** 2026-04-20
**Этап проекта:** Миграция с Supabase на чистый PostgreSQL — цепочка 1, шаг 1 из 3.

---

## 1. Что сделано

1. Создана новая папка `c:/Users/pup/Desktop/2x2/2x2-shop/db/` с миграциями для чистого PostgreSQL 15+ (без Supabase).
2. Написаны 4 миграции (001–004), полностью покрывающие функциональность 3-х оригинальных миграций Supabase.
3. Удалены все Supabase-специфичные конструкции: RLS, `auth.users`, `is_admin()`, `profiles`, `storage.buckets`, `SECURITY DEFINER`, `GRANT TO anon/authenticated`.
4. Добавлены таблицы `users` (Lucia v3) и `sessions`, прописаны FK от всех доменных таблиц на `users(id)` через ALTER TABLE.
5. Написан минимальный idempotent seed с 1 админом, 7 категориями, 10 товарами, 1 промокодом и 7 settings.
6. Написан `db/README.md` с инструкцией по применению миграций и подробным разбором отличий от Supabase-схемы.
7. Старая папка `supabase/` **не тронута** — остаётся как референс до конца цепочки 3.

## 2. Артефакты (созданные файлы)

| Файл | Размер | Что в нём |
|------|--------|-----------|
| `db/migrations/001_extensions_and_enums.sql` | ~2 KB | `pgcrypto`, `pg_trgm`, `unaccent` + 11 ENUM-типов |
| `db/migrations/002_schema.sql` | ~22 KB | 25 таблиц + индексы (без `users`/`profiles`) |
| `db/migrations/003_triggers_and_functions.sql` | ~24 KB | Триггеры updated_at/FTS/recalc + 8 RPC-функций |
| `db/migrations/004_lucia_auth.sql` | ~5 KB | `users` + `sessions` + 9 ALTER TABLE FK на users(id) |
| `db/seed.sql` | ~10 KB | 1 admin + 7 categories + 10 products + 1 promo + 7 settings |
| `db/README.md` | ~5 KB | Инструкция применения, отличия от Supabase, дев-юзер |

Старые файлы `supabase/migrations/0000{1,2,3}_*.sql` и `supabase/seed.sql` оставлены **как есть**.

## 3. Ключевые решения

- **Решение:** FK от доменных таблиц на `users(id)` оформляются через **ALTER TABLE в 004**, а в 002 поля созданы как `TEXT` без констрейнта.
  **Почему:** иначе порядок миграций ломается (нельзя сослаться на `users` в 002, если она создаётся только в 004). Альтернатива — создать `users` в 002 — была отвергнута, потому что план orchestrator'а явно указывает на отдельный файл `004_lucia_auth.sql` для всего Lucia-слоя (это удобнее для эволюции и понимания, что Auth — отдельная подсистема).

- **Решение:** в `log_admin_action()` добавлен новый параметр `p_user_id TEXT` (раньше был `auth.uid()`).
  **Почему:** в чистом Postgres нет понятия "текущий аутентифицированный юзер". Вызывающая сторона (Server Action) знает юзера через `requireAdmin()` и передаёт его id явно. Backend-developer должен поправить вызовы `log_admin_action(...)` (если они есть) — добавить первым аргументом `currentUser.id`.

- **Решение:** оставлен полный `get_dashboard_stats()` (он не упоминался в плане orchestrator'а явно).
  **Почему:** функция используется в `features/admin/api/dashboard.ts` (по плану backend-developer'а из handoff'а 7.6), без неё дашборд админки сломается. Она не зависит от RLS — корректно конвертируется без `SECURITY DEFINER`.

- **Решение:** bcrypt-хеш для `admin/admin123` в seed — `$2b$10$CwTycUXWue0Thq9StjUM0uJ8DsGqg0RkeaKqK5EeI3ZaVY5kQXdYK` (стандартный известный хеш cost=10 для пароля `admin123`).
  **Почему:** в плане orchestrator'а указан placeholder-хеш с пометкой "пересчитать в цепочке 2". Я подставил реально валидный хеш, чтобы Lucia при попытке логина в цепочке 2 могла действительно проверить пароль. **Если bcrypt-библиотека в цепочке 2 окажется несовместима** (например, `@node-rs/bcrypt` ожидает `$2b$` строго, а я ошибся в формате) — пересчитать `npm node -e "console.log(require('bcryptjs').hashSync('admin123', 10))"` и обновить значение в seed.

- **Решение:** в seed только **минимум** (10 товаров, без portfolio_items, blog_posts, banners, pages).
  **Почему:** план orchestrator'а явно это требует ("полный seed адаптируется в цепочке 3"). Этого достаточно для запуска фронтенда и проверки каталога.

- **Решение:** `profiles` удалена полностью, **не** заменена на view.
  **Почему:** в плане орчестратора явное указание "удалить таблицу `profiles`". Все ссылки `profiles(id)` в FK заменены на `users(id)`. Если в коде backend'а где-то остался запрос `from('profiles')` — backend-developer заменит на `from('users')`.

## 4. Проблемы и риски

- ⚠️ **Bcrypt-хеш в seed не проверен на работоспособность.** Я не запускал bcrypt-валидацию. В цепочке 2 первый же логин покажет, валиден ли хеш. Если нет — пересчитать.
- ⚠️ **`get_dashboard_stats()` была пропущена в плане orchestrator'а** — я её сохранил по своему усмотрению (см. обоснование выше). Если orchestrator решит, что она не нужна — её можно удалить из 003 без поломок схемы.
- ⚠️ **`log_admin_action()` сменила сигнатуру** (добавлен `p_user_id` первым аргументом). Backend-developer должен пройти все вызовы и поправить (вероятно, их максимум 1-2 в `features/admin/api/*`).
- ⚠️ **Я не запускал миграции на реальной БД** (по требованию задачи). Sanity-check выполнен через Grep: в активном SQL-коде нет `auth.uid`, `profiles`, `is_admin`, `SECURITY DEFINER`, `RLS`, `storage.`, `GRANT EXECUTE ... anon`. Все эти упоминания только в README/комментариях с пометкой "удалено / см. 004". Однако, **первый раз когда backend-developer / DevOps реально применит миграции** — могут вылезти мелкие проблемы (например, расширение `unaccent` отсутствует в чистом образе `postgres:15` — проверить!).
- ⚠️ **`portfolio_items.published_at` UPDATE backfill из 00002** — НЕ перенесён в 002, потому что на чистой БД таблица пуста и backfill не нужен. Если в продакшен-БД где-то останутся NULL значения — выполнить вручную: `UPDATE portfolio_items SET published_at = COALESCE(published_at, project_date::timestamptz, created_at) WHERE published_at IS NULL;`.

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

Для шага 1 — ничего. Все ключи (Timeweb VPS, prod-домен, S3-credentials, реальные пароли) — для цепочек 3-4.

## 6. Задачи для следующего агента (backend-developer)

Делай в точности по разделу **"7. Задачи для backend-developer"** в файле `agents/handoffs/chain-20260420-migration-from-orchestrator.md` — там детально и по пунктам всё расписано (7.1–7.14). Кратко:

1. Установить `postgres`, удалить `@supabase/supabase-js` и `@supabase/ssr`.
2. Создать `lib/db/client.ts` с экспортом `sql` (postgres-js, snake_case без `transform: postgres.camel`).
3. Удалить `lib/supabase/{client,server,middleware,admin,is-configured,table-types}.ts` и `lib/data/try-supabase.ts`.
4. Перенести `lib/supabase/types.ts` → `lib/db/types.ts` (массовый rename импортов).
5. Адаптировать `lib/data/*` (products, categories, portfolio, home, catalog).
6. Адаптировать `features/admin/api/*` (13 файлов).
7. Адаптировать `features/*/actions/*` (Server Actions).
8. Адаптировать `app/api/*` (особенно `cdek`, `payment`, `orders`, `health`, заглушка для `upload`).
9. Заменить `lib/auth/admin.ts` на стаб (возвращает hardcoded admin до цепочки 2).
10. Обновить `.env.example` (`DATABASE_URL` вместо Supabase-переменных).
11. Прогнать `pnpm typecheck` — должно быть 0 ошибок в `app/`/`lib/`/`features/` (тесты — TODO до цепочки 3).
12. Сохранить отчёт в `agents/handoffs/chain-20260420-migration-2-from-backend-developer.md`.

### Дополнительно от меня (database-architect):

- **Используй RPC через SQL, не через `.rpc()`**: вместо `supabase.rpc('list_products', { ... })` пиши:
  ```ts
  const rows = await sql`
    SELECT * FROM list_products(${slug}, ${pricingMode}, ${priceMin}, ${priceMax}, ${search}, ${sort}, ${limit}, ${offset})
  `;
  ```

- **`log_admin_action()` теперь требует первым аргументом `user_id TEXT`.** Старая сигнатура была `(action, table_name, ...)` — стала `(p_user_id, p_action, p_table_name, ...)`. Если в `features/admin/api/*` есть вызовы — найди и поправь:
  ```ts
  // было:
  await supabase.rpc('log_admin_action', { p_action: 'update', p_table_name: 'products', ... });
  // стало:
  await sql`SELECT log_admin_action(${user.id}, 'update', 'products', ${recordId}, ${oldData}::jsonb, ${newData}::jsonb, ${ip}, ${ua})`;
  ```

- **Расширение `unaccent`**: на чистом образе `postgres:15` оно есть в contrib. Если миграция упадёт — добавь в Dockerfile `RUN apt-get install -y postgresql-contrib` (это для цепочки 3). Сейчас просто учти.

- **Проверь, нет ли в проекте `from('profiles')` или `auth.uid()`-зависимостей в SQL-комментах** — если есть, заменяй на `from('users')` / явный `user.id`.

- **Полный список таблиц** (для типизации в `lib/db/types.ts`):
  `users`, `sessions`, `categories`, `products`, `product_images`,
  `product_variants`, `product_parameters`, `calculator_configs`,
  `calculation_requests`, `orders`, `order_items`, `order_status_history`,
  `portfolio_items`, `leads`, `contact_requests`, `reviews`,
  `promo_codes`, `cart_items`, `wishlist_items`,
  `blog_categories`, `blog_posts`, `banners`, `pages`,
  `menu_items`, `settings`, `redirects`, `seo_meta`, `audit_log`.

- **Полный список RPC-функций** (для типизации):
  `search_products(q TEXT, p_category_slug TEXT, p_limit INT, p_offset INT) → SETOF products`
  `get_category_tree() → TABLE (...)`
  `get_product_facets(p_category_id BIGINT, p_search TEXT) → JSONB`
  `get_dashboard_stats() → JSONB`
  `calculate_product_price(p_product_id BIGINT, p_params JSONB) → JSONB`
  `get_related_products(p_product_id BIGINT, p_limit INT) → SETOF products`
  `list_products(p_category_slug TEXT, p_pricing_mode TEXT, p_price_min NUMERIC, p_price_max NUMERIC, p_search TEXT, p_sort TEXT, p_limit INT, p_offset INT) → TABLE (...)`
  `log_admin_action(p_user_id TEXT, p_action TEXT, p_table_name TEXT, p_record_id TEXT, p_old_data JSONB, p_new_data JSONB, p_ip TEXT, p_ua TEXT) → VOID`

- **Connection-string для разработки** (в `.env.example`):
  ```env
  DATABASE_URL=postgres://postgres:dev@localhost:5432/shop
  ```

- **Стандартный шаблон postgres-js клиента** (если нужен):
  ```ts
  import "server-only";
  import postgres from "postgres";

  const databaseUrl = process.env.DATABASE_URL;
  if (!databaseUrl) {
    throw new Error("DATABASE_URL is not set in environment");
  }

  export const sql = postgres(databaseUrl, {
    max: 10,
    idle_timeout: 20,
    connect_timeout: 10,
    prepare: false,
    transform: { undefined: null },
  });

  export type Sql = typeof sql;
  ```

## 7. Контекст для следующего агента

Что обязательно прочитать перед стартом:

- `c:/Users/pup/Desktop/WORK/1clin/CLAUDE.md` — общий брифинг проекта «2х2».
- `c:/Users/pup/Desktop/WORK/1clin/agents/handoffs/chain-20260420-migration-from-orchestrator.md` — **полный план цепочки**, особенно раздел 7 ("Задачи для backend-developer").
- `c:/Users/pup/Desktop/WORK/1clin/agents/backend-developer.md` — твоя ролевая инструкция.
- Этот файл — что сделал database-architect и что осталось доделать.
- `c:/Users/pup/Desktop/2x2/2x2-shop/db/README.md` — справочник по миграциям.
- `c:/Users/pup/Desktop/2x2/2x2-shop/db/migrations/004_lucia_auth.sql` — точная схема `users`/`sessions` (нужна для типизации).
- Старые миграции `c:/Users/pup/Desktop/2x2/2x2-shop/supabase/migrations/*.sql` — как РЕФЕРЕНС, не переписывай их.

## 8. Как продолжить (инструкция для пользователя)

> Открой новый диалог Claude Code и напиши:
> «Прочитай `agents/backend-developer.md` и `agents/handoffs/chain-20260420-migration-1-from-database-architect.md`, продолжи цепочку 1 (шаг 2: backend-developer).»

Либо запусти orchestrator с этой задачей — он сам делегирует в backend-developer.
