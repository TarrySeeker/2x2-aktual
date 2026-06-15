# Цепочка: fix-portfolio-and-service-categories

**Дата:** 2026-05-06
**Ветка:** `fix-portfolio-and-service-categories` (создана от `main`)
**Параллельный агент:** работает в ветке `remove-products` (удаление товаров) — НЕ пересекаться по файлам в `app/admin/categories/**`, `features/admin/{api,actions,schemas}/categories.ts`, `lib/data/categories.ts` (это категории ТОВАРОВ — их трогает он).

## Бизнес-задача (от клиента по телефону)

1. **БАГ:** В админке `/admin/content/portfolio` пропали все работы (на витрине могут отображаться через STUB-fallback или тоже отсутствовать — проверить оба места).
2. **ФИЧА:** Дать возможность создавать НОВЫЕ категории услуг прямо из админки.

## Цепочка из 2 подэтапов (объединены, как требует пользователь)

### Подэтап A — Фикс портфолио в админке

**Ведущий агент:** backend-developer
**Поддержка:** database-architect (если окажется, что нужна миграция)

**Контекст для диагностики:**

- На текущем `main` уже применены все фиксы LESSONS_LEARNED Категории 3:
  - `app/admin/content/portfolio/page.tsx` использует `getAllPortfolioForAdmin()` (НЕ `getPortfolio()` витрины)
  - `features/admin/api/portfolio.ts:getAllPortfolioForAdmin` НЕ имеет stub-fallback, на пустой БД возвращает `[]`
  - В `PortfolioPageClient.tsx` есть корректный empty-state «Работ пока нет, нажмите "Добавить работу"»
- Свежие миграции trogalают portfolio_items: добавили `category_id`, `category_label`, `related_product_id`, `featured_order`, `is_featured`, `views_count`, `search_vector`.
- Витрина читает через `getPortfolio()` с stub-fallback на `data/portfolio-stub.ts`.

**Гипотезы (проверить по очереди):**

1. **Реальная причина — БД пустая:** клиент случайно/намеренно удалил все записи. На витрине показывается STUB. Тогда задача:
   - Подтвердить через `SELECT COUNT(*) FROM portfolio_items;`
   - Либо сделать seed-восстановление из `data/portfolio-stub.ts` через одноразовый SQL-скрипт `scripts/restore-portfolio-from-stub.ts`
   - Либо подтвердить, что empty-state корректный, и клиенту нужно просто добавить работы заново (но это ХУДО — клиент видит «пропали» как баг)
2. **SQL падает на новой колонке:** проверить, что миграции `002_schema.sql` + `006_cms_and_security.sql` (раздел B.1) применены на проде/деве. Если нет — `getAllPortfolioForAdmin` ловит exception и возвращает `[]`. Поправить миграции / донакатить.
3. **JSON serialization fail:** новые поля типа `images JSONB` или `search_vector tsvector` не сериализуются — postgres.js падает при decoding. Проверить в `node` REPL.
4. **Auth/role проблема:** функция `requireAdmin()` где-то редиректит, страница не доходит до рендера (но клиент сказал «вижу пустой раздел», значит дошло — гипотеза слабая).

**Definition of Done подэтапа A:**

- Найдена и описана корневая причина в отчёте (с цитатами из логов / SQL-вывода)
- Применён фикс. Возможные варианты:
  - SQL-скрипт восстановления из STUB (если БД пустая) + инструкция запуска для VPS
  - Доп. логирование в `getAllPortfolioForAdmin` чтобы клиент сразу понимал, почему пусто
  - Фикс падающего SQL / миграции
- На локальной БД: после фикса в `/admin/content/portfolio` видно ≥1 работу
- На витрине `/portfolio` — те же работы (опубликованные)
- `pnpm typecheck` зелёный
- Коммит `fix(admin): портфолио в админке — <корневая причина>` в ветке

### Подэтап B — Категории услуг: новая таблица + CRUD-API

**Ведущий агент:** database-architect → backend-developer (одной цепочкой; database-architect делает миграцию, backend-developer пишет data-layer + actions)

**Что нужно:**

Сейчас категории услуг — захардкожены в `lib/services/categories.ts` (5 значений). `services.category` — TEXT-поле. Клиент хочет добавлять НОВЫЕ категории через UI. Решение:

1. **Создать таблицу `service_categories`:**

   ```sql
   CREATE TABLE service_categories (
     id           BIGSERIAL PRIMARY KEY,
     slug         TEXT UNIQUE NOT NULL,            -- 'polygraphy', 'outdoor', ...
     label        TEXT NOT NULL,                   -- 'Полиграфия', 'Наружная реклама'
     description  TEXT,                            -- опционально
     sort_order   INTEGER NOT NULL DEFAULT 0,
     is_published BOOLEAN NOT NULL DEFAULT TRUE,
     created_at   TIMESTAMPTZ NOT NULL DEFAULT NOW(),
     updated_at   TIMESTAMPTZ NOT NULL DEFAULT NOW()
   );

   CREATE INDEX service_categories_published_sort_idx
     ON service_categories(is_published, sort_order);

   -- updated_at trigger через update_updated_at_column (есть в 003)
   ```

