# Отчёт о передаче работ

**От агента:** `orchestrator`
**Кому:** `backend-developer`
**Дата:** 2026-04-16
**Этап проекта:** `08+09-admin-orders-content (объединённый)`

---

## 1. Что сделано

Orchestrator составил план, см. `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/CHAIN-PLAN.md`.

- Проанализирован CHAIN-INPUT.md — объединённый этап 08+09
- Декомпозирована задача на 29 подзадач в 6 блоках
- Определена цепочка: backend-developer → frontend-developer → tester → code-reviewer
- Учтены P1 fixes из code-reviewer'а этапа 06+07

## 2. Артефакты (созданные/изменённые файлы)

| Файл | Что в нём |
|------|-----------|
| `agents/handoffs/CHAIN-PLAN.md` | Полный план цепочки с декомпозицией |
| `agents/handoffs/chain-20260416-153000-order.txt` | Порядок агентов |
| `agents/handoffs/chain-20260416-153000-from-orchestrator.md` | Этот файл — handoff для backend-developer |

## 3. Ключевые решения

- **Решение:** P1 fixes из 06+07 делает backend-developer ПЕРВЫМ ДЕЛОМ, до новой функциональности.
  **Почему:** Это security-debt, который должен быть закрыт до расширения кодовой базы admin actions.

- **Решение:** CMS данные (баннеры, меню, промо-бар, настройки) хранятся в `cms_content` (key=string, value=JSONB) и `settings` (key, value, group) таблицах.
  **Почему:** Это спроектировано в database-architect этапе 02. Не создавать отдельные таблицы — использовать существующую CMS-модель.

- **Решение:** Customers — агрегация из orders, не отдельная таблица.
  **Почему:** В текущей схеме БД нет таблицы `customers`. Данные клиентов берутся из полей `customer_*` таблицы `orders`, группировка по `customer_phone`.

- **Решение:** Blog actions доступны для role='content', SEO и Settings — только owner/manager.
  **Почему:** Роль content (контент-менеджер) управляет блогом и CMS, но не SEO-настройками и системными settings.

## 4. Проблемы и риски

