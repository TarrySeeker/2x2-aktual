# Отчёт о передаче работ

**От агента:** `orchestrator`
**Кому:** `backend-developer`
**Дата:** 2026-04-16
**Этап проекта:** `08+09-admin-orders-content (объединённый)`

---

## 1. Что сделано

Orchestrator составил план, см. `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/CHAIN-PLAN.md`.

- Проанализирована задача CHAIN-INPUT.md
- Верифицирована реальная БД-схема в `types/database.ts` — найдены расхождения с CHAIN-INPUT
- Определена цепочка: backend-developer → frontend-developer → tester → code-reviewer
- Подготовлен детальный handoff для backend-developer

## 2. Артефакты (созданные/изменённые файлы)

| Файл | Что в нём |
|------|-----------|
| `agents/handoffs/CHAIN-PLAN.md` | План цепочки с декомпозицией, рисками, корректировками |
| `agents/handoffs/chain-20260416-151753-order.txt` | Порядок агентов |
| Этот файл | Handoff backend-developer'у |

## 3. Ключевые решения

- **Решение:** Использовать реальные таблицы БД (`banners`, `pages`, `menu_items`, `seo_meta`, `redirects`, `settings`), а НЕ JSONB в `cms_content` как написано в CHAIN-INPUT.
  **Почему:** `types/database.ts` определяет эти таблицы с полной типизацией. Использование реальных таблиц даёт Supabase RLS, индексы, foreign keys.

- **Решение:** Использовать реальный OrderStatus enum (`in_production`, `ready`) вместо `assembling` из CHAIN-INPUT.
  **Почему:** Enum в `types/database.ts` строка 23-32: `new | confirmed | in_production | ready | shipped | delivered | completed | cancelled | returned`. Этот enum уже используется в `orders` table, `order_status_history`, и в API заказов витрины.

- **Решение:** Добавить `"blog"` в ALLOWED_BUCKETS (P1-004 fix).
  **Почему:** Этап 09 включает загрузку изображений для блога — нужен bucket `blog` в whitelist.

## 4. Проблемы и риски

- ⚠️ CHAIN-INPUT содержит несколько неточностей относительно реальной структуры БД — все скорректированы в этом handoff'е.
- ⚠️ P1-003 (неатомарная замена images/variants) — оставляем на будущий этап, слишком рискованно менять уже работающий updateProduct.

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

Нет блокеров. Все данные для разработки доступны.

## 6. Задачи для следующего агента

### ОБЯЗАТЕЛЬНО прочитать перед началом работы

1. `/c/Users/pup/Desktop/WORK/1clin/CLAUDE.md` — полный брифинг проекта
2. `/c/Users/pup/Desktop/WORK/1clin/agents/tasks/CHAIN-INPUT.md` — полное ТЗ этапа
3. `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/CHAIN-PLAN.md` — план + корректировки
4. `c:/Users/pup/Desktop/2x2/2x2-shop/types/database.ts` — РЕАЛЬНЫЕ типы БД (истина)
5. `c:/Users/pup/Desktop/2x2/2x2-shop/features/admin/actions/products.ts` — образец existing action (для P1 fix)
6. `c:/Users/pup/Desktop/2x2/2x2-shop/features/admin/api/products.ts` — образец existing API
7. `c:/Users/pup/Desktop/2x2/2x2-shop/features/admin/schemas/product.ts` — образец existing Zod schema
8. `c:/Users/pup/Desktop/2x2/2x2-shop/features/auth/api.ts` — `requireAdmin()` и `requireAuth()`
9. `c:/Users/pup/Desktop/2x2/2x2-shop/app/api/upload/route.ts` — для P1-004 fix

### КОРРЕКТИРОВКИ к CHAIN-INPUT (ПРИОРИТЕТ НАД CHAIN-INPUT!)

**1. OrderStatus enum — используй РЕАЛЬНЫЙ (из `types/database.ts:23-32`):**
```
new | confirmed | in_production | ready | shipped | delivered | completed | cancelled | returned
```
НЕ `assembling` как в CHAIN-INPUT!

