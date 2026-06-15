# Отчёт о передаче работ

**От агента:** `code-reviewer`
**Кому:** `orchestrator`
**Дата:** 2026-04-13
**Этап проекта:** Code Review: полный аудит кодовой базы `2x2-shop`

---

## 1. Что сделано

Проведён полный code review всего проекта `2x2-shop`:

- **Просмотрено файлов:** ~90 TypeScript/TSX файлов (все API routes, все компоненты, stores, lib, middleware, конфигурации)
- **Чеклист пройден:** архитектура, TypeScript, React/Next.js, безопасность, производительность, UX, обработка ошибок, тесты, технический долг
- **Verdict:** **CHANGES_REQUESTED** — 8 блокеров (P0), 8 важных (P1), 6 nice-to-have (P2)

---

## Code Review: Полный аудит 2x2-shop

**Reviewed:** все файлы в `src/` (API routes, components, stores, lib, middleware, types, config, content)
**Verdict:** ⛔ CHANGES_REQUESTED

---

### 🔴 P0 — Блокеры (must fix перед продакшеном)

#### P0-1. Upload route — NO authentication
**Файл:** `src/app/api/upload/route.ts`
**Почему важно:** Любой неавторизованный пользователь может загрузить файл в Supabase Storage. Это вектор для: заполнения хранилища, загрузки вредоносного контента, потенциального размещения фишинговых страниц.
**Как починить:** Добавить `requireAdmin` проверку в начало `POST` handler'а. Если upload нужен публичным пользователям (например, вложения в заявку на расчёт), добавить: rate limiting (максимум 5 файлов/мин с IP), проверку размера (уже есть), ограничение типов (уже есть).

#### P0-2. Payment create — NO authentication / order ownership check
**Файл:** `src/app/api/payment/create/route.ts`
**Почему важно:** Любой, кто знает/подберёт `order_id`, может инициировать оплату. Это раскрывает данные заказа (total, email) и может использоваться для fraud-атак.
**Как починить:** Вариант А: Привязать к сессии (проверять, что заказ принадлежит текущему пользователю). Вариант Б: Использовать неугадываемый `order_number` или одноразовый `payment_token` вместо последовательного `order_id`.

#### P0-3. CDEK create-order — NO authentication
**Файл:** `src/app/api/cdek/create-order/route.ts`
**Почему важно:** Любой может создать реальные отправления СДЭК через учётные данные магазина. Это стоит реальных денег и создаёт реальные заказы.
**Как починить:** Добавить `requireAdmin(["owner", "manager"])` — только менеджер подтверждает отправку.

#### P0-4. CDEK webhook — NO signature/IP verification
**Файл:** `src/app/api/cdek/webhook/route.ts`
**Почему важно:** Любой может отправить фейковый POST и изменить статус заказа (delivered/cancelled). В отличие от payment webhook, здесь нет НИКАКОЙ верификации.
**Как починить:** IP whitelist для серверов СДЭК (документация CDEK API) и/или HMAC-подпись (если СДЭК API v2 поддерживает webhook signatures).

#### P0-5. Timing-vulnerable webhook signature comparison
**Файл:** `src/core/lib/cdek-pay.ts:48`
**Проблема:** `return expected === signature` — сравнение строк уязвимо к timing attack.
**Как починить:**
```typescript
import { timingSafeEqual } from "crypto";
return timingSafeEqual(Buffer.from(expected, "hex"), Buffer.from(signature, "hex"));
```

#### P0-6. Admin routes accept unvalidated body — mass assignment risk
**Файлы:**
- `src/app/api/admin/products/route.ts:57-61` — `productData as never` (разделяют body, но не валидируют)
- `src/app/api/admin/promos/[id]/route.ts:18-22` — `body as never` (RAW body в update)
- `src/app/api/admin/categories/route.ts:33` — `body as never`
- `src/app/api/admin/categories/[id]/route.ts:20` — `body as never`
**Почему важно:** Даже с auth-проверкой, передача raw body в Supabase позволяет изменить любые колонки таблицы (mass assignment). Например, менеджер может попытаться изменить `is_active`, `created_at`, или другие системные поля.
**Как починить:** Определить Zod-схемы для каждой admin-мутации (adminCreateProductSchema, adminUpdatePromoSchema и т.д.) и валидировать body через `parseBody()`.

