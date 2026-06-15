# Отчёт о передаче работ

**От агента:** `orchestrator`
**Кому:** `backend-developer`
**Дата:** 2026-04-16
**Этап проекта:** `03-cart-checkout` (Stage 3.3 + 3.4 — СДЭК Widget + CDEK Pay)

---

## 1. Что сделано

Orchestrator составил план, см. `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/CHAIN-PLAN.md`.

- Проанализирована задача из CHAIN-INPUT.md (Stage 3.3+3.4)
- Определена цепочка: backend-developer → frontend-developer → tester → code-reviewer
- Baseline: commit `afdb470`, 0 TS errors, 80 tests, build green

## 2. Артефакты (созданные/изменённые файлы)

| Файл | Что в нём |
|------|-----------|
| `agents/handoffs/CHAIN-PLAN.md` | План цепочки Stage 3.3+3.4 |
| `agents/handoffs/chain-20260416-001040-order.txt` | Порядок агентов |
| `agents/handoffs/chain-20260416-001040-from-orchestrator.md` | Этот файл — handoff backend-developer'у |

## 3. Ключевые решения

- **Решение:** Объединить 3.3 (СДЭК widget) и 3.4 (CDEK Pay) в один этап.
  **Почему:** Они тесно связаны — submit flow в checkout ветвится по payment_method, cdek order создаётся из webhook. Разделение удвоило бы количество handoff'ов без выигрыша.

- **Решение:** Backend идёт первым, frontend вторым.
  **Почему:** Frontend зависит от контрактов API (response shape /api/orders, /api/payment/create, CdekWidget servicePath). Backend должен зафиксировать контракты.

## 4. Проблемы и риски

- ⚠️ ENV для CDEK Pay пустые — все routes должны graceful 503
- ⚠️ NEXT_PUBLIC_YANDEX_MAPS_API_KEY пустой — виджет покажет fallback
- ⚠️ Документация CDEK Pay по формированию подписи — backend должен сверить с `cdek-reference.md`

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

Ничего не блокирует разработку. Всё работает на моках/тестовой среде.

## 6. Задачи для следующего агента

### backend-developer — полный чеклист задач

**Папка с кодом:** `/c/Users/pup/Desktop/2x2/2x2-shop`

**ПЕРЕД НАЧАЛОМ РАБОТЫ:**
1. Прочитай `CLAUDE.md` — общий брифинг
2. Прочитай `05-cart-checkout.md` (если есть в `/c/Users/pup/Desktop/WORK/1clin/`) — задача этапа
3. Прочитай `/c/Users/pup/Desktop/WORK/1clin/cdek-reference.md` — документация СДЭК API и CDEK Pay, **особенно раздел «Формирование подписи»**
4. Прочитай существующие файлы в коде: `lib/cdek/client.ts`, `lib/cdek/types.ts`, `app/api/cdek/webhook/route.ts`, `app/api/orders/route.ts`, `lib/checkout/order-schema.ts`, `lib/checkout/totals.ts`, `lib/rate-limit.ts`, `lib/supabase/admin.ts`, `lib/supabase/is-configured.ts`

---

### Задача 1: Создать `lib/cdek-pay/client.ts` (`import "server-only"`)

Экспортировать:
- `generateSignature(params: Record<string, string | number>, secretKey: string): string` — конкатенация значений в фиксированном порядке (см. док CDEK Pay в `cdek-reference.md`, раздел «Формирование подписи») + `secret_key`, потом `createHash('sha256').update(str).digest('hex')`.
- `createPayment(input: CreatePaymentInput): Promise<{ payment_url: string; order_number: string }>` — POST на `{CDEK_PAY_BASE_URL}/{test_merchant_api|merchant_api}/payment_orders`. Выбор пути зависит от `CDEK_PAY_MODE` (test|prod).
- `verifyWebhookSignature(body: Record<string, unknown>, signature: string): boolean` — пересчитать подпись для payload'а и сравнить **timing-safe** через `crypto.timingSafeEqual`. НЕ через `===`.
- `isCdekPayConfigured(): boolean` — true если `CDEK_PAY_SHOP_LOGIN` и `CDEK_PAY_SECRET_KEY` оба непустые.

### Задача 2: Создать `lib/cdek-pay/types.ts`

Экспортировать типы:
- `CreatePaymentInput` — `{ order_number: string, email: string, amount: number, goods: Array<{name: string, price: number, quantity: number}>, success_url: string, fail_url: string }`
- `CreatePaymentResponse` — `{ payment_url: string, order_number: string }`
- `PaymentStatus` — `'pending' | 'paid' | 'failed' | 'expired'`
- `WebhookPayload` — структура тела webhook'а от CDEK Pay (сверить с `cdek-reference.md`)

### Задача 3: Создать `app/api/payment/create/route.ts` (POST)

