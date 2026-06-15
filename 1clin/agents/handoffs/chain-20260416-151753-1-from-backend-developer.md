# Отчёт о передаче работ

**От агента:** `backend-developer`
**Кому:** `frontend-developer`
**Дата:** 2026-04-16
**Этап проекта:** `08+09-admin-orders-content (объединённый)`

---

## 1. Что сделано

- **P1-001 закрыт:** Добавил `requireAdmin()` во все server actions из этапа 06+07 (`products.ts`, `categories.ts`, `product-form.ts`) — каждая exported функция теперь начинается с `await requireAdmin()`
- **P1-002 закрыт:** Добавил Zod-валидацию `.parse(data)` во все create/update actions из 06+07 — входные данные проходят через соответствующие Zod-схемы
- **P1-004 закрыт:** Добавил `ALLOWED_BUCKETS = new Set(["images", "blog"])` в `app/api/upload/route.ts` с проверкой перед загрузкой
- **Orders API:** 7 экспортированных функций — список с фильтрами/пагинацией, детализация заказа (items + status history + assigned profile), смена статуса с workflow-ограничениями, назначение менеджера, комментарий, счётчик новых, экспорт CSV с защитой от injection
- **Customers API:** 2 функции — агрегация клиентов по phone с историей, получение заказов клиента
- **Blog API:** 9 функций — CRUD постов (с category/author enrichment), CRUD категорий блога (с unlinking постов при удалении)
- **Banners API:** 5 функций — CRUD, reorder с автоматическим sort_order
- **Pages API:** 5 функций — полный CRUD статических страниц
- **Menu API:** 5 функций — CRUD пунктов меню, reorder по позиции
- **SEO API:** 6 функций — мета-теги 4 типов сущностей, CRUD редиректов, шаблоны SEO через settings
- **Settings API:** 2 функции — чтение всех настроек, upsert по ключу
- **Server Actions:** 7 файлов — все с `"use server"`, `requireAdmin()`/`requireAuth()`, Zod-валидацией, `revalidatePath()`
- **Zod-схемы:** 7 файлов — order, blog, banner, page, menu, seo, settings
- **Типы:** Расширил `features/admin/types.ts` — 15+ новых интерфейсов
- **`pnpm typecheck` → 0 errors** ✅

## 2. Артефакты (созданные/изменённые файлы)

### Изменённые файлы (P1 fixes)

| Файл | Что изменено |
|------|-------------|
| `features/admin/actions/products.ts` | Добавлен `requireAdmin()` + Zod в каждый action |
| `features/admin/actions/categories.ts` | Добавлен `requireAdmin()` + Zod (`categorySchema.parse`) |
| `features/admin/actions/product-form.ts` | Добавлен `requireAdmin()` + Zod (`productSchema.parse`) |
| `app/api/upload/route.ts` | Добавлен `ALLOWED_BUCKETS` whitelist с проверкой |
| `features/admin/types.ts` | Добавлены 15+ интерфейсов для заказов, клиентов, блога, CMS, SEO, настроек |

### Новые API-файлы (`features/admin/api/`)

| Файл | Кол-во функций | Описание |
|------|---------------|----------|
| `features/admin/api/orders.ts` | 7 + VALID_TRANSITIONS | Управление заказами, workflow, CSV |
| `features/admin/api/customers.ts` | 2 | Агрегация клиентов из orders |
| `features/admin/api/blog.ts` | 9 | CRUD постов + категорий блога |
| `features/admin/api/banners.ts` | 5 | CRUD + reorder баннеров |
| `features/admin/api/pages.ts` | 5 | CRUD статических страниц |
| `features/admin/api/menu.ts` | 5 | CRUD + reorder пунктов меню |
| `features/admin/api/seo.ts` | 6 | SEO мета-теги, редиректы, шаблоны |
| `features/admin/api/settings.ts` | 2 | Чтение/обновление настроек |

### Новые Server Actions (`features/admin/actions/`)