#### P0-7. SQL filter injection in admin product search
**Файл:** `src/app/api/admin/products/route.ts:30`
**Код:** `query.or(\`name.ilike.%${search}%,sku.ilike.%${search}%,description.ilike.%${search}%\`)`
**Почему важно:** Значение `search` из query params интерполируется напрямую в PostgREST filter expression. Спецсимволы (`,`, `.`, `(`, `)`) в поисковом запросе могут манипулировать фильтром, добавлять условия, или вызвать ошибки.
**Как починить:** Экранировать спецсимволы в `search` перед интерполяцией, или переписать на отдельные `.ilike()` вызовы:
```typescript
const safe = search.replace(/[%_]/g, "\\$&");
query = query.or(`name.ilike.%${safe}%,sku.ilike.%${safe}%`);
```
Или лучше — использовать `.textSearch()` для полнотекстового поиска.

#### P0-8. dangerouslySetInnerHTML без DOMPurify — stored XSS при подключении CMS
**Файлы:**
- `src/features/product/components/ProductTabs.tsx:50` — `product.description` из БД
- `src/app/(shop)/blog/[slug]/page.tsx:102` — `article.content` из TS-модулей
- `src/app/(shop)/offer/page.tsx:29` — юридический контент
- `src/app/(shop)/privacy/page.tsx:29` — юридический контент
**Почему важно:** Сейчас контент из TS-модулей (контролируемый), но при переходе на CMS/TipTap через админку, любой менеджер сможет вставить `<script>`. Блог и описания товаров — главные цели.
**Как починить:** Установить `isomorphic-dompurify` или `sanitize-html`, обернуть ВСЕ dangerouslySetInnerHTML:
```typescript
import DOMPurify from "isomorphic-dompurify";
<div dangerouslySetInnerHTML={{ __html: DOMPurify.sanitize(html) }} />
```

---

### 🟠 P1 — Важное (нужно исправить до релиза)

#### P1-1. NO rate limiting на ВСЕХ публичных API
**Файлы:** `/api/calculator`, `/api/contact`, `/api/orders/one-click`, `/api/orders`, `/api/orders/calc-request`, `/api/reviews`, `/api/search`, `/api/promo`, `/api/cdek/proxy`, `/api/cdek/calculate`, `/api/cdek/cities`, `/api/cdek/pvz`
**Почему важно:** Спам-заявки (тысячи leads/calc-requests), DDoS-амплификация через CDEK proxy, abuse калькулятора. Конкретный risk: `/api/cdek/proxy` проксирует запросы к СДЭК на учётных данных магазина — бесплатный CDEK API для атакующего.
**Как починить:** `@upstash/ratelimit` с Redis, или custom in-memory Map (для VPS). Рекомендуемые лимиты: forms — 5/мин/IP, calculator — 30/мин/IP, search — 60/мин/IP, CDEK proxy — 20/мин/IP.

#### P1-2. NO error.tsx / global-error.tsx
**Нет файлов:** `src/app/error.tsx`, `src/app/global-error.tsx`, `src/app/(shop)/error.tsx`
**Почему важно:** Необработанные ошибки в Server Components покажут дефолтную страницу Next.js — непрофессионально и может раскрыть stack trace в dev.
**Как починить:** Добавить `src/app/global-error.tsx` и `src/app/(shop)/error.tsx` с брендированным UI и кнопкой "Попробовать снова".