- `import "server-only"` на первой строке
- Rate-limit: 5 req/60s/IP (паттерн из `lib/rate-limit.ts`)
- Zod schema: `{ orderId: number, email: string, returnUrl?: string }`
- Проверка `isCdekPayConfigured()` → 503 если false
- Проверка `isSupabaseConfigured()` → 503 если false
- Читает `orders` row по `orderId` через service-role (`createAdminClient()`)
- Проверяет `order.payment_method === 'cdek_pay'` и `payment_status === 'pending'`
- Вызывает `createPayment` с:
  - `amount = order.total`
  - `goods` из `order_items` (join query)
  - `success_url = ${process.env.NEXT_PUBLIC_SITE_URL || 'http://localhost:3000'}/checkout/success?order=${order.order_number}`
  - `fail_url = ${process.env.NEXT_PUBLIC_SITE_URL || 'http://localhost:3000'}/checkout?error=payment`
- UPDATE `orders` SET `payment_url`, `payment_order_number`
- Возвращает `{ ok: true, payment_url, order_number }`

### Задача 4: Создать `app/api/payment/webhook/route.ts` (POST)

- `import "server-only"` на первой строке
- Читает raw body для verify signature
- **Проверяет подпись** через `verifyWebhookSignature`. Не совпадает → 401
- Парсит payload, находит `orders` по `payment_order_number`
- UPDATE `orders` SET `payment_status` (paid/failed/expired)
- INSERT в `order_status_history` событие оплаты
- **Если `payment_status = 'paid'` и `cdek_order_uuid IS NULL`** → вызывает helper `createCdekShipment(orderId)` (п.5)
- Возвращает 200 OK в любом валидном случае (чтобы CDEK Pay не ретраил)
- БЕЗ rate-limit (webhook), НО с verify signature

### Задача 5: Создать `app/api/cdek/order/route.ts` (POST)

- `import "server-only"` на первой строке
- Служебный эндпоинт — защита: принимает `{ orderId: number }` и вызывается ТОЛЬКО из серверного кода (webhook/orders route) через внутренний fetch ИЛИ через direct function call. **Реши какой подход лучше и задокументируй в handoff.** Варианты:
  - (A) Отдельный route с `INTERNAL_API_SECRET` в header
  - (B) Выделенная функция `createCdekShipment(orderId)` в `lib/cdek/shipment.ts`, вызываемая напрямую из webhook и orders route (без HTTP)
  - Вариант (B) предпочтительнее — меньше overhead, проще тестировать
- Проверка `isCdekConfigured()` → 503 если false
- Читает `orders` + `order_items` по `orderId`
- Для `delivery_type === 'pickup'` — НЕ создавать СДЭК-заказ, return 200
- Собирает тело для `POST /orders` СДЭК API (`cdekFetch`):
  - `type: 1`, `number: order_number`, `tariff_code` из БД
  - `delivery_point` (если ПВЗ) ИЛИ `to_location` (если курьер)
  - `sender`: хардкод «2х2», Ханты-Мансийск
  - `recipient`: customer_name, phone из orders
  - `packages`: 1 package с weight = placeholder (1000г), dims placeholder
  - `items`: из order_items (name, ware_key=sku, cost=price, amount=quantity, weight=1000)
- UPDATE `orders` SET `cdek_order_uuid`, `cdek_order_number`, `cdek_tracking_url` (construct: `https://cdek.ru/track?number=${cdek_order_number}`)
- **Идемпотентность:** если `cdek_order_uuid IS NOT NULL` → сразу return (не создавать повторно)

### Задача 6: Обновить `app/api/orders/route.ts`

**P1-002 fix (CRITICAL):**
- Если `input.promoCode` не пуст → SELECT из `promo_codes` WHERE `code = input.promoCode AND is_active = true AND (valid_from IS NULL OR valid_from <= now()) AND (valid_to IS NULL OR valid_to >= now())`
- Если найден → рассчитать скидку сервер-сайд по `type` (percent/fixed) + `value` + `min_order_amount` + `max_discount_amount` + `max_uses > used_count`
- Если не найден / не активен / не подходит → `promoDiscount = 0`, `promo_code_id = null`
- **ПОЛНОСТЬЮ ИГНОРИРОВАТЬ** `input.promoDiscount` — это клиентские данные, им нельзя доверять

**Расширение delivery fields:**
- Расширить Zod schema (`lib/checkout/order-schema.ts`): добавить опциональные поля:
  - `delivery.tariffCode?: number`
  - `delivery.pointCode?: string`
  - `delivery.pointAddress?: string`
  - `delivery.cityCode?: number`
  - `delivery.cost?: number` (будет пересчитан на сервере — **клиентское значение игнорируется**)

**Server-side delivery cost:**
- Если `type === 'cdek'` и `tariffCode + pointCode/cityCode` есть → вызвать `cdekFetch` напрямую на `/calculator/tariff`, получить `delivery_sum`
- Если `type === 'pickup'` → 0
- Если `type === 'courier'` → 500 (stub)