2. **Сидинг существующих 5 категорий** из `lib/services/categories.ts` (`ON CONFLICT (slug) DO NOTHING`).

3. **Не делаем FK** `services.category → service_categories.slug` сразу — у `services.category` уже могут быть значения вне этих 5. Просто сидим существующие slug'и, оставляем поле как TEXT, но в UI показываем dropdown ИЗ ТАБЛИЦЫ. Старые legacy-значения отображаем в селекте с пометкой «(не из списка)» — точно как уже сделано для `PortfolioPageClient`.

4. **Data-layer** `features/admin/api/service-categories.ts` (новый файл):
   - `listServiceCategories(): Promise<ServiceCategory[]>` — все, для админки и витрины
   - `listPublishedServiceCategories(): Promise<ServiceCategory[]>` — для группировки на витрине
   - `getServiceCategoryById(id) / getServiceCategoryBySlug(slug)`
   - `createServiceCategory(data) / updateServiceCategory(id, data) / deleteServiceCategory(id)` — с проверкой «нет услуг с этим slug» при удалении (отказывать с понятным сообщением)
   - `reorderServiceCategories(items)` — атомарный batch reorder

5. **Schema** `features/admin/schemas/service-category.ts`:
   - `slug` — `^[a-z0-9_-]+$`
   - `label` — string min 1 max 120
   - `description` — string max 1000 nullable
   - `sort_order` — int >=0
   - `is_published` — boolean
   - **id** в action-схемах — `z.coerce.number().int().positive()` (LESSONS Категория 2)

6. **Server actions** `features/admin/actions/service-categories.ts`:
   - `requireAdmin()` в начале каждой
   - `logAdminAction(...)` после каждой mutation
   - `revalidatePath('/', 'layout')`, `revalidatePath('/services')`, `revalidatePath('/admin/content/services')`, `revalidateTag('service-categories')`

7. **Один источник истины:** `lib/services/categories.ts` теперь должен экспортировать helper `loadServiceCategoriesFromDB()` (server-only) который читает таблицу. Старый `SERVICE_CATEGORIES` массив можно оставить как fallback на случай пустой БД (но в админке — НЕ использовать fallback, как с портфолио). На витрине (`ServicesCards.tsx`) если есть DB — использовать DB; если нет — fallback.

**Definition of Done подэтапа B (только backend, UI в следующей цепочке):**

- Миграция `db/migrations/028_service_categories.sql` создана и идемпотентна (`IF NOT EXISTS`, `ON CONFLICT (slug) DO NOTHING`)
- Миграция накатывается на локальной БД без ошибок
- `features/admin/api/service-categories.ts` написан (с try/catch, dev warn'ом, типами)
- `features/admin/schemas/service-category.ts` написан
- `features/admin/actions/service-categories.ts` написан со всеми guards
- `pnpm typecheck` зелёный
- Коммит `feat(db): таблица service_categories + CRUD data-layer/actions`

## Общие правила

- **Не трогать** файлы из домена «remove-products»: `app/admin/categories/**`, `features/admin/{api,actions,schemas}/categories.ts`, `lib/data/categories.ts`, `app/admin/products/**`, `features/admin/products/**`. Это категории ТОВАРОВ.
- **Грабли (LESSONS_LEARNED):**
  - Категория 1 (RHF + select): применить будет в следующей цепочке (UI), но в server actions сразу учесть
  - Категория 2 (BIGINT в server actions): `z.coerce.number()` для всех id
  - Категория 3 (Stub-fallback в админке): НЕ добавлять stub'ы в `listServiceCategories()` — только в публичном `getServiceCategoriesForCatalog()`-аналоге
  - Категория 5 (Свободный текст): НЕ оставлять text-input для категории, всё через таблицу + dropdown в UI (UI в следующей цепочке)
  - Категория 18 (Audit log не блокирует): `await audit(...)` — внутри `try/catch` уже обёрнут в `logAdminAction`
- **TypeScript strict, no `any` без причины.**
- **Не пушить.** Только локальные коммиты.
- **Перед коммитами:** `pnpm typecheck` обязательно.

## Что вернуть Orchestrator'у в финальном отчёте

1. Подэтап A: **корневая причина пустого портфолио в админке**, какой фикс применён, SHA коммита.
2. Подэтап B: какие файлы созданы, путь миграции, SHA коммита.
3. Что осталось для UI-цепочки (frontend-developer): чёткий список файлов, которые он должен создать/изменить.
4. Любые блокеры от пользователя (нужны ли SQL-команды на проде, сидинг production-данных, и т.п.) — в `USER-ACTIONS.md`.
