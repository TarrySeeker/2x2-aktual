# Отчёт о передаче работ

**От агента:** `backend-developer`
**Кому:** `frontend-developer`
**Дата:** 2026-04-15
**Этап проекта:** `05-cart-checkout` (подэтап 3.2 — Checkout UI + /api/orders)

---

## 1. Что сделано

- Проверены RLS-политики на таблицах `orders`, `order_items`, `order_status_history` (см. verdict ниже).
- Проверен триггер автогенерации `order_number` (см. verdict ниже).
- Создана Zod-схема `orderSchema` с cross-field validation (superRefine) + тип `OrderInput`.
- Создана чистая функция `calculateTotals()` для серверного пересчёта стоимости.
- Создан API-роут `POST /api/orders` — rate limit, Zod-валидация, серверный пересчёт, INSERT в 3 таблицы.
- `pnpm typecheck` → **0 errors**.
- `pnpm build` → **зелёный** (Next.js 16.2.3 Turbopack).
- `pnpm lint` → **0 errors**, 5 pre-existing warnings (ни одного из новых файлов).
- `grep "as any\|as never"` по новым файлам → **0**.
- `store/cart.ts` и `types/database.ts` — **не изменены**.

## 2. Артефакты (созданные/изменённые файлы)

| Файл | Что в нём |
|------|-----------|
| `lib/checkout/order-schema.ts` | Zod-схема `orderSchema` (с superRefine для B2B/courier), тип `OrderInput` |
| `lib/checkout/totals.ts` | Чистая функция `calculateTotals()` + интерфейсы `TotalsInput`, `TotalsResult` |
| `app/api/orders/route.ts` | POST handler: rate limit → JSON parse → Zod → server totals → INSERT orders/order_items/order_status_history |

Все файлы в `/c/Users/pup/Desktop/2x2/2x2-shop/`.

## 3. Ключевые решения

- **Решение:** `OrderType = "cart"` (не `"retail"` как в CHAIN-INPUT).
  **Почему:** `types/database.ts:33` определяет `OrderType = "cart" | "one_click"`. Менять типы БД запрещено в 3.2.

- **Решение:** Не генерировать `order_number` в хэндлере — передаём `null`, триггер БД генерирует `ORD-{LPAD(id, 6, '0')}`.
  **Почему:** В миграции `00001_initial_schema.sql` есть два триггера: `tr_orders_number` (BEFORE INSERT) и `tr_orders_number_post` (AFTER INSERT). Они автоматически заполняют `order_number`.

- **Решение:** Убраны все `z.preprocess()` из Zod-схемы, заменены на `.optional()` / `.or(z.literal(""))`.
  **Почему:** `z.preprocess()` в комбинации с `.superRefine()` на корневом объекте вызывает деградацию типов в TypeScript (поля с `.default()` теряют narrowing, optional-строки получают тип `{}`). Без `preprocess` все типы чистые.

- **Решение:** `OrderInput` экспортируется от `_baseSchema` (без superRefine), а не от `orderSchema`.
  **Почему:** `.superRefine()` оборачивает в `ZodEffects`, что портит вывод типов для `.default()` полей (isB2B, promoDiscount). `_baseSchema` даёт чистый тип. Для frontend формы `orderSchema` (с superRefine) используется для валидации через `zodResolver`.

- **Решение:** `delivery_address` хранится как `{ street: "..." }` (JSONB `DeliveryAddress`) для курьерской доставки.
  **Почему:** Поле `delivery_address` в БД имеет тип JSONB → `DeliveryAddress`. Для простого адреса курьера используем поле `street`. Для CDEK (3.3) будет заполняться полная структура.

- **Решение:** `as Json` для `attributes` в order_items, `as OrderInput` для `parsed.data`.
  **Почему:** `Record<string, string>` не напрямую assignable к `Json` через union; `parsed.data` из superRefine не assignable к `OrderInput` из базовой схемы. Оба каста безопасны (runtime типы совпадают). Нет `as any` / `as never`.

## 4. Проблемы и риски

### RLS Verdict

