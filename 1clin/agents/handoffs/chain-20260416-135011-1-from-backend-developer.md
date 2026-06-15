# Отчёт о передаче работ

**От агента:** `backend-developer`
**Кому:** `frontend-developer`
**Дата:** 2026-04-16
**Этап проекта:** `06+07-admin-core-products (объединённый)`

---

## 1. Что сделано

- Создан полный набор серверной логики для админ-панели: auth helpers, dashboard API, products CRUD API, categories CRUD API
- Создан API route для загрузки изображений (`/api/upload`) с валидацией типа, размера, auth и rate-limit
- Создана утилита транслитерации кириллицы для auto-slug
- Определены все TypeScript типы и Zod-схемы для admin-модуля
- Закрыт P2-003: удалён `promoDiscount` из `_baseSchema` в order-schema.ts и из `defaultValues` в CheckoutPageClient.tsx
- Закрыт P2-005: удалён `returnUrl` из `paymentCreateSchema` в payment/create/route.ts
- `pnpm typecheck` → **0 errors** (exit code 0)
- 0 `as any`, 0 `as never`, 0 `@ts-ignore` во всех новых файлах
- `import "server-only"` на первой строке всех server-файлов
- `middleware.ts` и `store/cart.ts` НЕ изменены
- Пакеты НЕ установлены (sandbox заблокировал `cd` + `pnpm add`) — команда для установки ниже

## 2. Артефакты (созданные/изменённые файлы)

| Файл | Что в нём |
|------|-----------|
| `lib/transliterate.ts` | **НОВЫЙ.** Кириллица → латиница slug. "Световые буквы" → "svetovye-bukvy" |
| `features/admin/types.ts` | **НОВЫЙ.** DashboardStats, ChartDataPoint, TopProduct, AdminProductFilters, ProductWithImage, ProductFull, CategoryTreeNode + re-export FormData |
| `features/admin/schemas/product.ts` | **НОВЫЙ.** Zod-схема productSchema (name, slug, price, images[], variants[], SEO, attributes как flat key-value). Экспорт ProductFormData |
| `features/admin/schemas/category.ts` | **НОВЫЙ.** Zod-схема categorySchema (name, slug, parent_id, SEO). Экспорт CategoryFormData |
| `features/auth/api.ts` | **НОВЫЙ.** `import "server-only"`. signIn, signOut, getSession, getProfile, requireAuth, requireAdmin |
| `features/admin/api/dashboard.ts` | **НОВЫЙ.** `import "server-only"`. getDashboardStats, getRevenueChart(7\|30), getLatestOrders, getTopProducts, getLowStockProducts, getPendingReviews |
| `features/admin/api/products.ts` | **НОВЫЙ.** `import "server-only"`. getAdminProducts(filters), getProductById, createProduct, updateProduct, deleteProduct (soft), duplicateProduct, bulkUpdateStatus, bulkDelete |
| `features/admin/api/categories.ts` | **НОВЫЙ.** `import "server-only"`. getCategoriesTree, getCategoriesFlat, createCategory, updateCategory, deleteCategory (с проверкой товаров и подкатегорий), reorderCategories |
| `app/api/upload/route.ts` | **НОВЫЙ.** `import "server-only"`. POST: FormData с file + bucket + path. Валидация: JPG/PNG/WebP/SVG, max 5MB. Auth check. Rate limit 20/60s. Upload в Supabase Storage. Return `{ url }` |
| `lib/checkout/order-schema.ts` | **ИЗМЕНЁН.** P2-003: удалён `promoDiscount: z.number().min(0).default(0)` из `_baseSchema` |
| `app/api/payment/create/route.ts` | **ИЗМЕНЁН.** P2-005: удалён `returnUrl: z.string().url().optional()` из `paymentCreateSchema` |
| `components/shop/checkout/CheckoutPageClient.tsx` | **ИЗМЕНЁН.** P2-003: удалён `promoDiscount: promoDiscount` из `defaultValues` (store-переменная для OrderSummary сохранена) |

## 3. Ключевые решения

