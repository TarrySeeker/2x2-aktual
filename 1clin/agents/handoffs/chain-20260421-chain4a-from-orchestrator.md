# Chain 4a — Refactor: индивидуальный расчёт + банковский перевод

**Дата:** 2026-04-21
**Триггер:** клиент изменил бизнес-модель — все услуги продаются ТОЛЬКО по индивидуальному расчёту, оплата = банковский перевод. CDEK Pay больше не нужен.
**Репо:** `c:\Users\pup\Desktop\2x2\2x2-shop`
**Базовый коммит:** `13a02a2` (Chain 3, Docker + tests, 341/341 passing).

## Бизнес-требования

1. **Цены — диапазон.** Каждый товар имеет нижнюю границу `price` («от X») и опциональную верхнюю `price_to` («до Y»). Если `price_to` пуст — показывается только «от X». Ничего фиксированного.
2. **Корзина остаётся.** Пользователь набирает позиции, на чекауте оформляет одну общую заявку на расчёт.
3. **Чекаут собирает минимум:** ФИО, телефон, email, комментарий, способ получения. Реквизиты юрлица — менеджер запрашивает потом, в админке.
4. **Оплата = банковский перевод.** Никаких онлайн-платёжных шлюзов. CDEK Pay полностью выпиливается из стека (код, env, package.json, тесты).
5. **СДЭК API остаётся.** Но используется на стороне админки (расчёт доставки менеджером, создание отправления). С витринного чекаута убираем CDEK Widget + расчёт доставки на лету.
6. **Калькулятор стоимости** на витрине — оставляем как ориентир («примерная стоимость»).

## Точки приложения (по аудиту)

### БД

- `db/migrations/002_schema.sql` строки 61–66 (products): сейчас `price NUMERIC(12,2)`, `old_price`, `cost_price`, `price_from BOOLEAN`, `unit`. Нужно:
  - **DROP `price_from BOOLEAN`** — флаг больше не нужен.
  - **ADD `price_to NUMERIC(12,2) NULL`** + check `price_to IS NULL OR price_to >= price`.
  - `old_price` — оставить (старая цена для скидки маркетингового UX).
- `db/migrations/002_schema.sql` строки 295–300 (orders): убрать `payment_url`, `payment_order_number` (онлайн-платёж не делаем). `payment_method TEXT` — оставить, но допустимые значения: `bank_transfer`, `cash` (для самовывоза/курьера). `payment_status TEXT` — оставить (`pending` / `invoiced` / `paid`).
- `db/migrations/001_extensions_and_enums.sql` строка 36–40 (`order_status` enum): оставить как есть, статусы 9 шт. покрывают новый поток.
- Создать новую миграцию `005_pricing_and_payment_refactor.sql` (forward only, с краткими комментариями на русском, без destructive операций кроме `DROP COLUMN price_from`/`payment_url`/`payment_order_number`).

### Backend (CDEK Pay cleanup + API под диапазоны)

- Удалить:
  - `lib/cdek-pay/` (папка целиком)
  - `app/api/payment/create/route.ts`
  - `app/api/payment/webhook/route.ts`
  - Если папка `app/api/payment/` пустая — удалить.
- `package.json`: проверить и удалить зависимости от CDEK Pay (если есть отдельные).
- `.env.example`: удалить `CDEK_PAY_SHOP_LOGIN`, `CDEK_PAY_SECRET_KEY`, `CDEK_PAY_BASE_URL`, `CDEK_PAY_MODE`, `CDEK_PAY_WEBHOOK_IPS`. Добавить комментарий: «Оплата — банковский перевод, реквизиты в admin/settings».
- `lib/checkout/order-schema.ts:48` — из enum `payment.method` убрать `cdek_pay`. Оставить `bank_transfer` (по умолчанию) и `cash` (на случай самовывоза с оплатой наличными в офисе).
- `lib/checkout/order-schema.ts` — упростить `delivery`: убрать `tariffCode`, `pointCode`, `cost`. Оставить только `type` (`pickup` | `courier_local` | `cdek_to_be_calculated`) и `address`/`city` для последних двух.
- `app/api/orders/route.ts`: убрать вызов `calculateServerDeliveryCost` для CDEK (раз тарифа на чекауте нет — нечего считать). Стоимость доставки = NULL до согласования менеджером.
- `lib/cdek/createCdekShipment` — оставить, но вызов перенести из удалённого webhook'а в server action из админки (`features/admin/orders/createShipment`). Заглушку action можно создать в этом же шаге.
- `types/database.ts` — регенерация типов после миграции (вручную, по shape новой схемы — без обращения к Supabase).

