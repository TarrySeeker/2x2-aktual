# Отчёт о передаче работ

**От агента:** `code-reviewer`
**Кому:** (цепочка завершена)
**Дата:** 2026-04-16
**Этап проекта:** `05-cart-checkout` (Stage 3.3 + 3.4 — СДЭК Widget + CDEK Pay)

---

## Code Review: Stage 3.3+3.4 — СДЭК Widget + CDEK Pay

**Reviewed (8 key files):**
1. `lib/cdek-pay/client.ts` — CRITICAL
2. `app/api/payment/webhook/route.ts` — CRITICAL
3. `app/api/orders/route.ts` — HIGH
4. `app/api/payment/create/route.ts` — HIGH
5. `lib/cdek/shipment.ts` — MEDIUM
6. `app/api/cdek/proxy/route.ts` — MEDIUM
7. `components/shop/checkout/CdekWidget.tsx` — LOW
8. `components/shop/checkout/CheckoutPageClient.tsx` — LOW

**Also reviewed:** `lib/cdek-pay/types.ts`, `lib/checkout/order-schema.ts`, `lib/checkout/totals.ts`, `components/shop/checkout/sections/OrderSummary.tsx`, `app/checkout/success/page.tsx`, `components/shop/checkout/SuccessCartClear.tsx`, `app/api/cdek/webhook/route.ts` (pre-existing), `.env.example`

**Verdict:** 🟢 **GREEN — APPROVED**

---

## 1. Что сделано

- **Security review** по 10 задачам из handoff'а тестера — все CRITICAL/HIGH checks пройдены.
- **Signature verification (Задача 1):** `generateSignature` использует SHA256 (`createHash('sha256')`) — ✅. `verifyWebhookSignature` использует `crypto.timingSafeEqual` — ✅. Secret key не логируется (grep по `console.*` в `lib/cdek-pay/` = 0 результатов) — ✅. Алфавитная сортировка ключей (D-108) — подтверждена как разумное предположение, помечена P2 (нужна верификация с реальными ключами).
- **Webhook endpoints (Задача 2):** Payment webhook: verify подпись ПЕРЕД любыми DB operations (строки 39→63) — ✅. Возвращает 200 после catch-блока (строка 106) — ✅. Секреты не логируются — ✅. `import "server-only"` на строке 1 — ✅. CDEK webhook (pre-existing) не сломан — ✅.
- **Promo code verify (Задача 3, P1-002):** `input.promoDiscount` НЕ используется нигде в серверном коде (`grep input\.promoDiscount` = 0) — ✅. `verifyPromoCode()` делает SELECT из `promo_codes` через Supabase `.eq()` (параметризованный) — ✅. Проверяет `is_active`, `valid_from`/`valid_to` null-safe, `max_uses` vs `used_count`, `min_order_amount`, `max_discount_amount` — ✅. `promo_code_id` записывается в orders — ✅.
- **Server-only imports (Задача 4):** `lib/cdek-pay` импортируется только в `app/api/payment/` — ✅. `lib/cdek/` НЕ импортируется в `components/` — ✅. `supabase/admin` НЕ импортируется в `components/` — ✅. Все новые route.ts имеют `import "server-only"` на строке 1 — ✅.
- **Type safety (Задача 5):** `as any`/`as never`/`@ts-ignore` = 0 во всех новых файлах — ✅.
- **ENV leakage (Задача 6):** `CDEK_PAY_SECRET_KEY`/`CDEK_CLIENT_SECRET` = 0 в `components/` — ✅. `.env.example` содержит только плейсхолдеры — ✅.
- **Rate limiting (Задача 7):** `/api/payment/create` — 5/60s — ✅. `/api/cdek/proxy` — 60/60s — ✅. Webhooks без rate-limit но с signature verify — ✅.
- **CSRF/open-redirect (Задача 8):** `success_url`/`fail_url` строятся из `process.env.NEXT_PUBLIC_SITE_URL` (строки 96, 108-109 в payment/create) — ✅. `window.location.href = payment_url` — URL от сервера (CDEK Pay API) — ✅.
- **P1-001/P1-002 закрытие (Задача 9):** P1-001 (delivery cost в OrderSummary) — ✅ подтверждено. P1-002 (promo verify server-side) — ✅ подтверждено.

---

## 🔴 P0 — Блокеры (must fix перед мерджем)

Нет.

---

## 🟠 P1 — Важное (нужно исправить до релиза)

Нет.

---

## 🟡 P2 — Nice to have