**2. Workflow transitions — скорректированная карта:**
```typescript
const VALID_TRANSITIONS: Record<OrderStatus, OrderStatus[]> = {
  new: ["confirmed", "cancelled"],
  confirmed: ["in_production", "cancelled"],
  in_production: ["ready", "cancelled"],
  ready: ["shipped", "cancelled"],
  shipped: ["delivered", "returned"],
  delivered: ["completed", "returned"],
  completed: [],
  cancelled: [],
  returned: [],
};
```

**3. Таблицы — используй РЕАЛЬНЫЕ (из `types/database.ts`):**
- Баннеры → таблица `banners` (строка 751), НЕ `cms_content` с JSON
- Статические страницы → таблица `pages` (строка 778)
- Меню → таблица `menu_items` (строка 803)
- Настройки → таблица `settings` (строка 824, key/value)
- Редиректы → таблица `redirects` (строка 840)
- SEO мета → таблица `seo_meta` (строка 857)
- Блог посты → таблица `blog_posts` (строка 711)
- Блог категории → таблица `blog_categories` (строка 692)

**4. Путь к коду:**
- Папка с кодом: `c:/Users/pup/Desktop/2x2/2x2-shop`
- Admin features: `features/admin/` (в корне проекта, НЕ `src/features/admin/`)

### Задача 1: P1 fixes из 06+07 (ПЕРВЫМ ДЕЛОМ)

**P1-001 + P1-002: Добавить `requireAdmin()` + Zod-валидацию в existing actions.**

Файлы для правки:
- `features/admin/actions/products.ts`
- `features/admin/actions/categories.ts`
- `features/admin/actions/product-form.ts`

Паттерн (каждый action):
```typescript
"use server";
import { requireAdmin } from "@/features/auth/api";
import { productSchema } from "@/features/admin/schemas/product";

export async function createProductAction(data: ProductFormData) {
  await requireAdmin();
  const validated = productSchema.parse(data);
  return createProduct(validated);
}
```

Прочитай все три файла, пойми текущую структуру, и добавь `requireAdmin()` + `schema.parse()` в КАЖДЫЙ exported action.

**P1-004: Bucket whitelist в upload route.**

Файл: `app/api/upload/route.ts`

Добавить:
```typescript
const ALLOWED_BUCKETS = new Set(["images", "blog"]);

// В handler, после получения bucket из formData:
const bucket = (formData.get("bucket") as string) || "images";
if (!ALLOWED_BUCKETS.has(bucket)) {
  return NextResponse.json({ error: "Недопустимый bucket" }, { status: 400 });
}
```

### Задача 2: Orders API (`features/admin/api/orders.ts`)

Создать файл `features/admin/api/orders.ts` с `import "server-only"`:

```typescript
export async function getAdminOrders(filters: AdminOrderFilters): Promise<{ data: OrderRow[]; total: number }>
// Фильтры: status?, type?, date_from?, date_to?, search? (номер/имя/телефон), page (default 1), perPage (default 20)
// Supabase query: .from("orders").select("*", { count: "exact" })
// Поиск: .or(`order_number.ilike.%${search}%,customer_name.ilike.%${search}%,customer_phone.ilike.%${search}%`)
// ORDER BY created_at DESC
// Пагинация: .range((page-1)*perPage, page*perPage-1)

export async function getOrderById(id: number): Promise<OrderFull>
// 1. SELECT * FROM orders WHERE id = ?
// 2. SELECT * FROM order_items WHERE order_id = ? (JOIN products для name/image)
// 3. SELECT * FROM order_status_history WHERE order_id = ? ORDER BY created_at DESC
// 4. Если assigned_to → SELECT full_name FROM profiles WHERE id = ?
// Собрать в один объект OrderFull

export async function updateOrderStatus(orderId: number, newStatus: OrderStatus, comment?: string): Promise<void>
// 1. SELECT status FROM orders WHERE id = ?
// 2. Проверить VALID_TRANSITIONS[currentStatus].includes(newStatus) — если нет, throw
// 3. UPDATE orders SET status = newStatus, updated_at = now()
// 4. INSERT INTO order_status_history (order_id, status, comment, changed_by)
//    changed_by = (await requireAdmin()).id
// 5. Если newStatus === "shipped" и orders.cdek_order_uuid is null → можно вызвать createCdekShipment (опционально, лог предупреждение если не настроено)

export async function assignOrder(orderId: number, profileId: string): Promise<void>
// UPDATE orders SET assigned_to = profileId

export async function addManagerComment(orderId: number, comment: string): Promise<void>
// UPDATE orders SET manager_comment = comment

export async function getNewOrdersCount(): Promise<number>
// SELECT count(*) FROM orders WHERE status = 'new'
// Для badge в sidebar

export async function exportOrdersCSV(filters: AdminOrderFilters): Promise<string>
// Загрузить orders по фильтрам (без пагинации)
// CSV: номер, тип, клиент, телефон, email, статус, оплата, сумма, доставка, дата
// ВАЖНО: CSV injection protection — escape ячеек начинающихся с =, +, -, @, \t, \r
// Формат: добавлять ' перед опасными символами или оборачивать в ="value"
```

