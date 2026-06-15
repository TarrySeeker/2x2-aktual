# Отчёт о передаче работ

**От агента:** `orchestrator`
**Кому:** `backend-developer`
**Дата:** 2026-04-15
**Этап проекта:** `05-cart-checkout` (подэтап 3.2 — Checkout UI + /api/orders)

---

## 1. Что сделано

- Orchestrator составил план, см. `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/CHAIN-PLAN.md`.
- Stage 3.1 (Cart UI) завершён 🟢 GREEN, закоммичен (commit 9aa64aa).
- Проведён анализ существующего кода: `types/database.ts`, `lib/validation.ts`, `lib/rate-limit.ts`, `lib/supabase/admin.ts`, `app/api/leads/one-click/route.ts`.
- Обнаружено расхождение: CHAIN-INPUT пишет `type: 'retail' | 'b2b'`, но DB enum в `types/database.ts:33` = `OrderType = "cart" | "one_click"`. **Решение: использовать `"cart"` для веб-заказов.**

## 2. Артефакты (созданные/изменённые файлы)

| Файл | Что в нём |
|------|-----------|
| `agents/handoffs/CHAIN-PLAN.md` | План цепочки 3.2 |
| `agents/handoffs/chain-20260415-232153-order.txt` | Порядок вызова агентов |
| `agents/handoffs/chain-20260415-232153-from-orchestrator.md` | Этот файл |

## 3. Ключевые решения

- **Решение:** OrderType = `"cart"` (не `"retail"` как в CHAIN-INPUT).
  **Почему:** `types/database.ts:33` определяет `OrderType = "cart" | "one_click"`. Менять типы БД запрещено в 3.2.

- **Решение:** Цепочка из 4 агентов: backend → frontend → tester → code-reviewer.
  **Почему:** CHAIN-INPUT рекомендует именно эту цепочку. Не нужны database-architect (схема готова), designer, marketer, content-manager, seo, devops.

- **Решение:** `parseBody` из `lib/validation.ts` переиспользуется для Zod-валидации, новая схема живёт в `lib/checkout/order-schema.ts`.
  **Почему:** Паттерн уже устоявшийся (3 роута используют `parseBody`), вынос в отдельный файл = Feature-Sliced.

## 4. Проблемы и риски

- ⚠️ **OrderType расхождение** — зафиксировано выше, backend-developer обязан учесть.
- ⚠️ **order_number** — нужно проверить наличие DB-триггера. Если нет — генерировать в хэндлере.
- ⚠️ **`as unknown as InsertRow<'orders'>`** — паттерн из one-click допустим, но лучше попробовать прямой типинг без double cast.

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

Ничего. Все данные и доступы есть.

## 6. Задачи для следующего агента

### backend-developer — Подэтап 3.2 Backend

**Код магазина:** `/c/Users/pup/Desktop/2x2/2x2-shop`
**Документация:** `/c/Users/pup/Desktop/WORK/1clin`

#### Задача 1: Проверка RLS (ПЕРВЫМ ДЕЛОМ)

Прочитай файлы миграций в `supabase/migrations/` и проверь RLS-политики на:
- `orders` — есть ли `INSERT` policy для service_role?
- `order_items` — то же
- `order_status_history` — то же

**Ожидание:** service_role обходит RLS по умолчанию в Supabase. Но нужно убедиться, что RLS НЕ ОТКЛЮЧЕНА (иначе anon тоже может INSERT — дыра). Если RLS включена + нет explicit policy для service_role — это ОК (service_role bypass). Если RLS выключена — это проблема, описать в handoff.

#### Задача 2: Проверка order_number

Проверь миграции — есть ли триггер auto-генерации `order_number` при INSERT в orders. Из `types/database.ts:430` видно что `order_number` в Insert = `string | null` (optional). Если триггер есть — не генерировать в хэндлере. Если нет — генерировать формат `2X2-{Date.now()}-{randomInt(1000..9999)}`.