#### P1-3. CDEK proxy полностью открыт
**Файл:** `src/app/api/cdek/proxy/route.ts`
**Почему важно:** Без auth, rate limiting и scope restrictions — фактически бесплатный проксик к CDEK API через учётные данные магазина.
**Как починить:** Либо удалить (все нужные действия есть в `/api/cdek/calculate`, `/api/cdek/cities`, `/api/cdek/pvz`), либо ограничить auth + rate limiting.

#### P1-4. `as never` повсюду (50+ мест)
**Масштаб:** Все Supabase insert/update операции во всех API routes.
**Почему важно:** Фактически отключает TypeScript type safety для ВСЕХ операций с БД. Если схема изменится, TS не поймает ошибки.
**Как починить:** Регенерировать типы через `supabase gen types typescript` из актуальной схемы. Альтернатива: вручную расширить `Database` тип в `core/types/database.ts`.

#### P1-5. `as Function` для supabase.rpc
**Файлы:** `src/app/api/calculator/route.ts:95`, `src/app/api/admin/dashboard/route.ts:12`
**Почему важно:** Полностью отключает type-checking для RPC вызовов. Ошибки в аргументах не будут пойманы.
**Как починить:** Добавить типы RPC-функций в Database type definition.

#### P1-6. Promo code used_count не инкрементируется
**Файл:** `src/app/api/orders/route.ts:171-218`
**Почему важно:** `validateAndApplyPromo()` проверяет `used_count >= max_uses`, но после создания заказа `used_count` НИКОГДА не инкрементируется. Промокоды с `max_uses` лимитом будут работать бесконечно.
**Как починить:** После успешного создания заказа (строка 107+):
```typescript
if (promoCodeId) {
  await supabase.rpc("increment_promo_used_count", { promo_id: promoCodeId });
  // или: await supabase.from("promo_codes").update({ used_count: (currentCount + 1) }).eq("id", promoCodeId);
}
```

#### P1-7. Email stub логирует PII
**Файл:** `src/core/lib/notifications.ts:93`
**Код:** `console.log(\`[email-stub] To: ${to}, From: ${from}, Host: ${host}:${port}, Subject: ${subject}, Body: ${body}\`)`
**Почему важно:** В production логирует email адреса, имена, телефоны клиентов в stdout. Нарушение privacy и потенциально законодательства.
**Как починить:** Убрать логирование body, или заменить на `console.log("[email-stub] Email would be sent")` без PII.

#### P1-8. Hardcoded verification codes as literal strings
**Файл:** `src/app/layout.tsx:90-91`
**Код:** `yandex: "YANDEX_VERIFICATION_CODE"`, `google: "GOOGLE_VERIFICATION_CODE"`
**Почему важно:** Это ЛИТЕРАЛЬНЫЕ строки, не env-переменные. В <meta> тегах будет буквально `YANDEX_VERIFICATION_CODE` вместо реального кода.
**Как починить:** `yandex: process.env.YANDEX_VERIFICATION_CODE`, `google: process.env.GOOGLE_VERIFICATION_CODE`.

---

### 🟡 P2 — Nice to have

#### P2-1. calculatePrice() дублируется
**Файлы:** `src/app/api/calculator/route.ts:18-80` и в тестах
**Рекомендация:** Вынести в `src/core/lib/calculator.ts` для DRY.

#### P2-2. Cart badge hardcoded to 0
**Файл:** `src/shared/layout/header.tsx:120-123`
**Уже известно:** B-004 от tester.

#### P2-3. OG image is SVG
**Файл:** `src/app/layout.tsx:65`
**Уже известно:** социальные сети не рендерят SVG.

#### P2-4. Console.error в production routes (9 мест)
**Файлы:** payment/webhook, payment/create, cdek/webhook, cdek/create-order, orders
**Рекомендация:** При подключении Sentry/Pino заменить на structured logging.

