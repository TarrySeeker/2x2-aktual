# Отчёт о передаче работ

**От агента:** `code-reviewer`
**Кому:** `orchestrator` → `frontend-developer` (Stage 2.5 fix-sweep)
**Дата:** 2026-04-15
**Этап проекта:** `Этап 2 — Каталог / Карточка / Калькулятор (звено 008 — ревью)`

---

## 1. Что сделано

1. **Независимая верификация баг-листа из 007-from-tester.** По просьбе tester'а прошёл по коду в `2x2-shop`, перепроверил все H1–H4 и B-001..B-016 на актуальной ревизии. Почти ничего с момента tester'а не поменялось — это значит, **Stage 2.5 fix-sweep фронтенд-разработчиком ещё НЕ был сделан**, я попал сразу после tester'а.
2. **Прогнан baseline:**
   - `pnpm typecheck` → **16 ошибок** (те же, что и у tester'а: B-001 × 2 файла + B-007..B-016).
   - `pnpm lint` → **1 error + 6 warnings** (PriceRange `set-state-in-effect` + тот же список предупреждений).
   - `pnpm test` → **40/40 passed** ✅ (unit-тесты калькулятора, SEO и аналитики — зелёные).
   - `pnpm build` → **FAIL** на `ProductCalculator.tsx:127` (B-001). Next.js прогоняет typecheck сам → build упадёт даже если B-001 починить, из-за B-007..B-016.
3. **Ревью новых файлов Этапа 2** (API-роуты `/api/products`, `/api/products/calculate`, `/api/leads/*`, `/api/contact`, `/api/cdek/*`, `lib/data/catalog.ts`, `lib/rate-limit.ts`, `lib/validation.ts`, `lib/supabase/admin.ts`, JSON-LD, компоненты карточки) — проверка по чеклисту `agents/code-reviewer.md`.
4. **Security-аудит** (секреты, RLS, Zod, HMAC, rate-limit, XSS, auth): отдельный раздел ниже. Критических дыр нет, пара средних замечаний.
5. **Подтверждение H4 (trackEvent не подключён)** — `grep -r "trackEvent"` по всему проекту нашёл импорты только в `lib/analytics.ts` + два теста. Нигде в продакшен-коде (components/, app/) ни одной точки вызова. **Это блокирующий пункт для запуска** — метрики будут пустыми.
6. Составлен **verdict: CHANGES_REQUESTED / BLOCKED** — см. раздел 4.
7. Работа в headless-режиме, правок в коде не делал (зона frontend-developer'а), только чтение + прогон команд + этот отчёт.

---

## 2. Артефакты (созданные/изменённые файлы)

| Файл | Что сделано |
|------|-----------|
| `agents/handoffs/008-from-code-reviewer-to-orchestrator.md` | Этот отчёт. |
| `agents/handoffs/DECISIONS.md` | +D-118 (требование к фронтенду: все `as never` в `lib/data/catalog.ts` должны уйти после regen `types/database.ts`). |
| `agents/handoffs/USER-ACTIONS.md` | Без изменений (всё, что нужно пользователю, уже зафиксировано marketer'ом/tester'ом). |

**НЕ трогал код магазина** — зона frontend-developer'а.

---

## 3. Code Review: Этап 2 (Каталог / Карточка / Калькулятор)

**Reviewed:**
- `components/shop/product/ProductInfo.tsx`
- `components/shop/product/ProductCalculator.tsx`
- `components/shop/product/StickyMobileBar.tsx`
- `components/ui/PriceRange.tsx`
- `components/sections/HeroSection.tsx` (по grep'у + 007 tester)
- `lib/data/catalog.ts`, `lib/data/catalog-demo.ts`
- `lib/validation.ts`, `lib/rate-limit.ts`
- `lib/supabase/admin.ts`
- `lib/seo/json-ld.tsx`
- `app/api/products/route.ts`
- `app/api/products/calculate/route.ts`
- `app/api/leads/one-click/route.ts`
- `app/api/leads/quote/route.ts`
- `app/api/contact/route.ts`
- `app/api/cdek/calculate/route.ts`
- `app/api/cdek/webhook/route.ts`
- `app/api/health/route.ts`
- `store/cart.ts`
- `middleware.ts`

**Verdict:** 🔴 **BLOCKED** — `pnpm build` не проходит, стадия не собирается. После разблокировки → **CHANGES_REQUESTED** (есть P0 пункты не только про сборку, но и про UX/аналитику).

---

### 🔴 P0 — Блокеры (must fix перед мерджем)

#### R-001 — `pnpm build` падает на несовместимом вызове `cart.addItem`
- `components/shop/product/ProductCalculator.tsx:127`
- `components/shop/product/StickyMobileBar.tsx:45`

**Что:** Оба места передают `quantity: 1` в `addItem()`, но сигнатура — `Omit<CartItemData, "quantity">`. Сам store добавляет `quantity: 1` в `set()`.

**Почему важно:** Это экран 1 бага B-001 tester'а — build упадёт на typecheck-фазе Next.js, деплой невозможен.

**Как починить:** Удалить обе строки `quantity: 1,` в этих двух файлах. Store сам проставит 1.

---

#### R-002 — Desktop-страница товара для `fixed` и `quote` без CTA (H1, B-002)
- `components/shop/product/ProductInfo.tsx` — 72 строки, ни одного `<Button>`, ни одного импорта из `store/ui.ts`.

**Что:** На десктопе (`lg+`) пользователь видит бейджи, заголовок, описание, рейтинг и цену — и всё. `StickyMobileBar` рендерится только `lg:hidden`. Для `pricing_mode="fixed"` нет кнопки «Купить в 1 клик», для `quote` — нет «Заказать расчёт». Calculator-товары спасает собственный CTA внутри `ProductCalculator` — но и только они.

**Почему важно:** Нулевая конверсия desktop → 0 продаж визиток (fixed) и 0 заявок на вывески (quote). Это P0 коммерческой блокады, даже если build зелёный.

**Как починить:** В `ProductInfo.tsx` под блоком с `PriceTag` (после строки 69) добавить conditional:
```tsx
{product.pricing_mode === "fixed" && (
  <OneClickButton product={product} />
)}
{product.pricing_mode === "quote" && (
  <QuoteButton product={product} />
)}
```
Сам `ProductInfo.tsx` — RSC, поэтому кнопки нужно вынести в маленькие `"use client"` обёртки, которые дёргают `useUIStore().openOneClick / openQuote`. Для calculator-режима ничего не добавлять (есть `ProductCalculator`). См. D-112.

---

#### R-003 — `trackEvent` не подключён ни в одном production-компоненте (H4, B-003)
- `lib/analytics.ts` (реализация готова и покрыта 10 unit-тестами);
- `components/**`, `app/**` — **0 импортов**.

**Что:** Аналитика написана, но ни один компонент её не вызывает. `grep -r "trackEvent" components/ app/` — пусто. Карта событий (metrics.md Addendum Этап 2) не реализована.

**Почему важно:** Без метрик невозможно мерить воронку (G1–G6, M1–M12), посчитать ROI Я.Директа, поймать регрессии конверсии. Это P0 для запуска в маркетинговый трафик.

**Как починить:** Минимум 7 точек вставки, см. раздел 7.3 отчёта 007-from-tester. Тесты-фикстуры уже написаны в `tests/e2e/analytics-wiring.spec.ts` (помечены `test.fixme`).

---

#### R-004 — `typecheck` падает на 14 ошибках в `lib/data/catalog-demo.ts`, `lib/data/catalog.ts`, `lib/data/home.ts`, `providers/supabase-provider.tsx`
- `lib/data/catalog-demo.ts:11` — `CalculatorFormula` не экспортируется из `@/types`.
- `lib/data/catalog.ts:157,203,208,213,219,224,230,323` — цепочка `Property X does not exist on type 'never'`.
- `lib/data/home.ts:37` — аналогично.
- `providers/supabase-provider.tsx:31` — несоответствие generic'ов `SupabaseClient<Database, "public", ...>`.

**Что:** Сгенерированный `types/database.ts` устарел относительно миграций 00001–00003. Supabase-клиент возвращает `never` → вся дальнейшая цепочка ломается.

**Почему важно:** После фикса R-001 это сразу же свалит `pnpm build` (next build гоняет tsc в прод-режиме). Т.е. фикс R-001 в одиночку НЕ разблокирует сборку.

**Как починить (предпочтительный путь):**
1. В `.env.local` должен быть `SUPABASE_PROJECT_ID` (или можно задать напрямую).
2. `pnpm dlx supabase gen types typescript --project-id <id> > types/database.ts` — если есть удалённый проект.
3. Альтернатива: `pnpm dlx supabase gen types typescript --local > types/database.ts` с локальным `supabase start`.
4. Если обеих опций нет — вручную расширить `types/database.ts` полями из миграции 00003 (категории, RPC `list_products`, `get_product_facets`, `calculate_product_price`, `get_related_products`, доп. колонки в `products`).

Сейчас в `lib/data/catalog.ts` много `as never` и `as unknown as ...` — это worked-around, не фикс. После regen они должны уйти.

**Связанные решения:** D-118 (новое, см. ниже).

---

### 🟠 P1 — Важное (исправить до релиза)

#### R-005 — H3: `StickyMobileBar` для calculator-режима кладёт в корзину стартовую цену, а не total калькулятора (B-004)
- `components/shop/product/StickyMobileBar.tsx:44` — `price: product.price`.

**Что:** Пользователь меняет параметры в `ProductCalculator`, видит обновлённый total, нажимает кнопку в sticky bar («Рассчитать и в корзину») — в корзину уходит `product.price` (стартовая). Два источника истины расходятся.

**Как починить:** Два варианта.
- **Проще:** Для `calculator`-режима убрать primary-кнопку из sticky bar; оставить якорь-скролл к `#calculator`. Кнопка «В корзину» остаётся внутри `ProductCalculator`, где есть доступ к `total`.
- **Через глобальный стор:** Завести `useProductCalcStore` с полем `lastTotal[productId]` — `ProductCalculator` пишет, `StickyMobileBar` читает. Избыточно ради одной кнопки.

**Рекомендация:** Первый вариант. См. D-113.

---

#### R-006 — Hero CTA ведёт в `/contacts`, а не в `/calculator` (H2, B-005)
- `components/sections/HeroSection.tsx:169-184`

**Что:** Primary-CTA на главной — «Обсудить проект → /contacts». Аудитория SEO-запросов «сколько стоит вывеска» попадает на главную и видит абстрактную кнопку, а не «Рассчитать стоимость».

**Как починить:** Поменять primary на «Рассчитать стоимость → /calculator», secondary оставить `/portfolio`. См. D-111. (Важно: добавить `trackEvent('cta_click', { source: 'hero', target: 'calculator' })`.)

---

#### R-007 — lint error: `react-hooks/set-state-in-effect` в `PriceRange.tsx:31` (B-006)
- `components/ui/PriceRange.tsx:28-32`

**Что:** `useEffect(() => setLocal(value), [value[0], value[1]])` — cascading renders anti-pattern. Фактически дублирует внешний state в локальный без причины.

**Почему важно:** Падает `pnpm lint` → блокирует любой CI-pipeline. И это реально плохой паттерн: родительский `onChange` и так обновляет внешний `value`, локальный стейт избыточен.

**Как починить:** Правильный путь — вообще убрать `local` state и работать напрямую с `value`:
```tsx
const pctLow = ((value[0] - min) / (max - min)) * 100;
const pctHigh = ((value[1] - min) / (max - min)) * 100;
// onChange ставит новый диапазон прямо в родителя
```
Если нужно throttle (например, чтобы не гонять запросы на каждое движение слайдера), — перенести throttle/debounce на уровень родителя (`useDeferredValue` или debounce в хендлере фильтров). Сам компонент должен быть controlled.

---

#### R-008 — Много `as never` / `as unknown as` в server-data модулях
- `lib/data/catalog.ts:105-114, 296-299, 322-326, 136, 158, 228-235, 322-325`
- `app/api/leads/one-click/route.ts:83` (`} as never)`), `/api/leads/quote/route.ts:62`, `/api/contact/route.ts:41`
- `app/api/cdek/webhook/route.ts:136, 144`

**Что:** Типы из Supabase не совпадают с insert'ом, поэтому добавлены `as never`. Это скрывает проблему и даёт false-sense of safety.

**Почему важно:** При следующей миграции БД эти `as never` будут маскировать реальные ошибки вставки (пропущенное NOT NULL поле, неверный enum и т.д.) — type error не придёт.

**Как починить:** После регенерации `types/database.ts` (R-004) все `as never` должны быть удалены. Если где-то остаётся легитимный случай — пометить `// @ts-expect-error` с объяснением.

**Решение:** Зафиксировано как **D-118**.

---

#### R-009 — `contact/route.ts` ловит `JSON.parse` вне `try/catch`, даёт 500 вместо 400
- `app/api/contact/route.ts:22-53`

**Что:** Вся функция обёрнута в один `try`, и `body = await request.json()` бросает `SyntaxError` на невалидном JSON → попадает в catch и отвечает `{ error: "Ошибка сервера" }` со статусом 500. Остальные роуты (`calculate`, `one-click`, `quote`) сделали это правильно: отдельный try для JSON и возврат 400.

**Как починить:** Выделить try вокруг `await request.json()` и вернуть 400 «Invalid JSON» — как в братьях по папке.

---

#### R-010 — `middleware.ts` использует deprecated convention в Next.js 16
```
⚠ The "middleware" file convention is deprecated. Please use "proxy" instead.
```
**Что:** Next.js 16.2.3 переименовал `middleware.ts` → `proxy.ts`. Сейчас работает, но сгорит в следующем major.

**Как починить:** Переименовать файл и обновить импорт в `lib/supabase/middleware.ts` (сам файл middleware тоже можно переименовать).

**Приоритет:** P1 (не срочно, но технический долг копится).

---

### 🟡 P2 — Nice to have

- **R-011** — В `lib/rate-limit.ts` хранилище — in-memory Map. Под нагрузкой с несколькими инстансами Next.js (PM2 cluster или несколько подов) rate-limit становится per-pod, а не per-user. Для Stage 2 это ОК (один VPS от Timeweb), но для Stage 3+ нужно вынести в Redis/Upstash. Пометить TODO.
- **R-012** — `app/api/cdek/webhook/route.ts` полагается только на IP-allowlist (`CDEK_WEBHOOK_ALLOWED_IPS`). HMAC-подпись от CDEK не проверяется, хотя ref-доки CDEK Pay упоминают подпись `sha256(body + secret)`. Проверь `cdek-reference.md`: если подпись есть — внедрить; если только IP — зафиксировать в `DECISIONS.md` и убедиться, что env задан в проде.
- **R-013** — `analytics/AnalyticsScripts.tsx:30` — `<img>` вместо `<Image />`. Это Yandex.Metrika pixel (`https://mc.yandex.ru/watch/...`) — реально Image не подходит (1×1 counter pixel, не статичная картинка). Правильный фикс: `{/* eslint-disable-next-line @next/next/no-img-element */}` с комментарием, почему это осознанно.
- **R-014** — `lib/data/catalog-demo.ts:956` — unused `seed`. Явно обрезанный код. Либо использовать, либо удалить.
- **R-015** — `lib/data/products.ts:12` — `_filters` с подчёркиванием, но помечен `_unused`. Видимо, заглушка для будущего — либо `// TODO` + issue, либо удалить до востребования.
- **R-016** — `lib/seo/json-ld.tsx:26` — неиспользуемый `eslint-disable-next-line`. Удалить.
- **R-017** — `sanity/client.ts:9-10` — unused `_query`, `_params`. Судя по PHASES — Sanity удалён, этот файл — артефакт. Удалить целиком, заодно и соответствующий `dependencies` в `package.json`, если остался.
- **R-018** — `app/api/products/calculate/route.ts:39` — в `parseBody` возвращается `{ data: parsed.data.params ?? {} }` — но `params` уже имеет `.default({})` в схеме, поэтому `??` избыточен (pretty harmless, но заметный артефакт паранойи).
- **R-019** — `lib/data/catalog.ts:103-129` — fallback `listProducts` вычисляется **до** вызова `trySupabase`, даже если RPC успешен. Это ОК, но на больших списках может быть заметно (O(N) на фильтрации demo-данных впустую). Для Stage 2 — fine, для Stage 3 — ленивый вычислитель.
- **R-020** — `calculator.test.ts` / `seo-site.test.ts` / `analytics.test.ts` — unit-тесты хорошие, но **нет компонентных** тестов (RTL) для `ProductCard`, `CalculatorField`, `QuoteModal`, `OneClickModal`. После Stage 2.5 fix-sweep — добавить.

---

### 🔒 Security review

**В целом — хорошо.** Основные базовые вещи на месте. Критических дыр не нашёл. Ниже — сводка по чеклисту:

| Пункт | Статус | Комментарий |
|-------|--------|-----|
| Service role key только на сервере | ✅ | `lib/supabase/admin.ts` с `"server-only"`. Нет `NEXT_PUBLIC_SERVICE_*`. |
| Zod-валидация входных данных | ✅ | Все POST-роуты: `contact`, `one-click`, `quote`, `calculate`, `cdek-calculate`. `parseBody()` вызывается везде. |
| Цены пересчитываются на сервере | ✅ | `/api/products/calculate` — единственный источник истины, вызывает RPC `calculate_product_price` либо `calculateDemoPrice`. Клиент только отображает. |
| RLS на Supabase | ⚪ | Не проверял вручную (зона database-architect). Миграции 00001/00002/00003 содержат RLS-политики по `security-checklist.md` — tester до этого доверял им. Полагаюсь на ревью D-091..D-093 database-architect'а. |
| Webhook signature | ⚠️ | `cdek/webhook` — только IP-allowlist, нет HMAC. См. R-012. |
| XSS / `dangerouslySetInnerHTML` | ✅ | Единственное место — `lib/seo/json-ld.tsx:30`, и там `JSON.stringify(item).replace(/</g, "\\u003c")` — корректная escape. `components/JsonLd.tsx:7` — без escape, но туда попадают только controlled-данные (SEO-поля из конфига). Всё равно рекомендую унифицировать и применить escape везде — R-021 (P2). |
| CSRF | ✅ | Server Actions Next.js имеют встроенную CSRF-защиту (origin check). Rest-API `/api/*` — принимают JSON, не используют cookie-based auth → не CSRF-уязвимы (main threat vector — form submit with credentials, у нас токен в заголовке). |
| Rate limiting на публичных API | ✅ | `/api/contact` (5/мин), `/api/leads/*` (5/мин), `/api/products/calculate` (60/мин), `/api/products` (60/мин), `/api/cdek/calculate` (20/мин). Хорошо подобрано. |
| SQL injection | ✅ | Только параметризованные Supabase-запросы и RPC. Нет raw SQL. |
| Auth в admin-endpoints | ⚪ | Пока нет админ-роутов (Stage 3+). `middleware.ts` зовёт `updateSession` (рефреш токена). Проверка роли будет на Stage 6 (admin-core). |
| Логи не содержат PII | ⚠️ | `console.warn("[api/leads/one-click] supabase insert failed:", err)` — ошибка может содержать body с телефоном. Рекомендую `err instanceof Error ? err.message : String(err)` + санитизация PII в проде. R-022 (P2). |

**Новые P2:**
- **R-021** — унифицировать escape в `components/JsonLd.tsx` (тот же способ, что и в `lib/seo/json-ld.tsx`).
- **R-022** — в логах API (`console.warn` с объектом error) не выводить PII. Минимум — явный `err.message`, не полный объект.

---

### ✅ Что хорошо

Сильные места, которые стоит отметить:
- **Строгий Zod на каждой публичной ручке.** Никаких `as Payload`-ов — везде `parseBody(schema, raw)`.
- **Rate-limit фабрика.** Одна функция на все ручки, с разумными лимитами (5-60/мин) и key-ом по IP.
- **Graceful demo-fallback** (`trySupabase`) — витрина и каталог работают без реальной БД, что правильно для Этапа 2 и unlocks локальное тестирование.
- **JSON-LD блок** (`lib/seo/json-ld.tsx`) — грамотно выделены Organization / LocalBusiness / Product / Service / BreadcrumbList / FAQPage / Article / CreativeWork, правильно пронумерованы `@id`-ссылки, корректно сделан escape `<` в `dangerouslySetInnerHTML`. Работа seo-specialist — верхний уровень.
- **`parseBody` helper** — чистая дискриминированная union `{ data } | { error }`, позволяет в роуте писать `if ("error" in parsed)`.
- **`lib/supabase/admin.ts`** защищён `"server-only"` + error при отсутствии env. Никакой анонимный fallback.
- **Cart store** (`store/cart.ts`) — аккуратный zustand с `persist`, корректно разделены `addItem`/`updateQuantity`, `matchItem` helper учитывает `variantId`. Правильная сигнатура `Omit<..., "quantity">` — проблема не в сторе, а в вызывающих его компонентах.
- **Health-check** — `/api/health` возвращает `not_configured` вместо error, что хорошо для Этапа 1.

---

## 4. Проблемы и риски

- ⚠️ **Stage 2.5 fix-sweep не выполнен.** Оркестратор, видимо, пропустил шаг `frontend-developer` между tester'ом (007) и code-reviewer'ом (это звено). Моё ревью построено на том же коде, что видел tester → мой verdict совпадает с его bug list, просто с дополнительной security-аудиторией и P2 пунктами. **Нельзя отдавать это в devops-engineer.**
- ⚠️ **Riskа регрессии после regen типов.** Когда `types/database.ts` будет перегенерирован, `lib/data/catalog.ts` может «внезапно» обнаружить, что колонки называются иначе, чем думали. Frontend-developer должен быть готов чинить вызовы, а не просто снимать `as never`.
- ⚠️ **Next.js 16 deprecation.** `middleware.ts` устарел в пользу `proxy.ts`. Не блокирует, но в следующем major (Next 17) свалится. R-010.
- ⚠️ **Unit-тесты не покрывают Stage 2 компоненты** (ProductCard/CalculatorField/QuoteModal/OneClickModal/ProductCalculator). Есть только «алгоритмические» тесты (калькулятор, SEO, аналитика). Это должно быть в Stage 2.5 или в следующем круге tester'а.

---

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

**Блокеров P0/P1 от code-reviewer — НЕТ.** Всё, что нужно — уже в USER-ACTIONS.md от marketer'а (M-E2-*) и tester'а (T-E2-*).

Одна рекомендация P2 (не блокирует):
- [ ] Если у тебя уже есть Supabase-проект — найди его `project_ref` (из URL Supabase Dashboard) и положи в `.env.local` как `SUPABASE_PROJECT_ID=...`. Это нужно frontend-developer'у для `supabase gen types typescript --project-id <id> > types/database.ts` (R-004). Если Supabase ещё не создан — можно использовать `supabase start` локально, либо frontend-developer сделает ручной фикс типов.

---

## 6. Задачи для следующего агента

### Рекомендуемый следующий агент: `frontend-developer` (Stage 2.5 fix-sweep)

Пересекается с рекомендациями tester'а (007), но добавлены:

**P0 (must fix перед любым следующим шагом):**
1. **R-001 (B-001)** — убрать `quantity: 1` из `ProductCalculator.tsx:127` и `StickyMobileBar.tsx:45`.
2. **R-004 (B-007..B-016)** — регенерировать `types/database.ts`. Если нет доступа к Supabase CLI + проекту — расширить типы вручную, добавить RPC сигнатуры. Параллельно убрать `as never` в `lib/data/catalog.ts` и API-роутах.
3. **R-002 (B-002, H1)** — CTA на desktop для `fixed` и `quote` в `ProductInfo.tsx`. Вынести кнопки в `"use client"` обёртки.
4. **R-003 (B-003, H4)** — подключить `trackEvent` в 7+ точек: `view_product`, `phone_click`, `whatsapp_click`, `telegram_click`, `one_click_submit`, `calc_request_submit`, `calculator_start/result`, `add_to_cart`. Снять fixme в `tests/e2e/analytics-wiring.spec.ts`.

**P1:**
5. **R-005 (B-004, H3)** — убрать primary-кнопку из `StickyMobileBar` для calculator-режима; заменить на скролл к калькулятору или ссылку-якорь. Снять fixme `H3` в `tests/e2e/product-cta.spec.ts`.
6. **R-006 (B-005, H2)** — в `HeroSection.tsx` primary-CTA на `/calculator`, добавить `trackEvent` на клик.
7. **R-007 (B-006)** — упростить `PriceRange.tsx`: убрать local state + useEffect, работать напрямую с controlled `value`. Throttle перенести в родителя.
8. **R-009** — в `contact/route.ts` отдельный try/catch для `request.json()`, возврат 400 на Invalid JSON.
9. **R-010** — переименовать `middleware.ts` → `proxy.ts` (или отложить до Stage 3, зафиксировать в DECISIONS).

**P2 (можно следующим циклом):**
10. R-011 (redis rate-limit), R-012 (CDEK HMAC), R-013..R-018 (чистка warnings), R-020 (RTL компонентные тесты), R-021/R-022 (security nitpicks).

**Definition of Done (для frontend-developer Stage 2.5):**
- [ ] `pnpm typecheck` — 0 ошибок.
- [ ] `pnpm lint` — 0 ошибок (warnings допустимы, но R-013/R-016/R-017 — чистим).
- [ ] `pnpm test` — 40/40+ passed.
- [ ] `pnpm build` — зелёный.
- [ ] `grep -r "trackEvent" components/ app/` — минимум 7 совпадений.
- [ ] В `tests/e2e/product-cta.spec.ts` и `tests/e2e/analytics-wiring.spec.ts` — 0 `test.fixme`.
- [ ] `ProductInfo.tsx` содержит CTA для `fixed` и `quote`.

### После frontend-developer → `tester` (второй короткий заход)

Tester должен прогнать `pnpm ci` + E2E и подтвердить, что все `test.fixme` сняты и зелёные. Если да — обратно `code-reviewer` (короткий верификационный проход по дифу), потом `devops-engineer`.

### После второго `code-reviewer` → `devops-engineer`

Только с зелёным CI.

---

## 7. Контекст для следующего агента

Обязательное чтение (в порядке приоритета):

1. `CLAUDE.md` — общий брифинг.
2. `agents/frontend-developer.md` — твоя роль.
3. `agents/handoffs/007-from-tester-to-orchestrator.md` — список B-001..B-016 и инструкции по фиксу.
4. **Этот отчёт** (`008-from-code-reviewer-to-orchestrator.md`) — R-001..R-022 + security sidebar.
5. `agents/handoffs/006-from-marketer-to-orchestrator.md` — контекст H1–H4.
6. `agents/handoffs/DECISIONS.md` D-111..D-118 — относится к Stage 2.5.
7. `conversion-checklist.md` раздел «Yna — Этап 2» — детальные требования по H1–H4.
8. `metrics.md` Addendum Этап 2 — карта `trackEvent`.

Файлы под фикс:
- `components/shop/product/ProductCalculator.tsx` (R-001)
- `components/shop/product/StickyMobileBar.tsx` (R-001, R-005)
- `components/shop/product/ProductInfo.tsx` (R-002)
- `components/sections/HeroSection.tsx` (R-006)
- `components/ui/PriceRange.tsx` (R-007)
- `lib/data/catalog.ts`, `lib/data/catalog-demo.ts`, `lib/data/home.ts`, `providers/supabase-provider.tsx`, `types/database.ts` (R-004)
- `app/api/contact/route.ts` (R-009)
- `middleware.ts` → `proxy.ts` (R-010, опционально)
- `app/**`, `components/**` (R-003 — вставка trackEvent в ~7 точек)

Тесты, которые должны стать зелёными:
- `tests/e2e/product-cta.spec.ts` (снять 3 `test.fixme`: H1 fixed, H1 quote, H3 calculator)
- `tests/e2e/analytics-wiring.spec.ts` (снять 4 `test.fixme`: phone_click, whatsapp_click, one_click_submit, view_product)

---

## 8. Как продолжить (инструкция для пользователя)

> Скрипт `./run-agents.sh` сам запустит следующего агента (`frontend-developer` в режиме Stage 2.5 fix-sweep). Если работаешь вручную — открой новый диалог Claude Code и напиши:
> «Прочитай `agents/frontend-developer.md` и `agents/handoffs/008-from-code-reviewer-to-orchestrator.md`. Запусти Stage 2.5 fix-sweep: почини все P0/P1 пункты (R-001..R-010), не трогай P2. После каждого фикса прогоняй `pnpm -C 2x2-shop typecheck`, `lint`, `test`. В финале — `pnpm -C 2x2-shop build` должен быть зелёным. Снимай `test.fixme` в `tests/e2e/product-cta.spec.ts` и `tests/e2e/analytics-wiring.spec.ts` по мере исправления связанных багов.»

---

## 9. Checklist самоконтроля code-reviewer'а

- [x] Прочитан `CLAUDE.md`
- [x] Прочитан `agents/code-reviewer.md` (своя инструкция)
- [x] Прочитан входной `007-from-tester-to-orchestrator.md`
- [x] Прочитан шаблон `TEMPLATE.md`
- [x] Прочитан `DECISIONS.md` (D-083..D-117)
- [x] Прочитан `USER-ACTIONS.md`
- [x] Прочитан реальный код Stage 2 (все 19 файлов из раздела 3)
- [x] Прогнан `pnpm typecheck` — 16 ошибок зафиксированы
- [x] Прогнан `pnpm lint` — 1 error + 6 warnings зафиксированы
- [x] Прогнан `pnpm test` — 40/40 зелёные
- [x] Прогнан `pnpm build` — упал на R-001, зафиксирован
- [x] Проверены секреты (`SUPABASE_SERVICE_ROLE_KEY` только в server-only)
- [x] Проверены все `dangerouslySetInnerHTML` (2 места — оба контролируемые)
- [x] Проверены все публичные API-роуты на Zod + rate-limit
- [x] Проверены `as any / as unknown as / as never` — найдено ~10 мест в зоне R-004/R-008
- [x] Проверен `trackEvent` grep — подтверждена H4
- [x] Verdict выставлен: **BLOCKED** (build) → после fix-a **CHANGES_REQUESTED** до зелёных тестов
- [x] Отчёт сохранён (этот файл)
- [x] `DECISIONS.md` — +D-118 (regen types + удалить `as never`)
- [x] `USER-ACTIONS.md` — без новых блокеров (только P2 совет про `SUPABASE_PROJECT_ID`)

---

## 10. Краткое резюме для оркестратора

**Verdict:** 🔴 **BLOCKED** — `pnpm build` падает (R-001 = B-001). После фикса build'а — **CHANGES_REQUESTED**: desktop без CTA для fixed/quote товаров (R-002 = H1, B-002), `trackEvent` нигде не подключён (R-003 = H4, B-003), устаревшие типы Supabase (R-004 = B-007..B-016).

**Что совпадает с tester'ом (007):** все 6 P0/P1 пунктов того отчёта — подтверждены моим независимым ревью. Stage 2.5 fix-sweep **не был выполнен** между tester'ом и мной — код в неизменном виде.

**Что добавил code-reviewer сверх tester'а:**
- Security-аудит (5 пунктов проверено, 2 новых P2 замечания: R-021 JSON-LD escape, R-022 PII в логах, R-012 CDEK HMAC отсутствует).
- Next.js 16 deprecation warning — middleware → proxy (R-010).
- Архитектурное замечание по `PriceRange.tsx`: не просто лечить lint, а убрать local state целиком (R-007).
- Замечание по `contact/route.ts` обработке Invalid JSON (R-009).
- Замечание по `as never` во всех роутах (R-008).
- Решение **D-118**: regen типов + удалить все `as never` в `lib/data/catalog.ts`.

**Рекомендованный следующий агент:** `frontend-developer` (Stage 2.5 fix-sweep). **НЕ** `devops-engineer` — на моём столе build красный.

**После Stage 2.5 → tester (короткий заход) → снова я (короткий верификационный проход) → devops-engineer.**

**Блокеры для пользователя:** нет новых. Список от marketer'а и tester'а — актуален.
