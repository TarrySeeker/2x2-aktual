# Отчёт о передаче работ

**От агента:** `orchestrator`
**Кому:** `backend-developer`
**Дата:** 2026-04-16
**Этап проекта:** `06+07-admin-core-products (объединённый)`

---

## 1. Что сделано

- Orchestrator составил план, см. `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/CHAIN-PLAN.md`.
- Определена цепочка: backend-developer → frontend-developer → tester → code-reviewer.
- Проанализирована существующая инфраструктура: middleware готов, Supabase клиенты готовы, types/database.ts содержит все нужные типы.
- Подтверждено: `app/admin/`, `features/admin/`, `features/auth/` — пустые, всё создаётся с нуля.

## 2. Артефакты (созданные/изменённые файлы)

| Файл | Что в нём |
|------|-----------|
| `agents/handoffs/CHAIN-PLAN.md` | План цепочки 06+07 |
| `agents/handoffs/chain-20260416-135011-order.txt` | Порядок агентов |
| `agents/handoffs/chain-20260416-135011-from-orchestrator.md` | Этот handoff |

## 3. Ключевые решения

- **Решение:** Объединить этапы 06 и 07 в одну цепочку.
  **Почему:** Backend API для auth, dashboard, products и categories логически связаны. Один проход backend-developer → frontend-developer минимизирует переключения.