#### Задача 3: Zod-схема `lib/checkout/order-schema.ts`

Создать файл с Zod-схемой по спецификации из CHAIN-INPUT (раздел «1. Zod-схема»). Ключевые моменты:
- Переиспользовать `phoneSchema` из `lib/validation.ts` для `customer.phone`.
- `superRefine`: если `customer.isB2B === true` → `customer.company` обязателен (name + inn).
- `superRefine`: если `delivery.type === "courier"` → `delivery.address` обязателен.
- Экспортировать `orderSchema` и `OrderInput`.
- Items array: min 1, productId — `z.number().int().positive()`.

#### Задача 4: `lib/checkout/totals.ts`

Выделить чистую функцию серверного расчёта:

```ts
export function calculateTotals(params: {
  items: Array<{ price: number; quantity: number }>;
  deliveryType: "pickup" | "courier" | "cdek";
  installationRequired: boolean;
  promoDiscount: number;
}): {
  subtotal: number;
  deliveryCost: number;
  installationCost: number;
  discountAmount: number;
  total: number;
}
```

- `subtotal` = `sum(price * quantity)`.
- `deliveryCost`: pickup = 0, courier = 500, cdek = 0 (placeholder для 3.3).
- `installationCost` = 0 (placeholder).
- `discountAmount` = `min(promoDiscount, subtotal)` (скидка не может превышать subtotal).
- `total` = `subtotal + deliveryCost + installationCost - discountAmount`.
- `total` = `Math.max(0, total)`.

#### Задача 5: `app/api/orders/route.ts`

Создать POST handler по паттерну `app/api/leads/one-click/route.ts`. Структура:

```
import "server-only"
import { NextRequest, NextResponse } from "next/server"
import { createAdminClient } from "@/lib/supabase/admin"
import { isSupabaseConfigured } from "@/lib/supabase/is-configured"
import { parseBody } from "@/lib/validation"
import { rateLimit, getClientIp } from "@/lib/rate-limit"
import { orderSchema } from "@/lib/checkout/order-schema"
import { calculateTotals } from "@/lib/checkout/totals"
import type { InsertRow } from "@/lib/supabase/table-types"
```

Шаги обработки POST:
1. `rateLimit(`orders:${ip}`, 5, 60_000)` → 429.
2. `try { body = await request.json() } catch { 400 }`.
3. `parseBody(orderSchema, body)` → 400 с ошибками.
4. `calculateTotals(...)` — пересчитать на сервере (НЕ доверять клиенту).
5. `isSupabaseConfigured()` → если нет → 503.
6. `createAdminClient()` → INSERT в `orders`:
   - `type: "cart"` (**НЕ** "retail"!)
   - `status: "new"`
   - `payment_status: "pending"`
   - `source: "web"`
   - `customer_id: null` (гостевой checkout)
   - `is_b2b: input.customer.isB2B`
   - `company_name/company_inn/company_kpp/company_address` из `input.customer.company` (null если не B2B)
   - `delivery_type: input.delivery.type`
   - `delivery_address: input.delivery.address ?? null` (для courier)
   - Все CDEK-поля = null (placeholder для 3.3)
   - `installation_required: input.installation?.required ?? false`
   - `installation_address/date/notes` из `input.installation`
   - `payment_method: input.payment.method`
   - `customer_comment: input.customerComment ?? null`
   - `promo_code: input.promoCode ?? null`
   - `discount_amount: totals.discountAmount`
   - `subtotal/delivery_cost/installation_cost/total` из `calculateTotals`
   - UTM поля из `input.utm`
   - `.select("id, order_number").single()`
7. INSERT `order_items` — массив из `input.items.map(...)`:
   - `order_id` из шага 6
   - `product_id`, `variant_id`, `name`, `sku`, `price`, `quantity`, `total: price * quantity`
   - `image_url`, `attributes` (как JSON), `calc_params: null`