- **Пакеты:** Проверить, что @tanstack/react-table, @tiptap/*, @dnd-kit/*, react-dropzone установлены. Если нет (B-06-1 из USER-ACTIONS) — попытаться установить через `pnpm add`.
- **cms_content JSON typing:** Нужна аккуратная типизация для JSONB полей — определить TypeScript интерфейсы Banner, MenuItem, CmsPage и валидировать через Zod.
- **CSV injection:** При exportOrdersCSV экранировать значения начинающиеся с `=`, `+`, `-`, `@` — prefix с одинарной кавычкой или tab.
- **Workflow constraints:** updateOrderStatus ОБЯЗАН проверять VALID_TRANSITIONS перед сменой статуса. Невалидный переход → throw Error.

## 5. ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

Нет блокеров. Все данные доступны для реализации с моками.

## 6. Задачи для следующего агента

### ЧАСТЬ 0: Подготовка

0.1. Прочитай обязательные файлы:
   - `/c/Users/pup/Desktop/WORK/1clin/CLAUDE.md` — полный брифинг
   - `/c/Users/pup/Desktop/WORK/1clin/agents/tasks/CHAIN-INPUT.md` — **ГЛАВНАЯ СПЕЦИФИКАЦИЯ** (содержит детальные сигнатуры всех функций, типы, workflow map)
   - `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/CHAIN-PLAN.md` — план цепочки
   - `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/chain-20260416-135011-4-from-code-reviewer.md` — P1 issues из 06+07

0.2. Проверить установленные пакеты в `c:/Users/pup/Desktop/2x2/2x2-shop/package.json`. Если @tanstack/react-table, @tiptap/*, @dnd-kit/*, react-dropzone, recharts отсутствуют — установить через `pnpm add`.

0.3. Рабочая директория: `c:/Users/pup/Desktop/2x2/2x2-shop`

### ЧАСТЬ 1: P1 Security Fixes из 06+07 (ПЕРВЫМ ДЕЛОМ)

**P1-001 + P1-002: requireAdmin + Zod в существующих actions**

Файл `features/admin/actions/products.ts`:
- Каждый action: первая строка `await requireAdmin();`
- Перед вызовом API: `const validated = productSchema.parse(data);` (или соответствующая схема)
- Пример:
```typescript
export async function createProductAction(data: ProductFormData) {
  await requireAdmin();
  const validated = productSchema.parse(data);
  return createProduct(validated);
}
```
Применить аналогично к:
- `features/admin/actions/categories.ts`
- `features/admin/actions/product-form.ts`

**P1-004: Bucket whitelist в upload route**

Файл `app/api/upload/route.ts`:
```typescript
const ALLOWED_BUCKETS = new Set(["images", "blog"]);
const bucket = (formData.get("bucket") as string) || "images";
if (!ALLOWED_BUCKETS.has(bucket)) {
  return NextResponse.json({ error: "Недопустимый bucket" }, { status: 400 });
}
```

### ЧАСТЬ 2: Zod-схемы для новых сущностей

Создать файлы:

**`features/admin/schemas/order.ts`:**
- `statusUpdateSchema` — { status: OrderStatus, comment?: string }
- `assignSchema` — { profileId: string (uuid) }
- `commentSchema` — { comment: string (min 1, max 2000) }
- `orderFiltersSchema` — { status?, type?, date_from?, date_to?, search?, page?, perPage? }

**`features/admin/schemas/blog.ts`:**
- `blogPostSchema` — { title, slug, content, excerpt?, featured_image?, category_id?, status (PostStatus), published_at?, seo_title?, seo_description? }
- `blogCategorySchema` — { name, slug, sort_order? }

**`features/admin/schemas/cms.ts`:**
- `bannerSchema` — { title, subtitle?, image_desktop, image_mobile?, link?, button_text?, position ('hero'|'promo'), is_active, start_date?, end_date?, sort_order }
- `cmsPageSchema` — { title, slug, content, seo_title?, seo_description?, is_active }
- `menuItemSchema` — { name, url, is_active, sort_order }

**`features/admin/schemas/seo.ts`:**
- `redirectSchema` — { from_path (starts with '/'), to_path, type (301|302), is_active }
- `seoTemplateSchema` — { title_template, description_template }

**`features/admin/schemas/settings.ts`:**
- `generalSettingsSchema` — { store_name, store_description?, store_phone, store_email?, store_address? }
- `legalSettingsSchema` — { inn?, ogrn?, legal_name?, legal_address? }
- `brandingSettingsSchema` — { logo_url?, favicon_url?, vk_url?, telegram_url?, whatsapp_url? }
- `deliverySettingsSchema` — { cdek_from_city_code?, free_delivery_threshold? }
- `promoBarSettingsSchema` — { promo_bar_text?, promo_bar_link?, promo_bar_active? }

### ЧАСТЬ 3: Orders API

**`features/admin/api/orders.ts`** — все функции с `import "server-only"`:

1. `getAdminOrders(filters: AdminOrderFilters): Promise<{ data: OrderRow[]; total: number }>`
   - Фильтры: status, type, date_from, date_to, search (по номеру/имени/телефону), page, perPage=20
   - ORDER BY created_at DESC
   - SELECT с count для пагинации

2. `getOrderById(id: number): Promise<OrderFull>`
   - Order + order_items (JOIN products для name/image) + order_status_history + assigned profile
   - Единый запрос или несколько параллельных

3. `updateOrderStatus(orderId: number, status: OrderStatus, comment?: string): Promise<void>`
   - **ОБЯЗАТЕЛЬНО:** Проверить workflow через `VALID_TRANSITIONS` map:
   ```typescript
   const VALID_TRANSITIONS: Record<OrderStatus, OrderStatus[]> = {
     new: ["confirmed", "cancelled"],
     confirmed: ["assembling", "cancelled"],
     assembling: ["shipped", "cancelled"],
     shipped: ["delivered", "returned"],
     delivered: ["completed", "returned"],
     completed: [],
     cancelled: [],
     returned: [],
   };
   ```
   - Если переход невалиден → throw Error
   - UPDATE orders SET status
   - INSERT order_status_history (changed_by = current user id)
   - Если shipped && cdek_order_uuid отсутствует → вызвать createCdekShipment (if СДЭК configured)

4. `assignOrder(orderId: number, profileId: string): Promise<void>`
5. `addManagerComment(orderId: number, comment: string): Promise<void>`
6. `getNewOrdersCount(): Promise<number>` — COUNT(*) WHERE status='new'
7. `exportOrdersCSV(filters: AdminOrderFilters): Promise<string>`
   - CSV columns: номер, тип, клиент, телефон, email, статус, оплата, сумма, доставка, дата
   - **ОБЯЗАТЕЛЬНО:** Экранировать CSV injection — если ячейка начинается с `=`, `+`, `-`, `@` → prefix tab или одинарной кавычкой

### ЧАСТЬ 4: Customers API

**`features/admin/api/customers.ts`** — `import "server-only"`:

1. `getCustomers(filters: CustomerFilters): Promise<{ data: CustomerSummary[]; total: number }>`
   - Агрегация из orders: GROUP BY customer_phone
   - Поля: name (last seen), phone, email, orders_count, total_spent, last_order_date
   - Фильтр: search (имя/телефон/email), page, perPage

2. `getCustomerOrders(phone: string): Promise<OrderRow[]>`
   - Все заказы клиента по телефону

### ЧАСТЬ 5: Blog API

**`features/admin/api/blog.ts`** — `import "server-only"`:

1. `getBlogPosts(filters: BlogPostFilters): Promise<{ data: BlogPost[]; total: number }>`
2. `getBlogPostById(id: number): Promise<BlogPostFull>`
3. `createBlogPost(data: BlogPostFormData): Promise<{ id: number }>`
4. `updateBlogPost(id: number, data: BlogPostFormData): Promise<void>`
5. `deleteBlogPost(id: number): Promise<void>`
6. `getBlogCategories(): Promise<BlogCategory[]>`
7. `createBlogCategory(data: BlogCategoryFormData): Promise<{ id: number }>`
8. `updateBlogCategory(id: number, data: BlogCategoryFormData): Promise<void>`
9. `deleteBlogCategory(id: number): Promise<void>`

### ЧАСТЬ 6: CMS API

**`features/admin/api/cms.ts`** — `import "server-only"`:

Баннеры хранятся в `cms_content` с `key='banners'`, `value`=JSON array of Banner objects.

1. `getBanners(): Promise<Banner[]>`
2. `saveBanners(banners: Banner[]): Promise<void>` — UPSERT cms_content WHERE key='banners'

Статические страницы — `cms_content` с `key='page_<slug>'`:
3. `getCmsPages(): Promise<CmsPage[]>` — SELECT WHERE key LIKE 'page_%'
4. `getCmsPageBySlug(slug: string): Promise<CmsPage | null>`
5. `saveCmsPage(slug: string, data: CmsPageData): Promise<void>`

Меню — `cms_content` с `key='menu_header'` / `'menu_footer'`:
6. `getMenu(position: 'header' | 'footer'): Promise<MenuItem[]>`
7. `saveMenu(position: 'header' | 'footer', items: MenuItem[]): Promise<void>`

### ЧАСТЬ 7: SEO API

**`features/admin/api/seo.ts`** — `import "server-only"`:

1. `getSeoEntities(type: 'product' | 'category' | 'page' | 'post'): Promise<SeoEntity[]>`
   - Название + текущий seo_title/seo_description + заполнено ли
2. `getRedirects(): Promise<Redirect[]>`
3. `createRedirect(data: RedirectData): Promise<void>`
4. `updateRedirect(id: number, data: RedirectData): Promise<void>`
5. `deleteRedirect(id: number): Promise<void>`
6. `getSeoTemplates(): Promise<SeoTemplates>` — из settings key='seo_title_template', 'seo_description_template'
7. `saveSeoTemplates(templates: SeoTemplates): Promise<void>`

### ЧАСТЬ 8: Settings API

**`features/admin/api/settings.ts`** — `import "server-only"`:

1. `getSettings(): Promise<StoreSettings>` — все из settings table, merged в объект
2. `updateSettings(group: string, data: Record<string, unknown>): Promise<void>` — UPSERT settings by key

### ЧАСТЬ 9: Server Actions для новых сущностей

**ВСЕ actions ОБЯЗАНЫ:**
- `"use server"` директива
- `await requireAdmin()` первая строка (или `requireAuth()` для blog/cms если доступно content role)
- Zod-валидация входных данных перед вызовом API
- `revalidatePath` после мутаций

Создать файлы:
- **`features/admin/actions/orders.ts`:** updateOrderStatusAction, assignOrderAction, addCommentAction, exportOrdersAction
- **`features/admin/actions/blog.ts`:** createBlogPostAction, updateBlogPostAction, deleteBlogPostAction, createBlogCategoryAction, updateBlogCategoryAction, deleteBlogCategoryAction
- **`features/admin/actions/cms.ts`:** saveBannersAction, saveCmsPageAction, saveMenuAction
- **`features/admin/actions/seo.ts`:** createRedirectAction, updateRedirectAction, deleteRedirectAction, saveSeoTemplatesAction
- **`features/admin/actions/settings.ts`:** updateSettingsAction

### ЧАСТЬ 10: TypeScript типы

Добавить в `features/admin/types.ts` (или создать отдельные файлы) интерфейсы:
- AdminOrderFilters, OrderRow, OrderFull, OrderItemRow
- CustomerFilters, CustomerSummary
- BlogPostFilters, BlogPost, BlogPostFull, BlogPostFormData, BlogCategory, BlogCategoryFormData
- Banner, CmsPage, CmsPageData, MenuItem
- SeoEntity, Redirect, RedirectData, SeoTemplates
- StoreSettings, SettingsGroup

### Критерии приёмки для backend-developer

- [ ] P1-001: `requireAdmin()` в actions products.ts, categories.ts, product-form.ts
- [ ] P1-002: Zod `.parse()` в actions products.ts, categories.ts, product-form.ts
- [ ] P1-004: `ALLOWED_BUCKETS` whitelist в upload route
- [ ] 7 новых API файлов с `import "server-only"` (orders, customers, blog, cms, seo, settings + обновлённый upload)
- [ ] 5 новых server actions файлов (orders, blog, cms, seo, settings)
- [ ] 5 новых Zod schema файлов (order, blog, cms, seo, settings)
- [ ] VALID_TRANSITIONS map в orders API
- [ ] CSV export с anti-injection
- [ ] 0 `as any`, 0 `as never`, 0 `@ts-ignore`
- [ ] `pnpm typecheck` → 0 errors (после твоей работы)
- [ ] НЕ менять: store/cart.ts, middleware.ts, lib/supabase/middleware.ts, витринные API routes
- [ ] Handoff-отчёт для frontend-developer: `chain-20260416-153000-1-from-backend-developer.md`

## 7. Контекст для следующего агента

Обязательно прочитать перед стартом:

- `/c/Users/pup/Desktop/WORK/1clin/CLAUDE.md` — полный брифинг проекта
- `/c/Users/pup/Desktop/WORK/1clin/agents/tasks/CHAIN-INPUT.md` — **детальная спецификация** (сигнатуры функций, типы, workflow map, ограничения)
- `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/CHAIN-PLAN.md` — план цепочки
- `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/chain-20260416-135011-4-from-code-reviewer.md` — P1 issues из 06+07
- Этот файл (`agents/handoffs/chain-20260416-153000-from-orchestrator.md`)

Код проекта: `c:/Users/pup/Desktop/2x2/2x2-shop`

Существующие файлы для расширения:
- `features/auth/api.ts` — `requireAdmin`, `requireAuth`, `getSession`, `getProfile`
- `features/admin/api/products.ts`, `categories.ts`, `dashboard.ts` — существующие API
- `features/admin/actions/products.ts`, `categories.ts`, `product-form.ts` — для P1 fixes
- `features/admin/types.ts` — для добавления новых типов
- `app/api/upload/route.ts` — для P1-004 fix

## 8. Как продолжить (инструкция для пользователя)

> Открой новый диалог Claude Code и напиши:
> «Ты — субагент 'backend-developer'. Прочитай `/c/Users/pup/Desktop/WORK/1clin/agents/tasks/CHAIN-INPUT.md` и `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/chain-20260416-153000-from-orchestrator.md`, выполни задачи из handoff'а. Код в `c:/Users/pup/Desktop/2x2/2x2-shop`. В конце напиши handoff-отчёт `chain-20260416-153000-1-from-backend-developer.md` по шаблону `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/TEMPLATE.md`.»