### Задача 3: Customers API (`features/admin/api/customers.ts`)

```typescript
import "server-only";

export async function getCustomers(filters: CustomerFilters): Promise<{ data: CustomerSummary[]; total: number }>
// Подход: SELECT customer_phone, customer_name, customer_email,
//   COUNT(*) as orders_count, SUM(total) as total_spent, MAX(created_at) as last_order_date
//   FROM orders GROUP BY customer_phone
// Поиск: по name, phone, email
// Сортировка: last_order_date DESC
// Пагинация

export async function getCustomerOrders(phone: string): Promise<OrderRow[]>
// SELECT * FROM orders WHERE customer_phone = ? ORDER BY created_at DESC
```

**Примечание:** Supabase JS client не поддерживает GROUP BY напрямую. Варианты:
- Использовать RPC (sql function) — предпочтительно
- Или загрузить orders и агрегировать в JS (для первой версии, если мало заказов)
- Оставь TODO-комментарий о переносе на RPC при росте данных

### Задача 4: Blog API (`features/admin/api/blog.ts`)

```typescript
import "server-only";

export async function getBlogPosts(filters: BlogPostFilters): Promise<{ data: BlogPost[]; total: number }>
// Фильтры: status?, category_id?, search?, page, perPage
export async function getBlogPostById(id: number): Promise<BlogPostFull>
export async function createBlogPost(data: BlogPostInput): Promise<{ id: number }>
export async function updateBlogPost(id: number, data: BlogPostInput): Promise<void>
export async function deleteBlogPost(id: number): Promise<void>

export async function getBlogCategories(): Promise<BlogCategory[]>
export async function createBlogCategory(data: BlogCategoryInput): Promise<{ id: number }>
export async function updateBlogCategory(id: number, data: BlogCategoryInput): Promise<void>
export async function deleteBlogCategory(id: number): Promise<void>
```

Типы берутся из `types/database.ts` → `blog_posts` Row/Insert, `blog_categories` Row/Insert.

### Задача 5: CMS APIs

**Banners** (`features/admin/api/banners.ts`):
```typescript
import "server-only";
export async function getBanners(): Promise<BannerRow[]>
// SELECT * FROM banners ORDER BY sort_order ASC
export async function createBanner(data: BannerInput): Promise<{ id: number }>
export async function updateBanner(id: number, data: BannerInput): Promise<void>
export async function deleteBanner(id: number): Promise<void>
export async function reorderBanners(ids: number[]): Promise<void>
// UPDATE sort_order для каждого id
```

**Pages** (`features/admin/api/pages.ts`):
```typescript
import "server-only";
export async function getPages(): Promise<PageRow[]>
export async function getPageById(id: number): Promise<PageRow>
export async function createPage(data: PageInput): Promise<{ id: number }>
export async function updatePage(id: number, data: PageInput): Promise<void>
export async function deletePage(id: number): Promise<void>
```