| Таблица | RLS | Public INSERT policy | Service-role |
|---------|-----|---------------------|--------------|
| `orders` | ✅ ENABLED | ✅ `"public insert orders"` — `WITH CHECK (true)` | ✅ Bypasses RLS |
| `order_items` | ✅ ENABLED | ✅ `"public insert order_items"` — `WITH CHECK (true)` | ✅ Bypasses RLS |
| `order_status_history` | ✅ ENABLED | ❌ Нет public INSERT | ✅ Bypasses RLS |

**Verdict:** Service-role INSERT работает для всех 3 таблиц. ⚠️ Обратить внимание: `orders` и `order_items` имеют `FOR INSERT WITH CHECK (true)` для public/anon — это значит anon-ключ тоже может делать INSERT напрямую. Сейчас это не проблема (мы используем service-role через API), но при подключении Supabase Auth на клиенте стоит пересмотреть эти политики.

### order_number Verdict

- ✅ Триггер **ЕСТЬ** (`tr_orders_number` BEFORE INSERT + `tr_orders_number_post` AFTER INSERT).
- Формат: `ORD-{LPAD(id, 6, '0')}` (например `ORD-000042`).
- Handler передаёт `order_number: undefined` (optional в InsertRow), триггер заполняет.
- `.select("id, order_number")` после INSERT возвращает уже сгенерированный номер.

### Прочие риски

- ⚠️ Курьерская доставка = 500₽ (hardcoded placeholder). Нужно заменить реальным тарифом.
- ⚠️ `installationCost = 0` (placeholder). Нужна бизнес-логика расчёта.
- ⚠️ Промокод записывается в `promo_code` как строка, но `promo_code_id = null`. Валидация промокода и привязка к таблице promo_codes — за пределами scope 3.2.
- ⚠️ Нет atomicity — если INSERT в `order_items` или `order_status_history` упадёт, заказ в `orders` останется без позиций/истории. В production нужна транзакция (Supabase RPC или edge function). Для 3.2 — acceptable, т.к. service-role и controlled environment.

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

Ничего. Все данные для 3.2 имеются. Суpabase ключи не нужны для typecheck/build (API возвращает 503 если не настроен).

## 6. Задачи для следующего агента

### frontend-developer — Подэтап 3.2 Frontend

**Код магазина:** `/c/Users/pup/Desktop/2x2/2x2-shop`
**Документация:** `/c/Users/pup/Desktop/WORK/1clin`

#### Задача 1: Страница `/checkout` (RSC)

Создать `app/checkout/page.tsx`:
- `export const metadata = { title: 'Оформление заказа | 2×2', description: 'Оформите заказ быстро и удобно' }`.
- Тело: `<CheckoutPageClient />` (client component).

#### Задача 2: `CheckoutPageClient.tsx`

Создать `components/shop/checkout/CheckoutPageClient.tsx`:
- `"use client"`, `useHydrated()` guard.
- Подписка на `useCartStore` — `items`, `getSubtotal`, `getTotal`, `promoCode`, `promoDiscount`, `clearCart`.
- Если `items.length === 0` → redirect на `/cart` через `useEffect` + `router.replace('/cart')`.
- `React Hook Form` + `zodResolver(orderSchema)` — импорт из `@/lib/checkout/order-schema`.
  - ⚠️ **Проверить** что `@hookform/resolvers` установлен в package.json. Если нет — `pnpm add @hookform/resolvers`.
- Default values: `{ customer: { isB2B: false }, delivery: { type: 'pickup' }, payment: { method: 'cash_on_delivery' }, items: [] }`.
- Items в форму через `useEffect` / `setValue('items', cartItems.map(i => ({ productId: i.productId, ... })))`.
- Двухколоночный grid: `lg:grid-cols-[2fr_1fr]` desktop, одна колонка mobile.
- Слева: секции формы (задачи 3a–3e).
- Справа: sticky `<OrderSummary />` (задача 3f).
- На mount: `trackEvent(EVENTS.checkout_view, { items_count, subtotal, total })`.
- На submit: POST `/api/orders` с JSON body → при успехе `clearCart()` + `router.push('/checkout/success?order=' + orderNumber)` + `trackEvent(EVENTS.order_created, ...)`. При ошибке → `toast.error(sonner)` + `trackEvent(EVENTS.order_error, ...)`.
- Disabled submit при `formState.isSubmitting`.