| Файл | Описание |
|------|----------|
| `features/admin/actions/orders.ts` | updateOrderStatusAction, assignOrderAction, addCommentAction, exportOrdersAction |
| `features/admin/actions/blog.ts` | 6 actions (posts + categories), requireContentAccess для role=content |
| `features/admin/actions/banners.ts` | create/update/delete/reorder, requireAdmin |
| `features/admin/actions/pages.ts` | create/update/delete, requireContentAccess |
| `features/admin/actions/menu.ts` | create/update/delete/reorder, requireAdmin |
| `features/admin/actions/seo.ts` | redirects CRUD + templates save, requireAdmin |
| `features/admin/actions/settings.ts` | updateSettingsAction, requireAdmin |

### Новые Zod-схемы (`features/admin/schemas/`)

| Файл | Описание |
|------|----------|
| `features/admin/schemas/order.ts` | statusUpdateSchema, assignOrderSchema, managerCommentSchema |
| `features/admin/schemas/blog.ts` | blogPostSchema, blogCategorySchema |
| `features/admin/schemas/banner.ts` | bannerSchema |
| `features/admin/schemas/page.ts` | pageSchema |
| `features/admin/schemas/menu.ts` | menuItemSchema |
| `features/admin/schemas/seo.ts` | redirectSchema, seoTemplateSchema |
| `features/admin/schemas/settings.ts` | generalSettingsSchema, legalSettingsSchema, brandingSettingsSchema, deliverySettingsSchema, promoBarSettingsSchema, settingsUpdateSchema |

## 3. Ключевые решения

- **Решение:** Использую реальный OrderStatus enum: `new | confirmed | in_production | ready | shipped | delivered | completed | cancelled | returned` вместо `assembling` из CHAIN-INPUT.
  **Почему:** Это enum из `types/database.ts` строки 23-32, который используется в таблице `orders` и `order_status_history`. Должен быть единый источник правды.

- **Решение:** Workflow transitions через жёсткую карту `VALID_TRANSITIONS` (экспортирована из `features/admin/api/orders.ts`).
  **Почему:** Произвольная смена статуса — уязвимость. Карта = единственный способ менять статус, который проверяется на сервере.

- **Решение:** Используем реальные таблицы `banners`, `pages`, `menu_items`, `settings`, `redirects` вместо JSONB в `cms_content`.
  **Почему:** `types/database.ts` определяет эти таблицы. Реальные таблицы = RLS, индексы, foreign keys.

- **Решение:** Customers агрегация в JS (не RPC) с TODO для будущего переноса.
  **Почему:** Supabase JS client не поддерживает GROUP BY. Для малого объёма данных агрегация в JS приемлема, но при росте нужен SQL RPC.

- **Решение:** Blog и Pages actions доступны для role=`content` через `requireContentAccess()` (проверяет `["owner","manager","content"]`).
  **Почему:** CHAIN-PLAN указывает, что content-менеджер должен иметь доступ к блогу и CMS-контенту. Banners, Menu, SEO, Settings, Orders — только owner/manager через `requireAdmin()`.

- **Решение:** Zod-схемы используют `.nullable().default(null)` вместо `.optional().nullable()`.
  **Почему:** Избегаем `undefined` в выходных типах. API-функции ожидают `string | null`, не `string | null | undefined`.

- **Решение:** CSV export экранирует ячейки начинающиеся с `=`, `+`, `-`, `@`, `\t`, `\r` (CSV injection protection).
  **Почему:** Требование из CHAIN-PLAN + OWASP рекомендация.

## 4. Проблемы и риски

- ⚠️ **Customers агрегация в JS:** При большом количестве заказов (тысячи) загрузка всех orders для агрегации будет медленной. Нужен RPC-функция в PostgreSQL. Оставлен TODO.
- ⚠️ **Blog categories deletion:** Перед удалением категории все посты этой категории получают `category_id = null`. Если нужно другое поведение (запрет удаления при наличии постов) — нужно менять.
- ⚠️ **Reorder functions:** Обновляют sort_order по одному. При 100+ элементах будет N запросов. Оптимизация — batch SQL через RPC.

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