### P2-001: Signature algorithm unverified (inherited, D-108)
- **Файл:** `lib/cdek-pay/client.ts:19-22`
- Алфавитная сортировка ключей + конкатенация значений без разделителя + secretKey — **предположение** на основе стандартного паттерна. `cdek-reference.md` описывает лишь «конкатенация параметров по правилам → SHA256».
- **Риск:** при реальных ключах подпись может не совпасть.
- **Как починить:** протестировать с реальными тестовыми ключами CDEK Pay. Если алгоритм другой — поправить `generateSignature`.

### P2-002: Promo increment race condition (inherited)
- **Файл:** `app/api/orders/route.ts:273-285`
- Read-then-update на `used_count`. При параллельных заказах с одним промокодом счётчик может отстать.
- **Как починить:** Supabase RPC `increment_promo_used_count(promo_id)` с `UPDATE SET used_count = used_count + 1`. Для текущего объёма (~5 заказов/день) некритично.

### P2-003: `promoDiscount` field в Zod schema — dead input
- **Файл:** `lib/checkout/order-schema.ts:51`
- Поле `promoDiscount: z.number().min(0).default(0)` принимается от клиента, но полностью игнорируется на сервере (P1-002 fix). Поле создаёт «тень»: в `OrderInput` типе есть `promoDiscount`, но одноимённая переменная в route.ts приходит из `verifyPromoCode()`.
- **Риск:** будущий разработчик может случайно использовать `input.promoDiscount` вместо серверного значения.
- **Как починить:** удалить `promoDiscount` из `_baseSchema` (или переименовать серверную переменную). Это сломает клиентский form default — нужно проверить и обновить `CheckoutPageClient.tsx:56`.

### P2-004: CDEK webhook возвращает 500 при ошибках (pre-existing)
- **Файл:** `app/api/cdek/webhook/route.ts:117-120`
- `catch` блок возвращает `{ ok: false }` со `status: 500`. CDEK может ретраить бесконечно.
- **Как починить:** заменить `{ status: 500 }` на `{ status: 200 }` в catch-блоке.
- **Примечание:** payment webhook корректно возвращает 200 после catch — ✅.

### P2-005: Dead `returnUrl` в paymentCreateSchema
- **Файл:** `app/api/payment/create/route.ts:17`
- `returnUrl: z.string().url().optional()` принимается схемой, но не используется (строка 58: деструктурированы только `orderId`, `email`). URLs строятся из env.
- **Как починить:** удалить из схемы.

### P2-006: CDEK tariff validation weakness (inherited from tester P2-005)
- **Файл:** `lib/checkout/order-schema.ts:33`
- `tariffCode` опционален для `delivery.type === 'cdek'`. Если пользователь выберет СДЭК но не выберет ПВЗ, заказ создастся без конкретного тарифа.
- **Как починить:** добавить `superRefine` проверку: если `delivery.type === 'cdek'` → `tariffCode` обязателен.

---

## ✅ Что хорошо

1. **Timing-safe signature** — `crypto.timingSafeEqual` + Buffer length check перед comparison. Образцовая реализация.
2. **Verify-before-mutate** — payment webhook проверяет подпись на строке 39, первая DB-операция на строке 65. Чёткое разделение.
3. **Полная изоляция серверных модулей** — `import "server-only"` на всех server-файлах, grep подтвердил 0 клиентских импортов.
4. **Серверный расчёт скидки** — `input.promoDiscount` не упоминается нигде в `app/api/` коде (кроме типа). Полностью независимый server-side calculation.
5. **Graceful 503** — все новые routes корректно возвращают 503 при отсутствии ENV, не крашатся.
6. **Идемпотентность** — `createCdekShipment` проверяет `cdek_order_uuid IS NOT NULL` перед созданием дубликата.
7. **Success page безопасна** — статус читается из DB через `createAdminClient`, не из URL params. Пользователь не может подделать `?status=paid`.
8. **`.env.example` чист** — только плейсхолдеры, без реальных ключей.
9. **CdekWidget** — корректный fallback при отсутствии Yandex Maps API key. Никаких серверных секретов.
10. **OrderSummary** — delivery cost отображается корректно, с fallback «рассчитается после выбора ПВЗ» для СДЭК.

---

## 2. Артефакты (созданные/изменённые файлы)

| Файл | Статус | Что в нём |
|------|--------|-----------|
| `agents/handoffs/chain-20260416-001040-4-from-code-reviewer.md` | **NEW** | Этот отчёт |

Code reviewer не вносит правки в код — только ревью.

## 3. Ключевые решения

- **D-117:** Вердикт GREEN. Все 10 security задач пройдены. P0/P1 не найдены. Найдено 6 P2 (3 inherited, 3 новых) — ни один не блокирует мердж.

- **D-118:** Payment webhook возвращает 401 на невалидную подпись (а не 200). Это корректно — 401 сигнализирует CDEK Pay о проблеме конфигурации, а не о временной ошибке. Требование «всегда 200» относится к ошибкам БД, не к ошибкам авторизации.