#### Задача 3: Секции формы

Создать `components/shop/checkout/sections/`:

**a) `ContactSection.tsx`**
- Поля: `customer.name` (required), `customer.phone` (required), `customer.email` (optional).
- Toggle «Я юрлицо» (`customer.isB2B`) → раскрывает CompanyFieldset: `customer.company.name`, `customer.company.inn`, `customer.company.kpp`, `customer.company.address`.

**b) `DeliverySection.tsx`**
- Radio group (3 опции):
  - **Самовывоз** (`pickup`) — адрес: «Ханты-Мансийск, ул. Парковая 92 Б», бесплатно.
  - **Курьер** (`courier`) — 500₽, раскрывает поле `delivery.address` (обязательное).
  - **СДЭК** (`cdek`) — `disabled`, хинт «Доступно в следующем обновлении».

**c) `InstallationSection.tsx`**
- Checkbox `installation.required` → раскрывает: `installation.address`, `installation.date`, `installation.notes`.

**d) `PaymentSection.tsx`**
- Radio group (3 опции):
  - **Оплата при получении** (`cash_on_delivery`).
  - **Счёт для юрлиц** (`invoice`) — default если `isB2B`. Хинт: «Счёт выставит менеджер».
  - **CDEK Pay** (`cdek_pay`) — `disabled`, хинт «Доступно в следующем обновлении».

**e) `CommentSection.tsx`**
- Textarea `customerComment`, max 2000, счётчик символов.

**f) `OrderSummary.tsx`**
- Компактный список позиций: name × qty = subtotal.
- Subtotal / Доставка / Скидка / **Итого** (bold).
- Submit-button «Подтвердить заказ» (type=submit). Disabled при `isSubmitting` или invalid форме.
- На mobile: не sticky, под формой.

#### Задача 4: Страница `/checkout/success`

Создать `app/checkout/success/page.tsx`:
- `metadata: { title: 'Заказ принят | 2×2' }`.
- `searchParams.order` → «Заказ #{order} принят».
- Если `searchParams.order` отсутствует → generic «Спасибо за заказ».
- Кнопка «Вернуться в каталог» → `/services`.
- Телефон: `+7-932-424-77-40` (trackEvent `phone_click`).

#### Задача 5: Analytics events

Добавить в `lib/analytics.ts` → `EVENTS`:
```ts
checkout_view: 'checkout_view',
checkout_submit: 'checkout_submit',
order_created: 'order_created',
order_error: 'order_error',
```
Не ломать существующие events. `checkout_start` уже есть.

#### Задача 6: Очистка корзины

`clearCart()` вызывается в `CheckoutPageClient` **до** `router.push(...)` в success handler.
**НЕ** делать очистку в success page (race condition при refresh).

#### Критерии приёмки (frontend)

- [ ] `pnpm typecheck` → 0 errors.
- [ ] `pnpm build` → зелёный.
- [ ] `pnpm lint` → 0 errors.
- [ ] `app/checkout/page.tsx` + `app/checkout/success/page.tsx` созданы.
- [ ] `components/shop/checkout/` содержит CheckoutPageClient + 6 sections.
- [ ] `lib/analytics.ts` содержит 4 новых EVENTS.
- [ ] Корзина пустая → redirect на `/cart`.
- [ ] Submit формы → POST `/api/orders` → redirect на success.
- [ ] `store/cart.ts` **не изменён**.
- [ ] `grep "as any\|as never"` по новым файлам → 0.

#### API Contract для frontend

**URL:** `POST /api/orders`

