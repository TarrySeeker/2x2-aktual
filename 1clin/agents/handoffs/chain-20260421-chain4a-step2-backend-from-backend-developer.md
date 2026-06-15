# Chain 4a step 2 — Backend half (CDEK Pay removal + bank transfer)

**От:** backend-developer  
**Кому:** orchestrator  
**Дата:** 2026-04-21

## Что сделано

### Удалено
- `lib/cdek-pay/` (client.ts, index.ts, types.ts)
- `app/api/payment/` (create/route.ts, webhook/route.ts)
- `app/api/cdek/proxy/route.ts`
- `tests/e2e/checkout-payment.spec.ts`
- `tests/unit/cdek-pay-signature.test.ts`

### Создано
- `features/admin/orders/createShipment.ts` — server action `createShipmentAction(orderId)` с `requireAdmin`, оборачивает `createCdekShipment`, возвращает `{ ok, trackNumber } | { ok: false, error }`. Под кнопку «Создать накладную» в OrderDetailClient (Chain 5).

### Изменено
- `lib/checkout/order-schema.ts` — `payment.method`: `bank_transfer | cash` (default `bank_transfer`); `delivery.type`: `pickup | courier_local | cdek` + опциональный `address`/`city`; superRefine: courier_local требует `address`, cdek требует `city`.
- `app/api/orders/route.ts` — убран `calculateServerDeliveryCost`, `createCdekShipment`, ветка CDEK Pay. INSERT: `delivery_cost = NULL`, `payment_status = 'pending'`. Ответ `{ ok, orderId, orderNumber }`.
- `lib/checkout/totals.ts` — `DeliveryType` обновлён, авто-500₽ для курьера убран (берётся из `params.deliveryCost`).
- `app/api/health/route.ts` — снят check `cdek_pay`.
- `features/admin/api/products.ts` — `price_from` → `price_to` в INSERT/UPDATE/duplicate.
- `lib/data/catalog.ts`, `lib/data/catalog-demo.ts` — `price_from` → `price_to` (типы + сиды).
- `features/admin/schemas/product.ts` — `price_from: boolean` → `price_to: number().positive().nullable()` + refine `price_to >= price`.
- `.env.example`, `.env.local.example` — удалены `CDEK_PAY_*`, добавлен комментарий про банковский перевод.
- `tests/unit/order-schema.test.ts`, `tests/unit/order-totals.test.ts` — минимальный rename enum-значений (`courier`→`courier_local`, `cash_on_delivery`→`bank_transfer`).

## Проверки
- `pnpm typecheck`: backend чистый. Остались ошибки только во **frontend** (ProductCard, ProductInfo, RelatedProducts, StickyMobileBar, ProductDialog, CheckoutPageClient, DeliverySection, OrderSummary, PaymentSection) — параллельная зона frontend-developer.
- `pnpm lint`: **0 errors**, 20 warnings (все pre-existing).

## Что осталось

**Frontend-developer (параллельно):**
- Удалить CdekWidget с витрины checkout, переписать DeliverySection под `pickup | courier_local | cdek + city`.
- PaymentSection: `bank_transfer | cash` (без cdek_pay).
- ProductDialog/ProductCard/ProductInfo/RelatedProducts/StickyMobileBar: `price_from` → `price_to` (UI «от X до Y»).
- OrderSummary: `DeliveryType` union синхронизировать.

**Tester (step 4):**
- Адаптировать `tests/unit/order-totals.test.ts` (тест на 500₽ courier теперь не сработает, нужна явная `deliveryCost`).
- `tests/unit/admin-schemas.test.ts` — заменить `price_from` value.
- `tests/e2e/checkout-cdek.spec.ts` — переписать под новый flow (импорт CdekWidget удалить).

## Что замокано
Ничего. Все правки реальные, привязаны к фактическим файлам и миграции 005.

## Требуется от пользователя
Ничего нового — реквизиты для счёта (юр. название, ИНН, ОГРН, расчётный счёт, БИК) уже в общем USER-ACTIONS.

## Следующий агент
`frontend-developer` (если ещё не закончил параллельную ветку), затем `tester` (step 4).
