# Отчёт о передаче работ

**От агента:** `orchestrator`
**Кому:** `backend-developer`
**Дата:** 2026-04-16
**Этап проекта:** `06-admin-core + 07-admin-products (объединённый)`

---

## 1. Что сделано

Orchestrator составил план, см. `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/CHAIN-PLAN.md`.

Предыдущие этапы закрыты:
- Этапы 1–2 (дизайн, каталог, калькулятор) — 🟢 GREEN
- Этап 3.1 (Cart) — 🟢 GREEN
- Этап 3.2 (Checkout) — 🟢 GREEN
- Этап 3.3+3.4 (СДЭК Widget + CDEK Pay) — 🟢 GREEN, commit `e06af62`
- Middleware для `/admin/*` — уже реализован и работает

## 2. Артефакты (созданные/изменённые файлы)

| Файл | Что в нём |
|------|-----------|
| `agents/handoffs/CHAIN-PLAN.md` | План цепочки 06+07 |
| `agents/handoffs/chain-20260416-143500-order.txt` | Порядок агентов |
| `agents/handoffs/chain-20260416-143500-from-orchestrator.md` | Этот файл |

## 3. Ключевые решения

- **Объединение 06+07:** Этапы объединены в одну цепочку, т.к. frontend-developer'у нужны ВСЕ API (auth + dashboard + products + categories) одновременно. Раздельный запуск привёл бы к двум проходам.
  **Почему:** Экономия времени, один backend pass → один frontend pass.

- **backend-developer первый:** Он устанавливает пакеты, создаёт все API/types/schemas — frontend зависит от этих exports.
  **Почему:** Frontend не может создавать компоненты без типов и API-функций.

- **Middleware НЕ трогаем:** `lib/supabase/middleware.ts` уже полностью реализован (auth check, role check, content manager restrictions, graceful skip). Создавать новый middleware.ts не нужно.
  **Почему:** Он уже работает корректно с commit'а Этапа 1+.

- **Admin client (service-role) только в `features/admin/api/` и `app/api/`:** Компоненты НИКОГДА не импортируют `lib/supabase/admin.ts` напрямую.
  **Почему:** Service-role key не должен попасть в client bundle.

- **P2-003 и P2-005 закрываем попутно:** Мелкие правки, не стоят отдельного прохода.
  **Почему:** Dead code из Stage 3.3+3.4, code-reviewer уже идентифицировал.

## 4. Проблемы и риски

- ⚠️ **Supabase может быть не сконфигурирован** — все API функции должны проверять `isSupabaseConfigured()` или graceful try/catch. Dashboard и products могут возвращать пустые данные.
- ⚠️ **@dnd-kit совместимость с React 19** — проверить при установке. Если несовместим — использовать `--legacy-peer-deps` или альтернативу.
- ⚠️ **TipTap bundle size** — может быть 200KB+. Frontend должен lazy load.

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

Ничего не блокирует разработку. Всё работает на моках/demo данных.

## 6. Задачи для следующего агента

### backend-developer — полный список задач

**Обязательное чтение перед началом:**
1. `/c/Users/pup/Desktop/WORK/1clin/CLAUDE.md` — общий брифинг
2. `/c/Users/pup/Desktop/WORK/1clin/agents/tasks/CHAIN-INPUT.md` — детальная спецификация (ГЛАВНЫЙ ДОКУМЕНТ)
3. `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/CHAIN-PLAN.md` — план от orchestrator
4. Этот файл

**Рабочая директория:** `c:/Users/pup/Desktop/2x2/2x2-shop`

---

### Задача 1: Установить пакеты

```bash
cd c:/Users/pup/Desktop/2x2/2x2-shop
pnpm add @tanstack/react-table recharts
pnpm add @tiptap/react @tiptap/starter-kit @tiptap/extension-link @tiptap/extension-image @tiptap/extension-text-align @tiptap/extension-underline @tiptap/pm
pnpm add @dnd-kit/core @dnd-kit/sortable @dnd-kit/utilities
pnpm add react-dropzone
```

**НЕ ставить:** sharp, tremor.

Если `@dnd-kit` конфликтует с React 19 — попробовать `--legacy-peer-deps` или найти совместимую версию.

### Задача 2: Auth helpers (`src/features/auth/api.ts`)

```typescript
import "server-only";
```