**Request body** (JSON):
```ts
{
  customer: {
    name: string;          // min 2, max 100
    phone: string;         // RU phone, cleaned by Zod
    email?: string;        // optional, valid email or ""
    isB2B?: boolean;       // default false
    company?: {            // required if isB2B
      name: string;
      inn: string;         // 10 or 12 digits
      kpp?: string;        // 9 digits or ""
      address?: string;    // min 5 or ""
    };
  };
  delivery: {
    type: "pickup" | "courier" | "cdek";
    address?: string;      // required if type === "courier"
  };
  installation?: {
    required?: boolean;    // default false
    address?: string;
    date?: string;         // ISO date string
    notes?: string;        // max 1000
  };
  payment: {
    method: "cash_on_delivery" | "invoice" | "cdek_pay";
  };
  promoCode?: string;
  promoDiscount?: number;  // default 0
  customerComment?: string; // max 2000
  items: Array<{
    productId: number;     // int, positive
    variantId?: number;    // int, positive
    name: string;          // min 1, max 300
    sku?: string;
    price: number;         // nonnegative
    quantity: number;      // int, positive
    imageUrl?: string;
    attributes?: Record<string, string>;
  }>;                      // min 1 item
  utm?: {
    source?: string;
    medium?: string;
    campaign?: string;
  };
}
```

**Response (success, 200):**
```json
{ "ok": true, "orderId": 42, "orderNumber": "ORD-000042" }
```

**Response (validation error, 400):**
```json
{ "error": "Имя обязательно; Укажите адрес доставки курьером", "details": [...] }
```

**Response (rate limit, 429):**
```json
{ "error": "Слишком много запросов, попробуйте позже" }
```

**Response (Supabase not configured, 503):**
```json
{ "error": "Сервис временно недоступен" }
```

**Response (server error, 500):**
```json
{ "error": "Не удалось создать заказ, попробуйте позже" }
```

#### Жёсткие ограничения

- **НЕ** менять `store/cart.ts`, `types/database.ts`, `lib/checkout/order-schema.ts`, `lib/checkout/totals.ts`, `app/api/orders/route.ts`.
- **НЕ** интегрировать СДЭК widget/API — это 3.3.
- **НЕ** интегрировать CDEK Pay — это 3.4.
- **НЕ** отправлять email/Telegram.
- **НЕ** использовать `as any` / `as never`.
- **НЕ** запускать `pnpm dev` (виснет headless).
- **НЕ** коммитить в git.

## 7. Контекст для следующего агента

Что обязательно прочитать:

- `/c/Users/pup/Desktop/WORK/1clin/CLAUDE.md` — общий брифинг
- `/c/Users/pup/Desktop/WORK/1clin/agents/tasks/CHAIN-INPUT.md` — полная спецификация
- `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/CHAIN-PLAN.md` — план цепочки
- Этот файл (`chain-20260415-232153-1-from-backend-developer.md`)
- `/c/Users/pup/Desktop/2x2/2x2-shop/lib/checkout/order-schema.ts` — Zod-схема + тип OrderInput
- `/c/Users/pup/Desktop/2x2/2x2-shop/lib/checkout/totals.ts` — calculateTotals
- `/c/Users/pup/Desktop/2x2/2x2-shop/app/api/orders/route.ts` — API handler
- `/c/Users/pup/Desktop/2x2/2x2-shop/store/cart.ts` — CartStore (shape, clearCart, promoCode, promoDiscount)
- `/c/Users/pup/Desktop/2x2/2x2-shop/lib/analytics.ts` — EVENTS (добавить 4 новых)
- `/c/Users/pup/Desktop/2x2/2x2-shop/lib/use-hydrated.ts` — useHydrated guard
- `/c/Users/pup/Desktop/2x2/2x2-shop/lib/format.ts` — formatRub

## 8. Как продолжить (инструкция для пользователя)

> Открой новый диалог Claude Code и напиши:
> «Ты — субагент 'frontend-developer' проекта «2х2». Прочитай `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/chain-20260415-232153-1-from-backend-developer.md` и `/c/Users/pup/Desktop/WORK/1clin/agents/tasks/CHAIN-INPUT.md`. Выполни задачи из handoff'а. Код магазина: `/c/Users/pup/Desktop/2x2/2x2-shop`. Handoff'ы пиши в `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/`.»