**Menu** (`features/admin/api/menu.ts`):
```typescript
import "server-only";
export async function getMenuItems(position: "header" | "footer"): Promise<MenuItemRow[]>
export async function createMenuItem(data: MenuItemInput): Promise<{ id: number }>
export async function updateMenuItem(id: number, data: MenuItemInput): Promise<void>
export async function deleteMenuItem(id: number): Promise<void>
export async function reorderMenuItems(position: string, ids: number[]): Promise<void>
```

### Задача 6: SEO API (`features/admin/api/seo.ts`)

```typescript
import "server-only";

export async function getSeoEntities(type: "product" | "category" | "page" | "post"): Promise<SeoEntity[]>
// Для product: SELECT id, name, slug, seo_title, seo_description FROM products WHERE deleted_at IS NULL
// Для category: SELECT ... FROM categories
// Для page: SELECT ... FROM pages
// Для post: SELECT ... FROM blog_posts
// Return: {id, name, slug, seo_title, seo_description, filled: boolean}

export async function getRedirects(): Promise<RedirectRow[]>
export async function createRedirect(data: RedirectInput): Promise<{ id: number }>
export async function updateRedirect(id: number, data: RedirectInput): Promise<void>
export async function deleteRedirect(id: number): Promise<void>

export async function getSeoTemplates(): Promise<SeoTemplates>
// SELECT * FROM settings WHERE key LIKE 'seo_%'
export async function saveSeoTemplates(templates: SeoTemplates): Promise<void>
// UPSERT settings: seo_title_template, seo_description_template
```

### Задача 7: Settings API (`features/admin/api/settings.ts`)

```typescript
import "server-only";

export async function getSettings(): Promise<Record<string, unknown>>
// SELECT * FROM settings → merge into object {key: value}

export async function updateSettings(updates: { key: string; value: Json }[]): Promise<void>
// Для каждого: UPSERT INTO settings (key, value, updated_at) VALUES (...)
// Используй .upsert() с onConflict: "key"
```

### Задача 8: Server Actions

Создать файлы:
- `features/admin/actions/orders.ts` — updateOrderStatusAction, assignOrderAction, addCommentAction, exportOrdersAction
- `features/admin/actions/blog.ts` — create/update/delete post & category
- `features/admin/actions/banners.ts` — create/update/delete/reorder banners
- `features/admin/actions/pages.ts` — create/update/delete pages
- `features/admin/actions/menu.ts` — create/update/delete/reorder menu items
- `features/admin/actions/seo.ts` — redirects CRUD, templates save
- `features/admin/actions/settings.ts` — updateSettingsAction

**КАЖДЫЙ action ОБЯЗАН:**
1. `"use server"` директива (первая строка файла)
2. `await requireAdmin()` (первая строка каждой функции)
   - Исключение: blog/content actions могут использовать `await requireAuth()` с проверкой role in ["owner","manager","content"]
3. Zod-валидация: `schema.parse(data)` перед вызовом API
4. `revalidatePath("/admin/...")` после мутации

### Задача 9: Zod-схемы

Создать файлы в `features/admin/schemas/`:
- `order.ts` — statusUpdateSchema (`{status: z.enum([...OrderStatus]), comment: z.string().optional()}`), commentSchema
- `blog.ts` — blogPostSchema, blogCategorySchema
- `banner.ts` — bannerSchema
- `page.ts` — pageSchema (cmsPage)
- `menu.ts` — menuItemSchema
- `seo.ts` — redirectSchema, seoTemplateSchema
- `settings.ts` — settingsSchema

### Задача 10: Типы

Добавить в `features/admin/types.ts` (или создать отдельные):
- `AdminOrderFilters`, `OrderRow`, `OrderFull`, `CustomerFilters`, `CustomerSummary`
- `BlogPostFilters`, `BlogPostFull`, `BlogPostInput`, `BlogCategoryInput`
- `BannerInput`, `PageInput`, `MenuItemInput`
- `RedirectInput`, `SeoTemplates`, `SeoEntity`

Используй типы из `types/database.ts` через `Row<"table">`, `InsertRow<"table">` из `lib/supabase/table-types.ts`.

### Ограничения