Функции:
- `signIn(email: string, password: string)` — `createClient()` из `lib/supabase/server.ts`, `supabase.auth.signInWithPassword`
- `signOut()` — `supabase.auth.signOut()` + redirect `/admin/login`
- `getSession()` — `supabase.auth.getSession()` (server component)
- `getProfile()` — getSession → `.from('profiles').select('*').eq('id', user.id).single()`
- `requireAdmin()` — getProfile() + проверка `role !== 'content'` (throws/redirect если нет доступа)
- `requireAuth()` — getProfile() (любая роль, throws/redirect если не авторизован)

Использовать `createClient` из `lib/supabase/server.ts` для server components.

### Задача 3: Dashboard API (`src/features/admin/api/dashboard.ts`)

```typescript
import "server-only";
```

Использовать `createAdminClient()` из `lib/supabase/admin.ts`.

6 функций (см. CHAIN-INPUT.md секцию "Dashboard API" для полной спецификации):
- `getDashboardStats()` — Promise.all: выручка сегодня vs вчера, заказы сегодня vs вчера, средний чек, новые заказы
- `getRevenueChart(days: 7 | 30)` — группировка по дням, SUM(total) WHERE payment_status='paid'
- `getLatestOrders(limit = 5)` — orders ORDER BY created_at DESC
- `getTopProducts(limit = 5)` — order_items JOIN products GROUP BY, SUM
- `getLowStockProducts()` — products WHERE stock < 5 AND status='active'
- `getPendingReviews(limit = 5)` — reviews WHERE status='pending'

**Graceful handling:** Если Supabase не сконфигурирован → возвращать пустые/нулевые данные, НЕ бросать ошибку.

### Задача 4: Products API (`src/features/admin/api/products.ts`)

```typescript
import "server-only";
```

8 функций (см. CHAIN-INPUT.md):
- `getAdminProducts(filters: AdminProductFilters)` — search, status, category_id, page, perPage=20, JOIN product_images (is_primary) + categories.name
- `getProductById(id: number)` — Product + all images + all variants + category
- `createProduct(data: ProductFormData)` — INSERT product → INSERT product_images → INSERT product_variants
- `updateProduct(id: number, data: ProductFormData)` — UPDATE product, UPSERT images, UPSERT variants
- `deleteProduct(id: number)` — DELETE (CASCADE)
- `duplicateProduct(id: number)` — Copy with slug + "-copy-" + timestamp
- `bulkUpdateStatus(ids: number[], status: ProductStatus)`
- `bulkDelete(ids: number[])`

Использовать типы `InsertRow<"products">` из `lib/supabase/table-types.ts`.

### Задача 5: Categories API (`src/features/admin/api/categories.ts`)

```typescript
import "server-only";
```

5 функций:
- `getCategoriesTree()` — все категории → рекурсивное дерево из parent_id
- `getCategoriesFlat()` — плоский список для Select'ов
- `createCategory(data: CategoryFormData)`
- `updateCategory(id: number, data: CategoryFormData)`
- `deleteCategory(id: number)` — проверить наличие товаров → ошибка "Сначала переместите товары"
- `reorderCategories(items: { id: number; sort_order: number; parent_id: number | null }[])`

### Задача 6: Upload API route (`src/app/api/upload/route.ts`)

```typescript
import "server-only";
```

- POST: принимает FormData с file + bucket + path
- Валидация: jpg/png/webp/svg, max 5MB
- Upload в Supabase Storage
- Return: `{ url: string }`
- Auth: requireAuth() — только авторизованные
- Rate limit: 20 req/60s по IP (использовать паттерн из существующего `lib/rate-limit.ts`)

### Задача 7: Transliterate (`src/lib/transliterate.ts`)

```typescript
export function transliterate(text: string): string
// Кириллица → латиница (ГОСТ 7.79-2000 System B или аналог)
// Пробелы → дефисы
// Спецсимволы удалить
// toLowerCase
// "Световые буквы" → "svetovye-bukvy"
// "Входная группа" → "vkhodnaya-gruppa"
```

### Задача 8: Types (`src/features/admin/types.ts`)