Нет блокеров. Все данные для разработки доступны.

## 6. Задачи для следующего агента

### Следующий агент: `frontend-developer`

#### Обязательно прочитать перед началом

1. `/c/Users/pup/Desktop/WORK/1clin/CLAUDE.md` — общий брифинг
2. `/c/Users/pup/Desktop/WORK/1clin/agents/tasks/CHAIN-INPUT.md` — полное ТЗ
3. `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/CHAIN-PLAN.md` — план + корректировки
4. Этот файл — API контракт
5. `c:/Users/pup/Desktop/2x2/2x2-shop/types/database.ts` — типы БД
6. `c:/Users/pup/Desktop/2x2/2x2-shop/features/admin/types.ts` — все типы для UI
7. `c:/Users/pup/Desktop/2x2/2x2-shop/features/admin/api/orders.ts` — API заказов (VALID_TRANSITIONS экспортирована)
8. `c:/Users/pup/Desktop/2x2/2x2-shop/features/admin/schemas/` — все Zod-схемы (FormData типы)

#### Подзадача 1: Страница `/admin/orders` (page.tsx)

- Импортировать `getAdminOrders`, `getNewOrdersCount` из `@/features/admin/api/orders`
- Импортировать `exportOrdersAction` из `@/features/admin/actions/orders`
- Использовать тип `AdminOrderFilters` из `@/features/admin/types`
- **Табы:** All, New (badge = `getNewOrdersCount()`), Confirmed, In Production, Ready, Shipped, Delivered, Cancelled, One-Click (type='one_click')
- **Поиск:** по номеру/имени/телефону (поле `search`)
- **Фильтры:** дата (date_from/date_to), оплата (payment_status)
- **TanStack Table:** колонки: order_number, type, customer_name+phone, StatusBadge, payment_status badge, total, delivery_type, created_at, actions (view, change status)
- **Пагинация:** 20/page, используй `total` из ответа
- **CSV экспорт:** вызвать `exportOrdersAction(filters)`, создать Blob, скачать
- **Массовые действия:** смена статуса

**Критерии приёмки:**
- [ ] Табы переключают фильтр status
- [ ] Поиск работает по номеру/имени/телефону
- [ ] Пагинация работает
- [ ] CSV скачивается
- [ ] Badge «Новые» на табе показывает счётчик

#### Подзадача 2: Страница `/admin/orders/[id]` (page.tsx)

- Импортировать `getOrderById` из `@/features/admin/api/orders`
- Импортировать `updateOrderStatusAction`, `assignOrderAction`, `addCommentAction` из `@/features/admin/actions/orders`
- Использовать тип `OrderFull` из `@/features/admin/types`
- **2 колонки** (desktop), 1 (mobile)
- **Левая:** состав заказа (таблица items с product_image/product_name, sku, price, quantity, total + подитоги), клиент (name, phone, email), доставка (type, address, tariff, cost, cdek_tracking_url, cdek_order_number), оплата (payment_status badge, payment_method, paid_at, total)
- **Правая:** OrderStatusStepper, dropdown смены статуса (только allowed transitions из `VALID_TRANSITIONS`), комментарий менеджера (textarea + save), назначение менеджера (Select), история статусов (timeline: status_history), кнопка «Отменить заказ» (ConfirmDialog)

**Критерии приёмки:**
- [ ] Все данные заказа отображаются
- [ ] Dropdown статуса показывает только допустимые переходы
- [ ] Смена статуса работает через action
- [ ] Комментарий сохраняется
- [ ] Timeline отображает историю

#### Подзадача 3: Компонент `OrderStatusStepper`

- Создать в `features/admin/components/OrderStatusStepper.tsx`
- Импортировать `VALID_TRANSITIONS` из `@/features/admin/api/orders` (для визуального отображения — не для логики)
- Props: `currentStatus: OrderStatus`
- Визуальный горизонтальный степпер: Новый → Подтверждён → В производстве → Готов → Отправлен → Доставлен → Завершён
- Текущий шаг — акцент, пройденные — зелёные, будущие — серые
- Cancelled/Returned — красный badge отдельно