- **Решение:** `min_quantity` НЕ записывается в БД (отсутствует в `types/database.ts`), но поле присутствует в Zod-схеме для будущей миграции.
  **Почему:** CLAUDE.md упоминает `min_quantity` для products, но фактическая схема БД (`types/database.ts`) его не содержит. Типобезопасность важнее — данные просто не записываются, пока столбец не добавлен.

- **Решение:** FK-джойны заменены на отдельные параллельные запросы (getAdminProducts: products + images + categories в 3 запроса).
  **Почему:** `Database.Tables.products.Relationships: []` — типы не описывают FK, и Supabase typed client не может вывести тип join-результата. Отдельные запросы через `Promise.all` дают полную типобезопасность без `as any`.

- **Решение:** `attributes` в Zod-схеме определены как `z.record(z.string(), z.union([z.string(), z.number(), z.boolean(), z.null()]))` — flat key-value.
  **Почему:** `Record<string, string | number | boolean | null>` структурно совместим с `Json` из database.ts, что позволяет прямое присвоение в InsertRow/UpdateRow без cast'ов. Для вложенных объектов потребуется расширение.

- **Решение:** `deleteProduct` делает soft-delete (`deleted_at = now()`), `deleteCategory` — hard delete.
  **Почему:** Товары могут быть в заказах (ссылочная целостность), категории — нет (проверяем наличие товаров и подкатегорий перед удалением).

- **Решение:** P2-003 потребовал минимальное изменение `components/shop/checkout/CheckoutPageClient.tsx` вопреки общему правилу "НЕ менять components/shop/".
  **Почему:** Удаление `promoDiscount` из Zod-схемы делает его недоступным в `CheckoutFormValues` (через `z.input<typeof orderSchema>`). Оставить `promoDiscount: promoDiscount` в `defaultValues` вызвало бы type error. Изменение минимально — удалена 1 строка.

- **Решение:** Dashboard API (`getDashboardStats`) выполняет 3 параллельных запроса через `Promise.all` (today orders, yesterday orders, new orders count).
  **Почему:** Supabase JS client не поддерживает aggregate queries (SUM, AVG, GROUP BY) напрямую. Агрегация выполняется в JS на массиве результатов.

## 4. Проблемы и риски

- **КРИТИЧНО: пакеты не установлены.** Sandbox заблокировал `pnpm add`. Пользователь должен выполнить:
  ```bash
  cd c:/Users/pup/Desktop/2x2/2x2-shop
  pnpm add @tanstack/react-table recharts @tiptap/react @tiptap/starter-kit @tiptap/extension-link @tiptap/extension-image @tiptap/extension-text-align @tiptap/extension-underline @tiptap/pm @dnd-kit/core @dnd-kit/sortable @dnd-kit/utilities react-dropzone
  ```
  **Без этого frontend-developer не сможет импортировать эти пакеты.**

- ⚠️ `getTopProducts` агрегирует в JS (fetch 500 order_items) — при большом количестве заказов нужна RPC-функция в БД.
- ⚠️ `reorderCategories` обновляет каждую категорию отдельным запросом (N queries). При больших деревьях нужен batch update через RPC.
- ⚠️ `getRevenueChart` загружает все оплаченные заказы за период — при масштабировании нужна GROUP BY в RPC.
- ⚠️ Upload route не проверяет magic bytes файла — только MIME type из Content-Type. Для production нужна проверка file signature.

## 5. ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

- [ ] **Установить пакеты** (sandbox заблокировал, см. команду выше)
- [ ] Убедиться, что в Supabase Storage создан bucket `images` (для upload route)

## 6. Задачи для следующего агента

### frontend-developer — полный список задач

Следующий агент: **frontend-developer**. Рабочая папка: `c:/Users/pup/Desktop/2x2/2x2-shop`.

#### Обязательное чтение:
1. `/c/Users/pup/Desktop/WORK/1clin/CLAUDE.md`
2. `/c/Users/pup/Desktop/WORK/1clin/agents/tasks/CHAIN-INPUT.md` — секция "frontend-developer"
3. `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/CHAIN-PLAN.md`
4. Этот файл