**Запись в orders:**
- `delivery_tariff_code`, `delivery_point_code`, `delivery_point_address`, `delivery_cost`, `payment_method`, `payment_status = 'pending'`

**Response shape change:**
- Теперь возвращает `{ ok: true, orderId: number, orderNumber: string, requiresPayment: boolean }`
- `requiresPayment = (payment_method === 'cdek_pay')`

**Post-create logic:**
- Если `requiresPayment === false` → сервер вызывает `createCdekShipment(orderId)` (для pickup — skip)
- Ошибки этого вызова **НЕ** блокируют создание заказа (логирование + запись в `order_status_history`)

### Задача 7: Расширить `lib/checkout/totals.ts`

- Добавить опциональный параметр `deliveryCost?: number` в `calculateTotals`
- `total = subtotal - promoDiscount + (deliveryCost ?? 0)`
- НЕ менять существующую логику, только расширить сигнатуру

### Задача 8: Unit-тесты (`tests/unit/`)

- `cdek-pay-signature.test.ts` — 4+ теста:
  - Генерация подписи с фиксированными input → ожидаемый SHA256
  - Verify валидной подписи → true
  - Verify невалидной подписи → false
  - Пустой secret → корректная обработка
- `order-schema.test.ts` — ДОБАВИТЬ тесты для новых полей delivery (tariffCode, pointCode, pointAddress)
- `promo-validation.test.ts` — mock `promo_codes`:
  - Активный percent промокод
  - Активный fixed промокод
  - Expired промокод (valid_to в прошлом)
  - Inactive промокод (is_active = false)
  - Превышен max_uses
  - min_order_amount не достигнут

### Задача 9: Handoff

В handoff обязательно включить:
1. Список всех созданных/изменённых файлов
2. Какие ENV читает каждый route и что возвращается при их отсутствии
3. Точный алгоритм `generateSignature` (параметры, порядок, separator) — со ссылкой на `cdek-reference.md`
4. Решение по защите `/api/cdek/order` (вариант A или B, с обоснованием)
5. Response shapes всех новых/изменённых API endpoints (TypeScript types)
6. Известные ограничения / P1 / P2

---

### Критерии приёмки (DoD для backend-developer)

| # | Критерий |
|---|----------|
| 1 | `pnpm typecheck` → 0 errors |
| 2 | `pnpm test` → все существующие 80 + новые 10+ тестов проходят |
| 3 | `pnpm build` → green |
| 4 | 0 `as any` / `as never` в новых файлах |
| 5 | `lib/cdek-pay/client.ts` экспортирует 4 функции |
| 6 | `/api/payment/create` — POST, rate-limit, Zod, 503 без ENV |
| 7 | `/api/payment/webhook` — verify signature, update payment_status, trigger cdek order |
| 8 | `/api/cdek/order` или `lib/cdek/shipment.ts` — создаёт заказ в СДЭК, идемпотентен |
| 9 | `/api/orders` — promo verify через БД, delivery fields, requiresPayment |
| 10 | `store/cart.ts` — НЕ изменён |
| 11 | `import "server-only"` на каждом новом route.ts |

---

### Следующий агент после тебя: `frontend-developer`

Ему нужны от тебя:
- Контракт `/api/orders` response: `{ ok, orderId, orderNumber, requiresPayment }`
- Контракт `/api/payment/create` response: `{ ok, payment_url, order_number }`
- Решение по proxy: нужен ли `/api/cdek/proxy` для виджета или существующие routes подходят
- Расширенная Zod schema из `lib/checkout/order-schema.ts`
- Расширенный `calculateTotals` из `lib/checkout/totals.ts`

## 7. Контекст для следующего агента

Что обязательно прочитать перед стартом:

- `CLAUDE.md` — общий брифинг (`/c/Users/pup/Desktop/WORK/1clin/CLAUDE.md`)
- `05-cart-checkout.md` — задача этапа (`/c/Users/pup/Desktop/WORK/1clin/05-cart-checkout.md`)
- `cdek-reference.md` — документация СДЭК API и CDEK Pay (`/c/Users/pup/Desktop/WORK/1clin/cdek-reference.md`)
- Этот файл (`agents/handoffs/chain-20260416-001040-from-orchestrator.md`)
- Существующий код: `lib/cdek/`, `lib/checkout/`, `app/api/orders/`, `app/api/cdek/`
- Решения: `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/DECISIONS.md` (D-098..D-103 особенно)

## 8. Как продолжить (инструкция для пользователя)

> Открой новый диалог Claude Code и напиши:
> «Ты — субагент backend-developer проекта 2х2. Прочитай `/c/Users/pup/Desktop/WORK/1clin/.claude/agents/backend-developer.md` и `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/chain-20260416-001040-from-orchestrator.md`, выполни задачи из handoff'а. Папка с кодом: `/c/Users/pup/Desktop/2x2/2x2-shop`. В конце напиши handoff для frontend-developer по шаблону `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/TEMPLATE.md`.»
