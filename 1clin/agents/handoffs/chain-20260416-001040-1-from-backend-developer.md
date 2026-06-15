# Отчёт о передаче работ

**От агента:** `backend-developer`
**Кому:** `frontend-developer`
**Дата:** 2026-04-16
**Этап проекта:** `05-cart-checkout` (Stage 3.3 + 3.4 — СДЭК Widget + CDEK Pay)

---

## 1. Что сделано

- **CDEK Pay клиент** (`lib/cdek-pay/`) — `generateSignature` (SHA256, sorted keys), `createPayment`, `verifyWebhookSignature` (timing-safe), `isCdekPayConfigured`. Все типы экспортированы.
- **Payment API routes** — `POST /api/payment/create` (rate-limit 5/60s, Zod, 503 без ENV), `POST /api/payment/webhook` (verify signature → update payment_status → trigger CDEK shipment).
- **CDEK shipment helper** — `lib/cdek/shipment.ts` с `createCdekShipment(orderId)` (variant B — direct function, не HTTP route). Идемпотентен (проверяет `cdek_order_uuid IS NOT NULL`). Пропускает pickup.
- **CDEK proxy route** — `POST|GET /api/cdek/proxy?action=offices|calculate` — для виджета СДЭК.
- **Orders route расширен** (P1-002 fix + delivery fields + requiresPayment):
  - Promo code верифицируется через БД (`promo_codes`), `input.promoDiscount` **полностью игнорируется**.
  - Server-side расчёт delivery cost через СДЭК API.
  - Новый response shape: `{ ok, orderId, orderNumber, requiresPayment }`.
  - Non-blocking CDEK shipment creation для non-payment заказов.
- **Order schema расширен** — опциональные поля `delivery.tariffCode`, `delivery.pointCode`, `delivery.pointAddress`, `delivery.cityCode`, `delivery.cost`.
- **Totals расширен** — новый параметр `deliveryCost?: number`.
- **Unit-тесты** — 7 (signature) + 6 (schema new fields) + 12 (promo validation) + 5 (totals deliveryCost) = **30 новых тестов**.
- **ENV обновлён** — `.env.example` и `.env.local` с `CDEK_PAY_BASE_URL`, `CDEK_PAY_MODE`, `NEXT_PUBLIC_YANDEX_MAPS_API_KEY`.

## 2. Артефакты (созданные/изменённые файлы)

| Файл | Статус | Что в нём |
|------|--------|-----------|
| `lib/cdek-pay/types.ts` | **NEW** | CreatePaymentInput, CreatePaymentResponse, PaymentStatus, WebhookPayload |
| `lib/cdek-pay/client.ts` | **NEW** | generateSignature, createPayment, verifyWebhookSignature, isCdekPayConfigured (`import "server-only"`) |
| `lib/cdek-pay/index.ts` | **NEW** | Re-exports |
| `lib/cdek/shipment.ts` | **NEW** | createCdekShipment(orderId) — прямая функция, `import "server-only"` |
| `lib/cdek/index.ts` | **MODIFIED** | + re-export createCdekShipment |
| `app/api/payment/create/route.ts` | **NEW** | POST, rate-limit 5/60s, Zod, 503 без ENV |
| `app/api/payment/webhook/route.ts` | **NEW** | POST, verify signature, update payment_status, trigger CDEK shipment |
| `app/api/cdek/proxy/route.ts` | **NEW** | GET/POST, action=offices\|calculate, rate-limit 60/60s |
| `app/api/orders/route.ts` | **MODIFIED** | +promo verify, +delivery fields, +requiresPayment, +CDEK shipment trigger |
| `lib/checkout/order-schema.ts` | **MODIFIED** | +tariffCode, +pointCode, +pointAddress, +cityCode, +cost |
| `lib/checkout/totals.ts` | **MODIFIED** | +deliveryCost param |
| `tests/unit/setup.ts` | **MODIFIED** | +server-only mock |
| `tests/unit/cdek-pay-signature.test.ts` | **NEW** | 7 тестов: deterministic, known input, alphabetical sort, verify valid/invalid, empty secret, different secrets |
| `tests/unit/order-schema.test.ts` | **MODIFIED** | +6 тестов: cdek fields, negative tariffCode/cityCode, cost validation |
| `tests/unit/promo-validation.test.ts` | **NEW** | 12 тестов: percent/fixed, expired, future, inactive, max_uses, min_order, max_discount, cap at subtotal |
| `tests/unit/order-totals.test.ts` | **MODIFIED** | +5 тестов: explicit deliveryCost, override courier default, free delivery, promo+delivery, never negative |
| `.env.example` | **MODIFIED** | +CDEK_PAY_BASE_URL, +CDEK_PAY_MODE, +NEXT_PUBLIC_YANDEX_MAPS_API_KEY |
| `.env.local` | **MODIFIED** | +CDEK_PAY_BASE_URL, +CDEK_PAY_MODE, +NEXT_PUBLIC_YANDEX_MAPS_API_KEY |