**Важно:** `VALID_TRANSITIONS` экспортируется из `features/admin/api/orders.ts` — это server-only файл. Для клиентского компонента можно:
1. Дублировать карту переходов в клиентском файле (рекомендуемый вариант — карта маленькая и статичная)
2. Или передавать допустимые переходы как props из серверного компонента

#### Подзадача 4: Страница `/admin/customers`

- Импортировать `getCustomers`, `getCustomerOrders` из `@/features/admin/api/customers`
- Типы: `CustomerFilters`, `CustomerSummary` из `@/features/admin/types`
- **AdminTable:** name, phone, email, orders_count, total_spent, last_order_date
- **Поиск** по имени/телефону/email
- **Клик** → Sheet с контактами + список заказов (из `getCustomerOrders(phone)`)

#### Подзадача 5: Блог `/admin/blog`

- Импортировать из `@/features/admin/api/blog`: `getBlogPosts`, `getBlogPostById`, `getBlogCategories`
- Импортировать actions из `@/features/admin/actions/blog`: `createBlogPostAction`, `updateBlogPostAction`, `deleteBlogPostAction`, `createBlogCategoryAction`, `updateBlogCategoryAction`, `deleteBlogCategoryAction`
- Zod-схемы: `blogPostSchema`, `blogCategorySchema` из `@/features/admin/schemas/blog`
- Типы: `BlogPostFilters`, `BlogPostFull`, `BlogCategoryFormData`, `BlogPostFormData` из schemas

**Страницы:**
- `/admin/blog` — список: табы (all/published/draft/archived), таблица (cover_image_url thumbnail, title, category_name, author_full_name, status badge, views_count, created_at, actions)
- `/admin/blog/[id]` — редактор: title input, slug auto, category Select, cover_image_url upload (ImageUploader с bucket='blog'), excerpt textarea, content (RichTextEditor — уже есть), SEO fields (SerpPreview — уже есть), status + published_at, tags
- `/admin/blog/categories` — Dialog CRUD, drag-and-drop sort (dnd-kit)

#### Подзадача 6: CMS `/admin/content`

**Banners** `/admin/content/banners`:
- Imports: `getBanners` from api, actions from `@/features/admin/actions/banners`
- Schema: `bannerSchema` from `@/features/admin/schemas/banner`
- Список с drag-and-drop (dnd-kit), Dialog для CRUD: title, subtitle, image (desktop/mobile), link, button_text, badge, position (hero/promo), is_active, active_from/to date pickers

**Pages** `/admin/content/pages`:
- Imports: `getPages`, `getPageById` from api, actions from `@/features/admin/actions/pages`
- Schema: `pageSchema` from `@/features/admin/schemas/page`
- Список + отдельная страница или Dialog редактора с TipTap

**Menu** `/admin/content/menu`:
- Imports: `getMenuItems` from api, actions from `@/features/admin/actions/menu`
- Schema: `menuItemSchema` from `@/features/admin/schemas/menu`
- 2 секции: Header / Footer (position param), drag-and-drop list, Dialog: title, url, icon, is_active, open_in_new_tab

#### Подзадача 7: SEO `/admin/seo`

- Imports: `getSeoEntities`, `getRedirects`, `getSeoTemplates` from `@/features/admin/api/seo`
- Actions: `createRedirectAction`, `updateRedirectAction`, `deleteRedirectAction`, `saveSeoTemplatesAction` from `@/features/admin/actions/seo`
- Schemas: `redirectSchema`, `seoTemplateSchema`
- **Табы:** Мета-теги (tabs внутри: Products, Categories, Pages, Posts → таблица с seo_title, seo_description, filled badge), Шаблоны (template inputs с переменными {name}, {category}, {price}), Редиректы (таблица: from_path, to_path, type badge 301/302, is_active toggle; Dialog CRUD)

#### Подзадача 8: Настройки `/admin/settings`