8. INSERT `order_status_history`:
   - `{ order_id, status: "new", comment: "Создано через сайт", changed_by: null }`
9. Вернуть `{ ok: true, orderId: data.id, orderNumber: data.order_number }`.
10. Все ошибки → 500 с `console.error`, БЕЗ stack trace в ответе.

**Жёсткие ограничения:**
- `export const runtime = "nodejs"`
- `export const dynamic = "force-dynamic"`
- НЕ `"use server"` (это route handler, не server action)
- НЕ отправлять email/webhook/Telegram
- НЕ менять `types/database.ts`, `store/cart.ts`, схему БД
- НЕ использовать `as any` / `as never`
- Handoff-отчёты в `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/`, НЕ в 2x2-shop

#### Критерии приёмки

- [ ] `pnpm -C /c/Users/pup/Desktop/2x2/2x2-shop typecheck` → 0 errors
- [ ] `pnpm -C /c/Users/pup/Desktop/2x2/2x2-shop build` → зелёный
- [ ] `lib/checkout/order-schema.ts` экспортирует `orderSchema` и `OrderInput`
- [ ] `lib/checkout/totals.ts` экспортирует `calculateTotals`
- [ ] `app/api/orders/route.ts` — POST работает (ментально: rate limit → parse → validate → calculate → insert → respond)
- [ ] RLS verdict описан в handoff (включена/выключена, service-role проходит)
- [ ] order_number verdict описан (триггер есть/нет, генерация в хэндлере если нет)
- [ ] `grep "as any\|as never"` по новым файлам → 0
- [ ] `store/cart.ts` и `types/database.ts` не изменены

#### После завершения

Написать handoff-отчёт по шаблону в `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/chain-20260415-232153-1-from-backend-developer.md`.

В handoff обязательно:
- Verdict по RLS (таблица: orders/order_items/order_status_history — RLS on/off, service-role работает да/нет)
- Verdict по order_number (триггер есть/нет)
- Список созданных файлов
- Что нужно frontend-developer (API contract: URL, method, request body shape, response shape)
- Результат `pnpm typecheck` и `pnpm build`

## 7. Контекст для следующего агента

Что обязательно прочитать перед стартом:

- `/c/Users/pup/Desktop/WORK/1clin/CLAUDE.md` — общий брифинг
- `/c/Users/pup/Desktop/WORK/1clin/agents/tasks/CHAIN-INPUT.md` — полная спецификация задачи
- `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/CHAIN-PLAN.md` — план цепочки
- Этот файл (`agents/handoffs/chain-20260415-232153-from-orchestrator.md`)
- `/c/Users/pup/Desktop/2x2/2x2-shop/app/api/leads/one-click/route.ts` — эталон API-роута
- `/c/Users/pup/Desktop/2x2/2x2-shop/lib/validation.ts` — parseBody, phoneSchema
- `/c/Users/pup/Desktop/2x2/2x2-shop/lib/rate-limit.ts` — rateLimit, getClientIp
- `/c/Users/pup/Desktop/2x2/2x2-shop/lib/supabase/admin.ts` — createAdminClient
- `/c/Users/pup/Desktop/2x2/2x2-shop/lib/supabase/table-types.ts` — InsertRow
- `/c/Users/pup/Desktop/2x2/2x2-shop/types/database.ts` — OrderType, OrderStatus, orders Row/Insert
- `/c/Users/pup/Desktop/2x2/2x2-shop/supabase/migrations/` — RLS-политики

## 8. Как продолжить (инструкция для пользователя)

> Открой новый диалог Claude Code и напиши:
> «Ты — субагент 'backend-developer' проекта «2х2». Прочитай `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/chain-20260415-232153-from-orchestrator.md` и `/c/Users/pup/Desktop/WORK/1clin/agents/tasks/CHAIN-INPUT.md`. Выполни задачи из handoff'а. Код магазина: `/c/Users/pup/Desktop/2x2/2x2-shop`. Handoff'ы пиши в `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/`.»