## 3. Ключевые решения

- **D-107:** CDEK shipment как direct function (`lib/cdek/shipment.ts`), не HTTP route (вариант B). Причина: проще, тестируемее, без overhead. Webhook и orders route вызывают напрямую.

- **D-108:** CDEK Pay подпись — `Object.keys(params).sort()` → конкатенация `String(v)` → `+ secretKey` → SHA256 hex. Алфавитная сортировка — стандартный паттерн, может потребовать уточнения при реальных ключах.

- **D-109:** `input.promoDiscount` полностью игнорируется сервером. Вся валидация промокода через SELECT из `promo_codes` с проверкой is_active, valid_from/to, max_uses, min_order_amount, max_discount_amount.

- **D-110:** Все новые routes возвращают 503 при отсутствии ENV (graceful degradation для dev).

## 4. Проблемы и риски

- ⚠️ **Signature algorithm не верифицирован** с реальными ключами CDEK Pay. Документация описывает только «конкатенация параметров по правилам». Алфавитная сортировка — предположение. Нужно проверить при получении тестовых ключей.
- ⚠️ **Promo increment race condition** — при параллельных заказах с одним промокодом, `used_count` может быть неточным (read-then-update вместо atomic increment). Для текущего объёма (~5 заказов/день) это некритично. Для fix нужен RPC `increment_promo_used_count` в БД.
- ⚠️ **Package weight placeholder** — CDEK shipment отправляет `weight: 1000` (1 кг) для всех товаров. Реальные веса появятся после добавления product_dimensions в каталог.
- ⚠️ **TypeScript compilation** — не удалось запустить `pnpm typecheck` из-за ограничений sandbox. Пользователь должен проверить вручную.

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

- [ ] Запустить `pnpm typecheck` и `pnpm test` в `c:/Users/pup/Desktop/2x2/2x2-shop/` для проверки 0 TS errors
- [ ] Получить тестовые ключи CDEK Pay: `CDEK_PAY_SHOP_LOGIN` + `CDEK_PAY_SECRET_KEY` → прописать в `.env.local`
- [ ] Получить Yandex Maps API Key → прописать `NEXT_PUBLIC_YANDEX_MAPS_API_KEY` в `.env.local`
- [ ] Верифицировать алгоритм подписи CDEK Pay с реальной документацией (если есть полная спецификация)

## 6. Задачи для следующего агента

### frontend-developer — полный чеклист

**Папка с кодом:** `c:/Users/pup/Desktop/2x2/2x2-shop`

**ПЕРЕД НАЧАЛОМ РАБОТЫ прочитай:**
1. `CLAUDE.md` — общий брифинг
2. `agents/handoffs/CHAIN-PLAN.md` — общий план цепочки
3. `agents/handoffs/chain-20260416-001040-from-orchestrator.md` — исходный handoff (детальные описания frontend-задач)
4. `agents/handoffs/chain-20260416-001040-1-from-backend-developer.md` — ЭТОТ ФАЙЛ
5. `cdek-reference.md` — документация СДЭК Widget, раздел 3
6. Существующие файлы: `components/shop/checkout/`, `lib/analytics.ts`, `store/cart.ts`