- Imports: `getSettings` from `@/features/admin/api/settings`
- Action: `updateSettingsAction` from `@/features/admin/actions/settings`
- Schemas: `generalSettingsSchema`, `legalSettingsSchema`, `brandingSettingsSchema`, `deliverySettingsSchema`, `promoBarSettingsSchema`
- **5 табов**, каждый — отдельная форма (react-hook-form + zodResolver):
  1. Общие: store_name, store_description, store_phone, store_email, store_address, working_hours
  2. Юр.данные: legal_name, legal_inn, legal_ogrn, legal_address
  3. Брендинг: logo_url (ImageUploader), favicon_url (ImageUploader), social_vk, social_telegram, social_whatsapp
  4. Доставка: cdek_from_city, cdek_from_city_code, free_delivery_threshold
  5. Промо-бар: promo_bar_text, promo_bar_link, promo_bar_active (с preview)
- При сохранении: собрать все поля таба в массив `[{key, value}]` и вызвать `updateSettingsAction`

#### Подзадача 9: Sidebar badge новых заказов

- `features/admin/components/AdminSidebar.tsx` — добавить badge рядом с «Заказы»
- Данные: `getNewOrdersCount()` из `@/features/admin/api/orders`
- Sidebar — серверный компонент, можно вызывать напрямую

### Ограничения

- НЕ менять `store/cart.ts`, `lib/supabase/middleware.ts`, `middleware.ts`
- НЕ менять компоненты в `components/shop/`
- Glassmorphism стиль (как в 06+07)
- Все новые компоненты → `features/admin/components/`
- `'use client'` только где нужен интерактив
- Sonner для toast
- next/image для изображений
- Responsive mobile-friendly
- 0 `as any`, 0 `as never`

### Критерии приёмки

- [ ] `/admin/orders` — табы, поиск, фильтры, пагинация, CSV export
- [ ] `/admin/orders/[id]` — 2 колонки, степпер, timeline, комментарий
- [ ] OrderStatusStepper компонент
- [ ] `/admin/customers` — агрегация, Sheet карточка
- [ ] `/admin/blog` — список, редактор с TipTap, категории
- [ ] `/admin/content/banners` — CRUD, drag-and-drop
- [ ] `/admin/content/pages` — CRUD с TipTap
- [ ] `/admin/content/menu` — header/footer, drag-and-drop
- [ ] `/admin/seo` — мета-теги, шаблоны, редиректы
- [ ] `/admin/settings` — 5 табов с формами
- [ ] Sidebar badge новых заказов
- [ ] `pnpm typecheck` → 0 errors
- [ ] 0 `as any` / `as never` / `@ts-ignore`

## 7. Контекст для следующего агента

Что обязательно прочитать перед стартом:

- `/c/Users/pup/Desktop/WORK/1clin/CLAUDE.md` — общий брифинг
- `/c/Users/pup/Desktop/WORK/1clin/agents/tasks/CHAIN-INPUT.md` — полное ТЗ
- `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/CHAIN-PLAN.md` — план + корректировки
- Этот файл (`chain-20260416-151753-1-from-backend-developer.md`) — API контракт
- `c:/Users/pup/Desktop/2x2/2x2-shop/features/admin/types.ts` — все типы
- `c:/Users/pup/Desktop/2x2/2x2-shop/features/admin/components/` — существующие компоненты (AdminTable, AdminSearch, StatusBadge, RichTextEditor, ImageUploader, SerpPreview, AdminSidebar и т.д.)
- `c:/Users/pup/Desktop/2x2/2x2-shop/app/admin/products/` — образец страницы админки (паттерн)

## 8. Как продолжить (инструкция для пользователя)

> Открой новый диалог Claude Code и напиши:
> «Ты — субагент `frontend-developer` проекта «2х2». Прочитай `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/chain-20260416-151753-1-from-backend-developer.md` и выполни все UI-задачи из раздела 6. Код: `c:/Users/pup/Desktop/2x2/2x2-shop`. По завершении напиши handoff в `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/chain-20260416-151753-2-from-frontend-developer.md`.»