#### P2-5. Telegram notification HTML injection
**Файл:** `src/core/lib/notifications.ts:63-64`
**Проблема:** `parse_mode: "HTML"` + нескейпленный `customer_name`. Если клиент введёт `<b>test</b>` в имя, Telegram отрендерит жирный текст. `<script>` не опасен, но нарушает форматирование.
**Как починить:** Экранировать HTML-спецсимволы или убрать `parse_mode`.

#### P2-6. Нет Suspense boundaries
**Проблема:** Server components с data fetching не обёрнуты в `<Suspense>`.
**Рекомендация:** Добавить `<Suspense fallback={<Skeleton />}>` в `page.tsx` файлы с async data loading.

---

### ✅ Что хорошо

- **Архитектура Feature-Sliced** — соблюдена чётко: `app/`, `features/`, `shared/`, `core/`, `store/`
- **Zod-валидация на публичных API** — `orders`, `one-click`, `calc-request`, `contact`, `reviews`, `calculator`, `cdek/calculate` — все проходят через `parseBody()`
- **TypeScript strict mode** — `tsconfig.json` с `strict: true`, `noUncheckedIndexedAccess`, `noImplicitOverride`, `forceConsistentCasingInFileNames`
- **NO `any` типов** — ни одного `any` во всём проекте (grep подтвердил)
- **Server-side price recalculation** — `recalculatePrices()` в orders route — цены пересчитываются на сервере, клиенту не доверяют
- **Auth на ВСЕХ admin endpoints** — каждый `/api/admin/*` route начинается с `requireAdmin()` + `isResponse()` check
- **CDEK Pay webhook signature verification** — реализована (хоть и с timing issue)
- **Idempotent payment webhook** — проверка `payment_status === "paid"` предотвращает двойную обработку
- **Demo fallback pattern** — элегантно: когда Supabase не подключен, сайт работает на mock-данных
- **Good Zod schemas** — тщательная валидация с осмысленными ограничениями (max lengths, regex, enums)
- **next/font usage** — шрифты через Next.js font optimization
- **Proper .gitignore** — `.env.local` и `.env*.local` исключены
- **CDEK token caching** с automatic retry на 401 — хороший паттерн
- **214 тестов** — солидное покрытие unit + component + E2E + a11y

---

## 2. Артефакты (созданные/изменённые файлы)

| Файл | Что в нём |
|------|-----------|
| `agents/handoffs/012-from-code-reviewer-to-orchestrator.md` | Этот отчёт |

Код не изменялся — code reviewer только аудитирует.

## 3. Ключевые решения

### D-038: CHANGES_REQUESTED — 8 P0-блокеров перед production deploy (code-reviewer, 2026-04-13)
**Решение:** Вердикт code review — CHANGES_REQUESTED. Проект не готов к production deploy без исправления 8 P0-блокеров: 4 endpoint'а без авторизации, timing-vulnerable signature, unvalidated admin body, filter injection, XSS без sanitization.
**Почему:** Каждый из P0 может привести к финансовому ущербу (fraud через payment/cdek-create-order), data breach (XSS), или abuse (spam через unprotected API).
**Влияет на:** backend-developer (все P0 и P1 — его зона), frontend-developer (P0-8 DOMPurify, P1-2 error boundaries), devops-engineer (блокирован до исправлений).

### D-039: Рекомендация ввести rate limiting через middleware (code-reviewer, 2026-04-13)
**Решение:** Все публичные API должны иметь rate limiting. Для VPS-хостинга (Timeweb) рекомендуется in-memory Map с LRU или `@upstash/ratelimit` с Upstash Redis.
**Почему:** 12 публичных endpoints без лимитов — вектор для спама, DDoS amplification, и abuse CDEK API credentials.
**Влияет на:** backend-developer (middleware), devops-engineer (опционально Upstash Redis).

## 4. Проблемы и риски