---

### Задача 1: Создать `components/shop/checkout/CdekWidget.tsx` (`'use client'`)

**Props:**
```ts
interface CdekWidgetProps {
  onSelect: (data: {
    tariffCode: number;
    pointCode?: string;
    pointAddress?: string;
    deliverySum: number;
    cityCode: number;
  }) => void;
  goods: Array<{ width: number; height: number; length: number; weight: number }>;
}
```

**Реализация:**
- Подключить скрипт виджета через `next/script` (`strategy="afterInteractive"`, src = `https://cdn.jsdelivr.net/npm/@cdek-it/widget@3`).
- Container: `<div id="cdek-map-{uniqueId}" style={{ height: 500 }} />`.
- Кнопка «Выбрать пункт выдачи» для открытия popup.
- В `useEffect` после загрузки скрипта:
  ```ts
  new window.CDEKWidget({
    apiKey: process.env.NEXT_PUBLIC_YANDEX_MAPS_API_KEY,
    root: containerId,
    servicePath: '/api/cdek/proxy',
    from: { country_code: 'RU', code: Number(process.env.NEXT_PUBLIC_CDEK_FROM_CODE || '1104') },
    defaultLocation: 'Ханты-Мансийск',
    canChoose: true,
    popup: true,
    lang: 'rus',
    currency: 'RUB',
    goods: props.goods,
    tariffs: { office: [234, 136], door: [233, 137] },
    onChoose: (mode, tariff, address) => {
      props.onSelect({
        tariffCode: tariff.tariff_code,
        pointCode: mode === 'office' ? address.code : undefined,
        pointAddress: address.address || address.name,
        deliverySum: tariff.delivery_sum,
        cityCode: address.city_code,
      });
    },
  });
  ```
- **Fallback:** если `NEXT_PUBLIC_YANDEX_MAPS_API_KEY` пустой → плашка «Выбор ПВЗ на карте временно недоступен. Менеджер подберёт ПВЗ и свяжется с вами после оформления заказа.» + вызвать `onSelect({ tariffCode: 136, deliverySum: 0, cityCode: 0 })` с заглушкой.
- Трекинг: `trackEvent(EVENTS.cdek_widget_open)` при открытии, `trackEvent(EVENTS.cdek_select_pvz, { tariff, deliverySum })` при выборе.

**ВАЖНО:**
- `/api/cdek/proxy` УЖЕ СОЗДАН — принимает `?action=offices` и `?action=calculate`.
- `NEXT_PUBLIC_CDEK_FROM_CODE` нужно добавить в `.env.local` (=`1104`).
- TypeScript: добавить `declare global { interface Window { CDEKWidget: ... } }` или отдельный `types/cdek-widget.d.ts`.

**Критерий приёмки:** Виджет открывается в popup, выбор ПВЗ заполняет form fields.

---

### Задача 2: Обновить `components/shop/checkout/sections/DeliverySection.tsx`

- Radio «СДЭК» больше **НЕ disabled** (убрать `disabled`, убрать хинт «Доступно после 3.3»).
- При выборе «СДЭК» → рендерить `<CdekWidget />`.
- `handleCdekSelect` → `setValue('delivery.tariffCode', ...)`, `setValue('delivery.pointCode', ...)`, `setValue('delivery.pointAddress', ...)`, `setValue('delivery.cityCode', ...)`.
- Хранить `cdekDeliveryCost` в local state и передавать наверх (через props/callback или context).
- Валидация: если `delivery.type === 'cdek'` и `tariffCode` пуст → показать ошибку.

**Критерий приёмки:** Радио СДЭК работает, виджет открывается, выбор заполняет form.