Все типы для админки:
- `DashboardStats` — revenue/orders/avgCheck/newOrders today + yesterday + changePercent
- `ChartDataPoint` — { date: string; revenue: number }
- `TopProduct` — { id, name, image_url, sold, revenue }
- `AdminProductFilters` — { search?, status?, categoryId?, page, perPage }
- `ProductFormData` — Zod-inferred from productSchema
- `CategoryFormData` — Zod-inferred from categorySchema
- `CategoryTreeNode` extends CategoryRow + { children: CategoryTreeNode[] }
- `ProductWithImage` — product + primary image + category name
- `ProductFull` — product + all images + all variants + category

### Задача 9: Zod schemas

- `src/features/admin/schemas/product.ts` — productSchema (name required, price required, slug auto/editable, status enum, etc.)
- `src/features/admin/schemas/category.ts` — categorySchema (name required, slug auto/editable, parent_id optional)

### Задача 10: P2 fixes (обязательно!)

- `lib/checkout/order-schema.ts` — удалить `promoDiscount` из `_baseSchema` (P2-003)
- `app/api/payment/create/route.ts` — удалить `returnUrl` из `paymentCreateSchema` (P2-005)
- `components/shop/checkout/CheckoutPageClient.tsx` — убрать `promoDiscount: 0` из `defaultValues` если есть

### Жёсткие ограничения

- **`import "server-only"`** на КАЖДОМ server-файле в `features/admin/api/` и `features/auth/`
- Использовать `createAdminClient()` из `lib/supabase/admin.ts` для admin operations
- **НЕ** импортировать `lib/supabase/admin.ts` в компоненты — только в `features/admin/api/` и `app/api/`
- 0 `as any`, 0 `as never`, 0 `@ts-ignore`
- Типизация через `InsertRow<"products">` из `lib/supabase/table-types.ts`
- **НЕ менять** `store/cart.ts`
- **НЕ менять** `lib/supabase/middleware.ts`
- **НЕ менять** существующие API routes (orders, payment, cdek)
- **НЕ менять** `components/shop/` компоненты (кроме P2 fix в CheckoutPageClient)

### Критерии приёмки

- [ ] Все пакеты установлены без ошибок
- [ ] `features/auth/api.ts` — 6 функций, `import "server-only"`
- [ ] `features/admin/api/dashboard.ts` — 6 функций, `import "server-only"`, Promise.all
- [ ] `features/admin/api/products.ts` — 8 функций, `import "server-only"`
- [ ] `features/admin/api/categories.ts` — 6 функций, `import "server-only"`
- [ ] `app/api/upload/route.ts` — auth + rate-limit + file-type + size validation
- [ ] `lib/transliterate.ts` — кириллица→латиница корректно
- [ ] `features/admin/types.ts` — все типы для dashboard + products + categories
- [ ] `features/admin/schemas/product.ts` + `category.ts` — Zod schemas
- [ ] P2-003 закрыт (promoDiscount удалён)
- [ ] P2-005 закрыт (returnUrl удалён)
- [ ] `pnpm typecheck` → 0 errors
- [ ] `pnpm build` → green
- [ ] 0 `as any` / `as never` в новых файлах

### Handoff

По завершении сохрани отчёт в `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/chain-20260416-143500-from-backend-developer.md` по шаблону `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/TEMPLATE.md`. В разделе "Кому" укажи `frontend-developer`. Перечисли ВСЕ созданные файлы и exports, чтобы frontend-developer знал, что импортировать.

## 7. Контекст для следующего агента

Что обязательно прочитать перед стартом:

- `/c/Users/pup/Desktop/WORK/1clin/CLAUDE.md` — общий брифинг
- `/c/Users/pup/Desktop/WORK/1clin/agents/tasks/CHAIN-INPUT.md` — полная спецификация этапа (ГЛАВНЫЙ ВХОД)
- `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/CHAIN-PLAN.md` — план от orchestrator
- Этот файл (`agents/handoffs/chain-20260416-143500-from-orchestrator.md`)

Код: `c:/Users/pup/Desktop/2x2/2x2-shop`

## 8. Как продолжить (инструкция для пользователя)

> Открой новый диалог Claude Code и напиши:
> «Ты — субагент 'backend-developer'. Прочитай `/c/Users/pup/Desktop/WORK/1clin/agents/tasks/CHAIN-INPUT.md` и `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/chain-20260416-143500-from-orchestrator.md`, выполни все задачи. Рабочая директория: `c:/Users/pup/Desktop/2x2/2x2-shop`.»