- ⚠️ **Критичный риск:** `/api/upload`, `/api/payment/create`, `/api/cdek/create-order` — 3 endpoint'а без auth, которые выполняют необратимые действия (загрузка файлов, создание платежей, создание отправлений СДЭК)
- ⚠️ **`as never` × 50+** — type safety для БД фактически отключена. При изменении schema ошибки не будут пойманы. Нужна регенерация типов.
- ⚠️ **Отсутствие error boundaries** — необработанные ошибки сломают UI без возможности восстановления
- ⚠️ **Promo code used_count** — промокоды с лимитом будут работать бесконечно

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

Ничего. Все найденные проблемы решаются агентами (backend-developer, frontend-developer).

## 6. Задачи для следующего агента

### Для backend-developer (приоритет — ВЫСОКИЙ):
1. **P0-1:** Добавить auth check в `/api/upload` route
2. **P0-2:** Добавить auth/ownership check в `/api/payment/create`
3. **P0-3:** Добавить requireAdmin в `/api/cdek/create-order`
4. **P0-4:** Добавить IP verification или signature check в `/api/cdek/webhook`
5. **P0-5:** Заменить `===` на `timingSafeEqual` в `cdek-pay.ts:48`
6. **P0-6:** Добавить Zod-схемы для admin mutations (products, promos, categories)
7. **P0-7:** Экранировать спецсимволы в admin product search
8. **P1-1:** Добавить rate limiting middleware для публичных API
9. **P1-3:** Удалить или закрыть `/api/cdek/proxy`
10. **P1-6:** Инкрементировать `used_count` промокода после создания заказа
11. **P1-7:** Убрать PII из email stub logging
12. **P1-8:** Заменить literal verification codes на env-переменные

### Для frontend-developer:
1. **P0-8:** Установить `isomorphic-dompurify`, обернуть все `dangerouslySetInnerHTML`
2. **P1-2:** Добавить `error.tsx` и `global-error.tsx`
3. **P2-2:** Подключить cart badge к `useCartStore().getItemsCount()`
4. **P2-1:** Вынести `calculatePrice()` в `core/lib/calculator.ts`

### Для devops-engineer:
- **БЛОКИРОВАН** до исправления P0 backend-developer'ом

## 7. Контекст для следующего агента

Обязательно прочитать:

- `CLAUDE.md` — общий брифинг
- `agents/handoffs/012-from-code-reviewer-to-orchestrator.md` — этот файл (подробный review)
- `agents/handoffs/011-from-tester-to-orchestrator.md` — баги от тестера (B-001..B-010)
- `agents/handoffs/DECISIONS.md` — D-038, D-039

### Критичные файлы для исправления

```
# P0 — auth fixes
src/app/api/upload/route.ts
src/app/api/payment/create/route.ts
src/app/api/cdek/create-order/route.ts
src/app/api/cdek/webhook/route.ts

# P0 — security fixes
src/core/lib/cdek-pay.ts                    # timing-safe comparison
src/app/api/admin/products/route.ts          # search sanitization + Zod schema
src/app/api/admin/promos/[id]/route.ts       # Zod schema
src/app/api/admin/categories/route.ts        # Zod schema
src/app/api/admin/categories/[id]/route.ts   # Zod schema

# P0 — XSS prevention
src/features/product/components/ProductTabs.tsx
src/app/(shop)/blog/[slug]/page.tsx
src/app/(shop)/offer/page.tsx
src/app/(shop)/privacy/page.tsx

# P1
src/app/api/cdek/proxy/route.ts              # remove or restrict
src/app/api/orders/route.ts                   # promo used_count increment
src/core/lib/notifications.ts                 # PII logging
src/app/layout.tsx                            # verification codes
```

## 8. Как продолжить (инструкция для пользователя)

> **Code Review завершён. Verdict: CHANGES_REQUESTED.**
>
> 8 P0-блокеров, 8 P1, 6 P2. Deploy заблокирован до исправления P0.
>
> Следующий шаг: вернуть `backend-developer` для исправления P0-1..P0-7 и P1, затем `frontend-developer` для P0-8, P1-2, B-001..B-004.
>
> После исправлений — повторный code review.