- **Решение:** backend-developer устанавливает ВСЕ пакеты (включая frontend: @tanstack/react-table, recharts, @tiptap/*, @dnd-kit/*, react-dropzone).
  **Почему:** Установка пакетов — операция с файловой системой (pnpm add), её надо сделать один раз в начале. Frontend-developer придёт и сразу будет использовать.

- **Решение:** Dashboard API использует `createAdminClient()` (service-role), обходит RLS.
  **Почему:** Admin dashboard должен видеть все данные без ограничений RLS. Это безопасно, т.к. admin routes защищены middleware + requireAdmin().

- **Решение:** P2-003 и P2-005 закрываются backend-developer'ом попутно.
  **Почему:** Это мелкие удаления мёртвого кода, которые не требуют отдельного агента.

## 4. Проблемы и риски

- ⚠️ Sandbox может не позволить `pnpm add`. Если так — записать команду в handoff и перейти к коду. Пользователь выполнит `pnpm add` вручную.
- ⚠️ `@tiptap/*` пакетов много (7 шт). Убедиться, что все совместимы с React 19.
- ⚠️ `createAdminClient()` использует `SUPABASE_SERVICE_ROLE_KEY` — убедиться, что он НЕ утекает через client-side imports.

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

Ничего не требуется для начала работы. Все данные — моки/заглушки.

## 6. Задачи для следующего агента

### backend-developer — полный список задач

**Обязательное чтение перед началом:**
1. `/c/Users/pup/Desktop/WORK/1clin/CLAUDE.md` — клиент, стек, стандарты
2. `/c/Users/pup/Desktop/WORK/1clin/agents/tasks/CHAIN-INPUT.md` — детальное ТЗ (ГЛАВНЫЙ ДОКУМЕНТ, там всё расписано)
3. Этот файл

**Рабочая папка:** `c:/Users/pup/Desktop/2x2/2x2-shop`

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

---

### Задача 2: Auth helpers (`src/features/auth/api.ts`)

```typescript
import "server-only";
// signIn(email, password) — supabase.auth.signInWithPassword
// signOut() — supabase.auth.signOut + redirect /admin/login
// getSession() — supabase.auth.getSession (server component)
// getProfile() — getSession → .from('profiles').select('*').eq('id', user.id).single()
// requireAdmin() — getProfile() + проверка role !== 'content' (throws/redirect)
// requireAuth() — getProfile() (любая роль, throws/redirect)
```

Использовать:
- `createClient` из `lib/supabase/server.ts` — для server components
- `createAdminClient` из `lib/supabase/admin.ts` — для service-role операций

---

### Задача 3: Dashboard API (`src/features/admin/api/dashboard.ts`)

```typescript
import "server-only";

export async function getDashboardStats(): Promise<DashboardStats>
// Promise.all: выручка сегодня vs вчера, заказы, средний чек, новые заказы

export async function getRevenueChart(days: 7 | 30): Promise<ChartDataPoint[]>
// GROUP BY дни, SUM(total) WHERE payment_status='paid'

export async function getLatestOrders(limit?: number): Promise<OrderRow[]>
// ORDER BY created_at DESC LIMIT 5

export async function getTopProducts(limit?: number): Promise<TopProduct[]>
// order_items JOIN products GROUP BY product_id

export async function getLowStockProducts(): Promise<ProductRow[]>
// WHERE stock < 5 AND status='active'

export async function getPendingReviews(limit?: number): Promise<ReviewRow[]>
// WHERE status='pending' LIMIT 5
```

Использовать `createAdminClient()`.

---

### Задача 4: Products API (`src/features/admin/api/products.ts`)

```typescript
import "server-only";

export async function getAdminProducts(filters: AdminProductFilters): Promise<{ data: ProductWithImage[]; total: number }>
// Фильтры: search, status, category_id, page, perPage=20
// JOIN: product_images (is_primary), categories.name

export async function getProductById(id: number): Promise<ProductFull>
// Product + all images + all variants + category

export async function createProduct(data: ProductFormData): Promise<{ id: number }>
// INSERT product → INSERT images → INSERT variants

export async function updateProduct(id: number, data: ProductFormData): Promise<void>
// UPDATE product, UPSERT images, UPSERT variants

export async function deleteProduct(id: number): Promise<void>
export async function duplicateProduct(id: number): Promise<{ id: number }>
// slug + "-copy-" + timestamp

export async function bulkUpdateStatus(ids: number[], status: ProductStatus): Promise<void>
export async function bulkDelete(ids: number[]): Promise<void>
```

---

### Задача 5: Categories API (`src/features/admin/api/categories.ts`)

```typescript
import "server-only";

export async function getCategoriesTree(): Promise<CategoryTreeNode[]>
// Рекурсивное дерево из parent_id

export async function getCategoriesFlat(): Promise<CategoryRow[]>
// Для Select'ов

export async function createCategory(data: CategoryFormData): Promise<{ id: number }>
export async function updateCategory(id: number, data: CategoryFormData): Promise<void>
export async function deleteCategory(id: number): Promise<void>
// Проверить: есть ли товары? → ошибка "Сначала переместите товары"

export async function reorderCategories(items: { id: number; sort_order: number; parent_id: number | null }[]): Promise<void>
```

---

### Задача 6: Upload API route (`src/app/api/upload/route.ts`)

```typescript
import "server-only";
// POST: FormData с file + bucket + path
// Валидация: jpg/png/webp/svg, max 5MB
// Upload в Supabase Storage
// Return: { url: string }
// Auth: requireAuth()
// Rate limit: 20 req / 60s по IP
```

---

### Задача 7: Transliterate (`src/lib/transliterate.ts`)

```typescript
export function transliterate(text: string): string
// "Световые буквы" → "svetovye-bukvy"
// Кириллица → латиница, пробелы → дефисы, спецсимволы удалить, toLowerCase
```

---

### Задача 8: Types (`src/features/admin/types.ts`)

```typescript
export interface DashboardStats {
  revenue: { today: number; yesterday: number };
  orders: { today: number; yesterday: number };
  avgCheck: { today: number; yesterday: number };
  newOrders: number;
}
export interface ChartDataPoint { date: string; revenue: number }
export interface TopProduct { id: number; name: string; image_url: string | null; sold: number; revenue: number }
export interface AdminProductFilters { search?: string; status?: ProductStatus; categoryId?: number; page: number; perPage: number }
export interface ProductFormData { ... } // Zod-inferred from productSchema
export interface CategoryFormData { ... } // Zod-inferred from categorySchema
export interface CategoryTreeNode extends CategoryRow { children: CategoryTreeNode[] }
export interface ProductWithImage extends ProductRow { primary_image_url: string | null; category_name: string | null }
export interface ProductFull extends ProductRow { images: ProductImageRow[]; variants: ProductVariantRow[]; category: CategoryRow | null }
```

Типы `ProductRow`, `CategoryRow`, `ProductImageRow`, `ProductVariantRow` — из `types/database.ts`.

---

### Задача 9: Zod-схемы

- `src/features/admin/schemas/product.ts` — productSchema (name required, slug auto-generated, price >=0, etc.)
- `src/features/admin/schemas/category.ts` — categorySchema (name required, slug auto-generated, parent_id optional)

---

### Задача 10: P2 fixes

1. `src/lib/checkout/order-schema.ts` — удалить `promoDiscount` из `_baseSchema`
2. `src/app/api/payment/create/route.ts` — удалить `returnUrl` из `paymentCreateSchema`
3. `src/components/shop/checkout/CheckoutPageClient.tsx` — убрать `promoDiscount: 0` из `defaultValues` если есть

---

### Ограничения (СТРОГО)

- **`import "server-only"`** на строке 1 КАЖДОГО файла в `features/admin/api/` и `features/auth/api.ts`
- **`createAdminClient()`** из `lib/supabase/admin.ts` для admin operations
- **НЕ** импортировать `lib/supabase/admin.ts` в компоненты — только в `features/admin/api/` и `app/api/`
- **0** `as any`, `as never`, `@ts-ignore`
- Типизация через `InsertRow<"products">` из `lib/supabase/table-types.ts`
- **НЕ менять:** `store/cart.ts`, `lib/supabase/middleware.ts`, существующие API routes (orders, payment, cdek), `components/shop/`

### Критерии приёмки

- [ ] `pnpm typecheck` → 0 errors
- [ ] Все новые файлы в `features/admin/api/` и `features/auth/` имеют `import "server-only"`
- [ ] 0 `as any` / `as never` / `@ts-ignore` в новых файлах
- [ ] `store/cart.ts` и `middleware.ts` НЕ изменены
- [ ] Transliterate корректно обрабатывает: кириллица, спецсимволы, множественные пробелы, заглавные
- [ ] P2-003 (promoDiscount) и P2-005 (returnUrl) удалены
- [ ] Upload route: валидация типа файла + размера + auth + rate-limit

### Handoff

После завершения — записать отчёт в `agents/handoffs/chain-20260416-135011-1-from-backend-developer.md` по шаблону `TEMPLATE.md`. Следующий агент: **frontend-developer**.

## 7. Контекст для следующего агента

- `CLAUDE.md` — общий брифинг
- `agents/tasks/CHAIN-INPUT.md` — детальное ТЗ (содержит spec для КАЖДОГО агента)
- `agents/handoffs/CHAIN-PLAN.md` — план от orchestrator
- Этот файл (`agents/handoffs/chain-20260416-135011-from-orchestrator.md`)

## 8. Как продолжить (инструкция для пользователя)

> Открой новый диалог Claude Code и напиши:
> «Ты — субагент 'backend-developer' проекта «2х2». Прочитай `/c/Users/pup/Desktop/WORK/1clin/agents/tasks/CHAIN-INPUT.md` и `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/chain-20260416-135011-from-orchestrator.md`. Рабочая папка: `c:/Users/pup/Desktop/2x2/2x2-shop`. Выполни все задачи из handoff'а. В конце запиши отчёт в `agents/handoffs/chain-20260416-135011-1-from-backend-developer.md`.»