### Frontend витрина

- `components/shop/catalog/PriceTag.tsx`: переписать рендер. Логика:
  - `pricing_mode === 'quote'` → «По запросу»
  - `price_to && price_to > price` → «от {price} до {price_to} ₽»
  - иначе → «от {price} ₽»
  - `old_price` показывать зачёркнуто, если задано (как сейчас).
- `components/shop/product/ProductInfo.tsx`, `StickyMobileBar.tsx` — убедиться, что новый PriceTag рендерится корректно. Кнопка «Купить в 1 клик» с фиксированной ценой → переименовать в **«Быстрый расчёт»** (открывает мини-форму: ФИО + телефон → создаёт single-item заявку).
- `components/shop/checkout/sections/DeliverySection.tsx`: удалить CdekWidget. Оставить radio:
  - «Самовывоз — Ханты-Мансийск, Парковая 92Б» (default)
  - «Доставка по городу» (textarea адрес + комментарий)
  - «СДЭК — менеджер рассчитает» (без виджета, без выбора ПВЗ).
- `components/shop/checkout/CdekWidget.tsx` — удалить файл.
- `components/shop/checkout/sections/PaymentSection.tsx`: оставить ОДНУ строку — «Оплата: банковский перевод. Менеджер вышлет счёт после согласования заказа». Радио убрать. Передавать `payment.method = 'bank_transfer'` дефолтом из формы.
- `CheckoutPageClient.tsx`: success-страница / редирект — текст «Заявка принята. Менеджер свяжется в течение N часов для расчёта стоимости».

### Frontend админка

- `features/admin/components/ProductDialog.tsx` (tab «Цены и склад»):
  - Заменить инпут `price` на пару `price_from` / `price_to` (label: «Цена от», «Цена до — необязательно»).
  - Удалить чекбокс «price_from» (булевый флаг).
- `features/admin/schemas/product.ts` — Zod schema:
  - `price_to: z.number().positive().nullable().optional()` + refine: `data.price_to == null || data.price_to >= data.price`.
- `features/admin/components/OrderDetailClient.tsx`:
  - Убрать любую отрисовку `payment_url`.
  - Добавить отдельный `Badge` для `payment_status` (pending/invoiced/paid) рядом с `order.status`.
  - Ниже — заглушка-блок «Реквизиты юрлица (заполнит менеджер)»: текстовое поле, сохраняется в `orders.metadata.requisites` (jsonb) — без выделенной таблицы.
- В списке товаров (admin/products) — колонку «Цена» показывать как «{price} – {price_to ?? '…'} ₽».

### Тесты

- Удалить `tests/e2e/checkout-payment.spec.ts` (CDEK Pay flow) или переписать под bank_transfer (упрощённый: создать заказ, проверить редирект на success).
- Обновить unit-тесты, использующие старое поле `price_from BOOLEAN` или вызывающие `/api/payment/*`.
- Добавить unit-тесты:
  - product Zod schema: refine на `price_to >= price`, валидный/невалидный кейсы.
  - PriceTag (компонент): три ветки рендера (quote / range / from-only).

## Структура цепочки

| Шаг | Агент | Зависимость |
|-----|-------|-------------|
| 1 | database-architect | — |
| 2 | backend-developer + frontend-developer (параллельно) | step 1 |
| 3 | code-reviewer | step 2 |
| 4 | tester | step 3 |

## Критерии приёмки Chain 4a

- `pnpm typecheck` — 0 errors
- `pnpm lint` — 0 errors (warnings допустимы pre-existing)
- `pnpm test --run` — все тесты проходят (адаптированы + новые)
- В кодовой базе нет упоминаний `cdek_pay`, `CDEK_PAY_`, `lib/cdek-pay`, `app/api/payment` (кроме git-history).
- Чекаут открывается, форма submitable, заказ создаётся со `payment_status='pending'`, `payment_method='bank_transfer'`.
- В админке цена редактируется как пара полей, диапазон сохраняется/читается.

## Что Chain 4a НЕ делает

- Не генерирует PDF-счёт (отложено: «разберёмся когда будет больше информации»).
- Не делает поля юрлица на витрине (только заглушка в админке для менеджера).
- Не трогает Caddyfile P1-фиксы — это Chain 4 (deploy).