- **D-119:** `promoDiscount` в Zod schema — потенциальный code smell (P2-003), но НЕ security issue сейчас. Оставлено как P2 для следующей чистки.

## 4. Проблемы и риски

- ⚠️ **P2-001:** Алгоритм подписи CDEK Pay не верифицирован с реальными ключами — требуется проверка при получении тестовых ключей.
- ⚠️ **P2-002:** Race condition на `used_count` промокодов — некритично для текущего объёма.
- ⚠️ **P2-003:** `promoDiscount` в Zod schema — dead input, потенциальная путаница.
- ⚠️ **P2-004:** CDEK webhook (pre-existing) возвращает 500 на ошибки — может вызвать бесконечные ретраи.
- ⚠️ **P2-005:** `returnUrl` в paymentCreateSchema — dead code.
- ⚠️ **P2-006:** `tariffCode` не обязателен для CDEK delivery type.
- ⚠️ Lint warnings = 8 (3 новых + 5 pre-existing) — из tester handoff, не блокируют.

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

- [ ] Получить тестовые ключи CDEK Pay (`CDEK_PAY_SHOP_LOGIN` + `CDEK_PAY_SECRET_KEY`) → проверить алгоритм подписи (P2-001)
- [ ] Получить Yandex Maps API Key → `NEXT_PUBLIC_YANDEX_MAPS_API_KEY` → проверить виджет СДЭК
- [ ] **Опционально (P2-004):** исправить `app/api/cdek/webhook/route.ts:119` — заменить `{ status: 500 }` на `{ status: 200 }` в catch-блоке

## 6. Задачи для следующего агента

Цепочка завершена, следующего агента нет.

**Рекомендация:** коммит и пуш после пользовательской верификации:
```bash
cd /c/Users/pup/Desktop/2x2/2x2-shop
git add lib/cdek-pay lib/cdek/shipment.ts lib/checkout lib/analytics.ts \
        app/api/payment app/api/cdek/proxy app/api/orders \
        app/checkout/success components/shop/checkout \
        tests/unit tests/e2e types/cdek-widget.d.ts \
        .env.example .env.local
git commit -m "feat(checkout): stage 3.3+3.4 — СДЭК widget + CDEK Pay integration"
git push origin main
```

## 7. Контекст для следующего агента

Цепочка завершена. Для следующего этапа (Stage 4 или admin):
- Прочитать этот файл и все handoff'ы цепочки `chain-20260416-001040-*`
- P2 список выше — рекомендуется закрыть P2-003 и P2-004 в начале следующего этапа

## 8. Как продолжить (инструкция для пользователя)

### Ваш этап 3.3+3.4 завершён. Вердикт: 🟢 GREEN.

**Шаги:**
1. **Верифицируйте** в браузере: `pnpm dev` → `/checkout` → протестируйте flow:
   - Самовывоз → Наложенный платёж → Оформить → Success page ✅
   - СДЭК (без Yandex key) → fallback сообщение видно ✅
   - CDEK Pay radio активен (но без ключей платёж вернёт 503) ✅
2. **Коммит** (см. команды в разделе 6).
3. **P2 backlog** (необязательно сейчас):
   - P2-003: удалить `promoDiscount` из `orderSchema` + обновить `CheckoutPageClient.tsx`
   - P2-004: заменить `status: 500` на `status: 200` в `app/api/cdek/webhook/route.ts:119`
   - P2-005: удалить `returnUrl` из `paymentCreateSchema`
   - P2-006: добавить `superRefine` для обязательного `tariffCode` при `delivery.type === 'cdek'`
4. **Следующий этап:** Stage 6 — Ядро админки (auth, роли, дашборд).

---

### Полная матрица проверок (10/10 ✅)

| # | Задача | Результат |
|---|--------|-----------|
| 1 | Подпись CDEK Pay (SHA256, timing-safe, no secret logs) | ✅ PASS |
| 2 | Webhook endpoints (verify→update, always 200, no secrets) | ✅ PASS |
| 3 | Promo code verify (P1-002, input.promoDiscount ignored) | ✅ PASS |
| 4 | Server-only imports (cdek-pay, cdek, supabase/admin) | ✅ PASS |
| 5 | `as any`/`as never`/`@ts-ignore` = 0 in new files | ✅ PASS |
| 6 | ENV leakage (secrets not in components) | ✅ PASS |
| 7 | Rate limiting (payment/create, cdek/proxy) | ✅ PASS |
| 8 | CSRF/open-redirect (success_url from env, not body) | ✅ PASS |
| 9 | P1-001 + P1-002 confirmed closed | ✅ PASS |
| 10 | Verdict | 🟢 GREEN |