---

### Задача 3: Обновить `components/shop/checkout/sections/PaymentSection.tsx`

- CDEK Pay radio больше **НЕ disabled** (убрать `disabled`, убрать хинт «Доступно после 3.4»).

**Критерий приёмки:** Все 3 метода оплаты доступны.

---

### Задача 4: Обновить `components/shop/checkout/sections/OrderSummary.tsx` (P1-001 fix)

- Добавить строку **«Доставка: {formatRub(deliveryCost)}»** (или «Бесплатно» если 0) ПЕРЕД строкой «Итого».
- Если `delivery.type === 'cdek'` и ПВЗ ещё не выбран → «Доставка: рассчитается после выбора ПВЗ».
- `deliveryCost` приходит как prop (новый).
- `total` пересчитать через `calculateTotals` с `deliveryCost`.

**Критерий приёмки:** Строка доставки видна в summary, итого включает доставку.

---

### Задача 5: Обновить `components/shop/checkout/CheckoutPageClient.tsx`

- Добавить local state `cdekDeliveryCost` (number).
- Watch `form.watch('delivery.type')` → при смене типа обнулять `cdekDeliveryCost`.
- Передавать `deliveryCost` в `<OrderSummary />`.

**Submit handler — НОВЫЙ flow:**
```ts
const res = await fetch('/api/orders', { method: 'POST', body: JSON.stringify(values) });
const { ok, orderId, orderNumber, requiresPayment } = await res.json();
if (!ok) { toast.error(...); trackEvent(EVENTS.order_error); return; }
trackEvent(EVENTS.order_created, { orderNumber });

if (requiresPayment) {
  trackEvent(EVENTS.payment_create, { orderNumber });
  const payRes = await fetch('/api/payment/create', {
    method: 'POST',
    body: JSON.stringify({ orderId, email: values.customer.email || '' })
  });
  const payData = await payRes.json();
  if (payData.payment_url) {
    trackEvent(EVENTS.payment_redirect, { orderNumber });
    window.location.href = payData.payment_url;  // НЕ router.push — внешний URL
    return;
  }
  toast.error('Не удалось создать платёж. Попробуйте другой способ оплаты.');
  return;
}

clearCart();
router.push(`/checkout/success?order=${orderNumber}`);
```

**ВАЖНО:** при `requiresPayment` НЕ вызывать `clearCart()` до подтверждения оплаты — корзина чистится на `/checkout/success`.

**Критерий приёмки:** cdek_pay → redirect на payment_url; cash/invoice → clearCart + redirect.

---

### Задача 6: Обновить `app/checkout/success/page.tsx`

- Серверный компонент читает `order_number` из searchParams, делает SELECT по `order_number` через service-role для получения `payment_status`.
- Клиентский island вызывает `clearCart()` + `trackEvent(EVENTS.purchase_complete, { orderNumber })`.
- Текст статуса: `payment_status === 'paid'` → «Оплата прошла, заказ передан в обработку.» Иначе → «Заказ принят, менеджер свяжется.»

**Критерий приёмки:** Страница показывает статус из БД, корзина очищается.

---

### Задача 7: Добавить EVENTS в `lib/analytics.ts`

Добавить 5 новых событий:
- `cdek_widget_open`
- `cdek_select_pvz`
- `payment_create`
- `payment_redirect`
- `purchase_complete`

Обновить тесты в `tests/unit/analytics.test.ts` (если существуют).

**Критерий приёмки:** Все 5 событий экспортированы и трекаются.

---

### Что НЕ менять:
- `store/cart.ts` — **строго не трогать**
- `lib/checkout/totals.ts` — уже расширен (deliveryCost), не менять
- `lib/checkout/order-schema.ts` — уже расширен (delivery fields), не менять
- `lib/cdek/*` — не трогать (кроме возможного добавления `NEXT_PUBLIC_CDEK_FROM_CODE` в env)
- `/api/cdek/{webhook, calculate, pvz, cities}` — не трогать
- `/api/orders` — не трогать
- `/api/payment/*` — не трогать