- `import "server-only"` на КАЖДОМ файле в `features/admin/api/`
- `createAdminClient()` для admin operations (из `lib/supabase/admin.ts`)
- 0 `as any`, 0 `as never`, 0 `@ts-ignore`
- НЕ менять `store/cart.ts`, `lib/supabase/middleware.ts`, `middleware.ts`
- НЕ менять существующие витринные API routes (`app/api/orders/route.ts`, `app/api/cdek/*`, `app/api/payment/*`)
- НЕ менять `features/admin/api/products.ts`, `categories.ts`, `dashboard.ts` (кроме P1 fixes в actions)
- Workflow transitions — жёсткая карта, НЕ произвольная смена статуса

### Критерии приёмки

- [ ] P1-001 закрыт: `requireAdmin()` в `features/admin/actions/{products,categories,product-form}.ts`
- [ ] P1-002 закрыт: Zod `.parse()` в create/update actions из 06+07
- [ ] P1-004 закрыт: `ALLOWED_BUCKETS` whitelist в `app/api/upload/route.ts` (включая `"blog"`)
- [ ] `features/admin/api/orders.ts` — 7 экспортированных функций
- [ ] `features/admin/api/customers.ts` — 2 функции
- [ ] `features/admin/api/blog.ts` — 9 функций (posts + categories)
- [ ] `features/admin/api/banners.ts` — 5 функций
- [ ] `features/admin/api/pages.ts` — 5 функций
- [ ] `features/admin/api/menu.ts` — 5 функций
- [ ] `features/admin/api/seo.ts` — 6 функций
- [ ] `features/admin/api/settings.ts` — 2 функции
- [ ] 7 файлов server actions (orders, blog, banners, pages, menu, seo, settings)
- [ ] Все actions: `"use server"` + `requireAdmin()` + Zod
- [ ] 7 файлов Zod-схем
- [ ] Workflow transitions через жёсткую карту VALID_TRANSITIONS
- [ ] CSV export с защитой от injection
- [ ] `import "server-only"` на всех API-файлах
- [ ] 0 `as any` / `as never` / `@ts-ignore`
- [ ] `pnpm typecheck` → 0 errors (запустить в конце)

### По завершении

Написать handoff-отчёт в `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/chain-20260416-151753-1-from-backend-developer.md` по шаблону TEMPLATE.md. Указать:
- Все созданные/изменённые файлы
- Все решения
- Все расхождения с CHAIN-INPUT
- Задачи для frontend-developer (какие функции вызывать, какие типы импортировать)

## 7. Контекст для следующего агента

Что обязательно прочитать перед стартом:

- `/c/Users/pup/Desktop/WORK/1clin/CLAUDE.md` — общий брифинг
- `/c/Users/pup/Desktop/WORK/1clin/agents/tasks/CHAIN-INPUT.md` — полное ТЗ
- `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/CHAIN-PLAN.md` — план + корректировки
- Этот файл (`chain-20260416-151753-from-orchestrator.md`)
- `c:/Users/pup/Desktop/2x2/2x2-shop/types/database.ts` — реальные типы БД
- `c:/Users/pup/Desktop/2x2/2x2-shop/features/admin/api/products.ts` — образец API
- `c:/Users/pup/Desktop/2x2/2x2-shop/features/admin/actions/products.ts` — образец actions
- `c:/Users/pup/Desktop/2x2/2x2-shop/features/admin/schemas/product.ts` — образец Zod
- `c:/Users/pup/Desktop/2x2/2x2-shop/features/auth/api.ts` — requireAdmin/requireAuth
- `c:/Users/pup/Desktop/2x2/2x2-shop/app/api/upload/route.ts` — для P1-004

## 8. Как продолжить (инструкция для пользователя)

> Открой новый диалог Claude Code и напиши:
> «Ты — субагент `backend-developer` проекта «2х2». Прочитай `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/chain-20260416-151753-from-orchestrator.md` и выполни все задачи из раздела 6. Код: `c:/Users/pup/Desktop/2x2/2x2-shop`. По завершении напиши handoff в `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/chain-20260416-151753-1-from-backend-developer.md`.»