#### Задача 1: Login Page (`app/admin/login/page.tsx`)
- Отдельный layout без Header/Footer магазина
- GlassCard по центру (`bg-black/20 backdrop-blur-xl border border-white/10`)
- React Hook Form + Zod: email + password
- Submit → вызвать `signIn()` из `features/auth/api.ts` (через server action)
- При успехе → redirect `/admin/dashboard`
- Toast ошибки через Sonner
- Framer Motion scaleIn анимация
- **Критерий:** форма рендерится, валидация работает, при неправильном пароле показывается toast

#### Задача 2: Admin Layout (`app/admin/layout.tsx`)
- `'use client'` обёртка для sidebar state
- Sidebar 280px с навигацией (Lucide иконки: LayoutDashboard, ShoppingCart, Package, FolderTree, Users, MessageSquare, Ticket, FileText, Paintbrush, Search, Settings)
- Активный пункт: Framer Motion `layoutId` пружинная анимация
- Фильтрация по ролям: `content` видит только Blog + Content
- Профиль + роль внизу + "Выйти" кнопка (вызывает `signOut()`)
- ThemeToggle (next-themes)
- Mobile: Sheet (burger) + top bar
- Glassmorphism стиль
- **API:** `getProfile()` из `features/auth/api.ts` — для определения роли и имени
- **Критерий:** sidebar рендерится, пункты подсвечиваются, Sheet на мобильном, content-роль видит только Blog/Content

#### Задача 3: Dashboard Page (`app/admin/dashboard/page.tsx`)
- Server component
- Данные из `features/admin/api/dashboard.ts`: getDashboardStats, getRevenueChart(7), getLatestOrders(5), getTopProducts(5), getLowStockProducts(), getPendingReviews(5)
- Bento Grid layout:
  - Ряд 1: 4 × StatCard (glassmorphism, иконка, значение, ↑/↓ сравнение с вчера)
  - Ряд 2: RevenueChart (Recharts LineChart, 7д/30д toggle) + LatestOrdersTable
  - Ряд 3: TopProductsList + LowStockList
  - Ряд 4: PendingReviewsList
- Responsive: 1 col mobile → 2 tablet → 4 desktop
- **Критерий:** страница рендерится без ошибок, данные показываются (или пустые состояния)

#### Задача 4: Products Page (`app/admin/products/page.tsx`)
- AdminPageHeader: "Товары" + кнопка "Добавить товар"
- AdminSearch (debounced) + фильтры (status Select, category Select)
- AdminTable обёртка TanStack Table: checkbox, thumbnail, name, SKU, category, price/old_price, stock (красный если <5), status (StatusBadge), actions dropdown
- Пагинация 20/page
- Bulk actions при выделении: изменить статус, удалить
- ConfirmDialog на удаление
- **API:** `getAdminProducts(filters)`, `bulkUpdateStatus`, `bulkDelete` из `features/admin/api/products.ts`
- **Критерий:** таблица рендерится, фильтры/поиск/пагинация работают, массовые действия

#### Задача 5: Product Dialog (`features/admin/components/ProductDialog.tsx`)
- Sheet или Dialog fullscreen
- React Hook Form + Zod (`productSchema` из `features/admin/schemas/product.ts`)
- 6 табов (shadcn/ui Tabs):
  - **Основное:** name (required), slug (auto via `transliterate()` из `lib/transliterate.ts` + editable), category (Select), status, short_description, description (RichTextEditor/TipTap)
  - **Цены/склад:** price (required), old_price, cost_price, sku, barcode, stock, weight, dimensions
  - **Изображения:** react-dropzone зона, превью, dnd-kit сортировка, "Главное фото" toggle, удаление, upload через `POST /api/upload`
  - **Варианты:** динамический список (name, sku, price, stock, attributes, image, active)
  - **Характеристики:** key-value pairs для attributes
  - **SEO:** seo_title (max 60 char counter), seo_description (max 160 char counter), seo_keywords, SERP preview
- Sticky footer: Save, Save & Close, Cancel, Delete (red, edit only)
- **API:** `createProduct`, `updateProduct`, `deleteProduct`, `getProductById` из `features/admin/api/products.ts`
- **Критерий:** форма открывается, все табы рабочие, auto-slug генерируется, save вызывает API