---

### API контракты (для frontend)

**POST /api/orders** — Request body:
```ts
interface OrderInput {
  customer: { name, phone, email?, isB2B, company? };
  delivery: {
    type: 'pickup' | 'courier' | 'cdek';
    address?: string;
    tariffCode?: number;    // NEW
    pointCode?: string;     // NEW
    pointAddress?: string;  // NEW
    cityCode?: number;      // NEW
    cost?: number;          // NEW (игнорируется сервером, пересчитывается)
  };
  installation?: { required, address?, date?, notes? };
  payment: { method: 'cash_on_delivery' | 'invoice' | 'cdek_pay' };
  promoCode?: string;
  promoDiscount?: number;   // ИГНОРИРУЕТСЯ СЕРВЕРОМ
  customerComment?: string;
  items: Array<{ productId, variantId?, name, sku?, price, quantity, imageUrl?, attributes? }>;
  utm?: { source?, medium?, campaign? };
}
```

**POST /api/orders** — Response:
```ts
{ ok: true; orderId: number; orderNumber: string; requiresPayment: boolean }
// requiresPayment = true when payment.method === 'cdek_pay'
```

**POST /api/payment/create** — Request:
```ts
{ orderId: number; email: string; returnUrl?: string }
```

**POST /api/payment/create** — Response:
```ts
{ ok: true; payment_url: string; order_number: string }
```

**GET/POST /api/cdek/proxy** — Query params:
```
?action=offices&city_code=44        → Array<CdekDeliveryPoint>
?action=calculate&city_code=44&tariff_code=136&weight=1000 → CdekCalculateResponse | CdekTariffListResponse
```

---

### ENV для frontend

Добавить в `.env.local`:
```
NEXT_PUBLIC_CDEK_FROM_CODE=1104
```

Уже есть (пустые, для fallback):
```
NEXT_PUBLIC_YANDEX_MAPS_API_KEY=
```

## 7. Контекст для следующего агента

Что обязательно прочитать перед стартом:
- `CLAUDE.md` — общий брифинг
- `cdek-reference.md` — раздел 3 (СДЭК Widget) и раздел 4 (интеграция с Next.js)
- `agents/handoffs/CHAIN-PLAN.md` — общий план цепочки
- `agents/handoffs/chain-20260416-001040-from-orchestrator.md` — исходный handoff с детальными описаниями frontend-задач
- Этот файл
- Существующие файлы: `components/shop/checkout/`, `lib/analytics.ts`, `app/checkout/success/page.tsx`

Ключевые файлы, которые были изменены backend'ом и которые frontend **НЕ должен трогать**:
- `lib/checkout/order-schema.ts` — расширен, новые delivery поля уже в Zod schema
- `lib/checkout/totals.ts` — расширен, `deliveryCost` параметр уже добавлен
- `app/api/orders/route.ts` — полностью переписан, новый response shape
- `app/api/payment/create/route.ts` — новый
- `app/api/payment/webhook/route.ts` — новый
- `app/api/cdek/proxy/route.ts` — новый

## 8. Как продолжить (инструкция для пользователя)

> **СНАЧАЛА** запустите в `c:/Users/pup/Desktop/2x2/2x2-shop/`:
> ```bash
> pnpm typecheck
> pnpm test
> ```
> Если 0 errors — продолжайте к frontend-developer.
>
> Открой новый диалог Claude Code и напиши:
> «Ты — субагент frontend-developer проекта 2х2. Прочитай `/c/Users/pup/Desktop/WORK/1clin/.claude/agents/frontend-developer.md` и `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/chain-20260416-001040-1-from-backend-developer.md`, выполни задачи из handoff'а. Папка с кодом: `/c/Users/pup/Desktop/2x2/2x2-shop`. В конце напиши handoff для tester по шаблону `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/TEMPLATE.md`.»