#### Задача 6: Categories Page (`app/admin/categories/page.tsx`)
- Древовидный список (рекурсивный рендер, indent по уровню)
- Для каждой: название, slug, is_active badge
- dnd-kit sortable для reorder
- Кнопки: edit, add subcategory, delete (ConfirmDialog)
- CategoryDialog: name, slug (auto), parent (Select с деревом), description, image upload, is_active, seo_title, seo_description
- **API:** `getCategoriesTree`, `createCategory`, `updateCategory`, `deleteCategory`, `reorderCategories` из `features/admin/api/categories.ts`
- **Критерий:** дерево рендерится, drag-and-drop работает, CRUD

#### Задача 7: Shared Admin Components (`features/admin/components/`)
- `StatCard.tsx` — glassmorphism, иконка + число + ↑↓ сравнение
- `StatusBadge.tsx` — цветные badge по статусу
- `AdminTable.tsx` — обёртка @tanstack/react-table
- `AdminSearch.tsx` — debounced input
- `ConfirmDialog.tsx` — Modal confirm/cancel
- `AdminPageHeader.tsx` — title + action buttons
- `AdminBreadcrumbs.tsx` — хлебные крошки из pathname
- `RevenueChart.tsx` — `'use client'`, Recharts LineChart, 7д/30д toggle
- `LatestOrdersTable.tsx` — мини-таблица заказов
- `TopProductsList.tsx` — фото + название + продано + выручка
- `LowStockList.tsx` — фото + название + остаток
- `PendingReviewsList.tsx` — имя + rating + текст + approve/reject
- `RichTextEditor.tsx` — TipTap обёртка (lazy load via `next/dynamic` с `ssr: false`)
- `ImageUploader.tsx` — react-dropzone + превью + dnd-kit sort
- `SerpPreview.tsx` — Google SERP preview mock

#### Ограничения для frontend-developer
- **НЕ** менять `store/cart.ts`, `lib/supabase/middleware.ts`, `components/shop/`
- **НЕ** импортировать `lib/supabase/admin.ts` в компоненты — вызывать серверные функции из `features/admin/api/` только в server components или server actions
- Glassmorphism: `bg-black/20 backdrop-blur-xl border border-white/10` (dark), `bg-white/80 backdrop-blur-xl border border-black/5` (light)
- `'use client'` только где нужен интерактив (chart, form, dnd)
- Sonner для toast
- 0 `as any`, 0 `as never`

## 7. Контекст для следующего агента

- Все серверные функции в `features/admin/api/` и `features/auth/api.ts` — это **server-only** модули. Их нельзя импортировать в `'use client'` компоненты напрямую. Вызывайте в server components (`page.tsx` без `'use client'`) или через server actions.
- `transliterate()` из `lib/transliterate.ts` — чистая функция, можно использовать и на клиенте, и на сервере.
- Zod-схемы (`features/admin/schemas/`) — чистые модули, можно импортировать везде.
- Типы (`features/admin/types.ts`) — чистые, импортируйте где нужно.
- Upload route: `POST /api/upload` принимает `FormData` с полями `file` (File), `bucket` (string, default "images"), `path` (string, default "uploads"). Возвращает `{ url: string }`.
- Dashboard API gracefully возвращает пустые данные если Supabase не сконфигурирован (`isSupabaseConfigured()` → false).
- Products API использует soft-delete (`deleted_at`). Все списки фильтруют `.is("deleted_at", null)`.
- Categories `deleteCategory` выбрасывает ошибку если есть товары или подкатегории — показывайте через toast.

## 8. Как продолжить (инструкция для пользователя)

> **ПЕРЕД запуском frontend-developer:**
> ```bash
> cd c:/Users/pup/Desktop/2x2/2x2-shop
> pnpm add @tanstack/react-table recharts @tiptap/react @tiptap/starter-kit @tiptap/extension-link @tiptap/extension-image @tiptap/extension-text-align @tiptap/extension-underline @tiptap/pm @dnd-kit/core @dnd-kit/sortable @dnd-kit/utilities react-dropzone
> ```
>
> Затем запустите frontend-developer со ссылкой на этот handoff.
