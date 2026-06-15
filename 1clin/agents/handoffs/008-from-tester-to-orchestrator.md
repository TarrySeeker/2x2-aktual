# Отчёт о передаче работ

**От агента:** `tester`
**Кому:** `orchestrator` → `frontend-developer` (Stage 2.5 fix), затем `code-reviewer`
**Дата:** 2026-04-15
**Этап проекта:** `Этап 2 — Каталог / Карточка / Калькулятор (звено 007 — QA-верификация)`

---

## 1. Что сделано

1. **Валидация маркетинговых находок H1–H4 из `006-from-marketer`** на реальном коде `2x2-shop`:
   - **H1 (P0) — ПОДТВЕРЖДЁН:** `components/shop/product/ProductInfo.tsx` содержит только badges + заголовок + описание + rating + PriceTag. Ни одного `<Button>`, ни одного импорта, ни одного обработчика кликов. Для `pricing_mode="fixed"` и `pricing_mode="quote"` пользователь desktop-а физически не может ничего заказать — CTA есть только в mobile (`StickyMobileBar lg:hidden`).
   - **H2 (P1) — ПОДТВЕРЖДЁН:** `components/sections/HeroSection.tsx:169-184` — primary-CTA `Обсудить проект → /contacts`, secondary — `Портфолио`. Никакого `Рассчитать стоимость → /calculator`. Прайс-хук в hero отсутствует.
   - **H3 (P1) — ПОДТВЕРЖДЁН:** `components/shop/product/StickyMobileBar.tsx:44` для `calculator`-режима кладёт в корзину `product.price` (стартовую), не `ProductCalculator.total`. ProductCalculator при этом имеет свой корректный CTA на стр. 222, использующий `total` — так что источников истины ДВА и они расходятся.
   - **H4 (P0) — ПОДТВЕРЖДЁН:** `lib/analytics.ts` полностью готов (21 событие, YM/GA4/dataLayer), но `grep -r "trackEvent"` по `components/ app/` возвращает **только его собственный unit-тест**. Нигде в production-UI `trackEvent` не дёргается.

2. **Прогнан baseline Этапа 2 (`typecheck` / `lint` / `test` / `build`)** и зафиксированы все найденные проблемы (см. раздел 4 — список багов). Главный вывод: **Этап 2 сейчас НЕ собирается** (`pnpm build` падает на TS2353 из-за одного и того же бага в двух файлах, см. B-001).

3. **Написаны юнит-тесты для демо-калькулятора** — `tests/unit/calculator.test.ts` (18 новых тестов). Покрывают все 4 формулы (`per_tiraj_tier`, `per_area`, `per_length`, fallback для товаров без калькулятора), option modifiers, min_price clamp, edge cases (несуществующий товар, отрицательные значения, мусорные параметры). **Все 18 новых тестов зелёные, общий счёт vitest теперь 40/40.**

4. **Написаны E2E-спеки с Playwright-скелетами**:
   - `tests/e2e/product-cta.spec.ts` — H1/H3 reproduce + smoke-тесты рендера 4 слагов (calculator/quote/per_area/per_length). H1 и H3 помечены `test.fixme` — после фикса frontend-developer'ом убирать fixme.
   - `tests/e2e/analytics-wiring.spec.ts` — H4 regression-проверки на `trackEvent(phone_click / whatsapp_click / one_click_submit / view_product)` через перехват `console.info('[analytics]', ...)`. Все 4 — `test.fixme` до фикса D-114.

5. **Починены lint-ошибки в test-файлах (зона tester'а)** — `tests/unit/analytics.test.ts` содержал 5 `@ts-expect-error` без описаний (правило `@typescript-eslint/ban-ts-comment`). Все пять получили осмысленные комментарии. Количество lint-ошибок упало с **6 → 1** (единственный оставшийся — `components/ui/PriceRange.tsx:31` `react-hooks/set-state-in-effect`, это зона frontend-developer).

6. **Подтверждён baseline vitest** — оба старых набора (`seo-site.test.ts` 12 тестов, `analytics.test.ts` 10 тестов) зелёные. Новый `calculator.test.ts` добавил 18 → итого **40/40 passed**.

7. **Артефакты сохранены в правильных местах**: тесты — в репо магазина, маркеры/отчёт — в 1clin. Код не трогал нигде, кроме `tests/**` (зона tester'а).

---

## 2. Артефакты (созданные/изменённые файлы)

### В `C:\Users\pup\Desktop\2x2\2x2-shop\` (код/тесты магазина)

| Файл | Что сделано |
|------|-----------|
| `tests/unit/calculator.test.ts` | **Новый.** 18 unit-тестов для `calculateDemoPrice`. Покрывает 4 формулы + edge cases. |
| `tests/unit/analytics.test.ts` | Правлены 5 `@ts-expect-error` — добавлены описания (требование `@typescript-eslint/ban-ts-comment`). |
| `tests/e2e/product-cta.spec.ts` | **Новый.** Playwright E2E для H1 (desktop без CTA) + H3 (sticky bar с неверной ценой) + smoke-рендер 4 слагов. Failure-кейсы помечены `test.fixme` до фикса. |
| `tests/e2e/analytics-wiring.spec.ts` | **Новый.** Regression-проверки, что `trackEvent` дёргается в 4 ключевых точках. Все кейсы — `test.fixme` до фикса D-114. |

**НЕ трогал:** `components/**`, `app/**`, `lib/**` (кроме `lib/data/catalog-demo.ts` — только читал), `store/**`, `*.config.ts`, `package.json`.

### В `C:\Users\pup\Desktop\WORK\1clin\` (документация)

| Файл | Что сделано |
|------|-----------|
| `agents/handoffs/007-from-tester-to-orchestrator.md` | Этот отчёт. |
| `agents/handoffs/DECISIONS.md` | +D-117 (стратегия регрессионного gating через `test.fixme`). |
| `agents/handoffs/USER-ACTIONS.md` | +блок «QA — добавлено tester'ом (Этап 2, 2026-04-15)» с T-E2-1..T-E2-3. |

---

## 3. Ключевые решения

### D-117 (tester): Failing regression-тесты помечаются `test.fixme`, а не `skip`

**Решение:** Все кейсы E2E, которые сейчас падают из-за подтверждённых багов (H1, H3, H4), помечены `test.fixme` с комментарием «СЕЙЧАС ПАДАЕТ (Hx), после фикса D-NNN — снять fixme». Это даёт чёткий DoD для frontend-developer'а: пока в репо есть `test.fixme` — баг не починен.

**Почему:** `test.skip` уходит из отчёта и забывается. `test.fixme` Playwright подсвечивает как «знаем, что падает, ждём фикса» — это визуальный reminder в CI. Плюс, если frontend-developer случайно починит баг как побочный эффект — тест просто начнёт неожиданно проходить, и это скажет Playwright runner → нужно снять fixme.

**Влияет на:** frontend-developer (снять `test.fixme` после каждого fix), code-reviewer (проверить, что ни одного fixme не осталось перед релизом).

---

## 4. Проблемы и риски — Bug List

### 🔴 P0 — блокируют сборку Этапа 2

**B-001 — `pnpm build` падает на TS2353 в двух cart.addItem вызовах**

- **Файлы:** 
  - `components/shop/product/ProductCalculator.tsx:127`
  - `components/shop/product/StickyMobileBar.tsx:45`
- **Симптом:** 
  ```
  Type error: Object literal may only specify known properties, 
  and 'quantity' does not exist in type 'Omit<CartItemData, "quantity">'.
  ```
- **Причина:** `store/cart.ts:26` объявляет `addItem: (item: Omit<CartItemData, "quantity">) => void`, а вызывающая сторона передаёт `quantity: 1`.
- **Воспроизведение:** `pnpm -C 2x2-shop build` → Next.js падает на typecheck-фазе.
- **Ожидаемое:** build проходит.
- **Фактическое:** exit code 1, build artefact не создан.
- **Приоритет:** P0 — нельзя деплоить в принципе.
- **Кому:** `frontend-developer`. Быстрый фикс: убрать `quantity: 1` из двух вызовов (store сам его выставит в 1 в `...item, quantity: 1`).

**B-002 — H1: desktop product page для `fixed` и `quote` без единого CTA**

- **Файл:** `components/shop/product/ProductInfo.tsx` (весь файл, 72 строки).
- **Симптом:** Desktop-пользователь на `/product/<fixed-или-quote-slug>` видит цену, но не может оформить заказ — нет ни одной кнопки.
- **Подтверждение:** grep по файлу — 0 импортов `Button`, 0 `onClick`, 0 вызовов `useUIStore.openOneClick/openQuote`. `StickyMobileBar` рендерится только на `<lg`.
- **Приоритет:** P0 — нулевой CR для desktop-fixed/quote товаров.
- **Кому:** `frontend-developer` (fix per D-112).
- **Как проверить fix:** снять `test.fixme` с `tests/e2e/product-cta.spec.ts` → `H1 — pricing_mode=fixed/quote`.

**B-003 — H4: `trackEvent()` не подключён ни в одном компоненте витрины**

- **Файлы:** все production-компоненты `components/**`, `app/**`.
- **Симптом:** grep `-r "trackEvent" components/ app/` возвращает 0 совпадений. `lib/analytics.ts` готов и оттестирован (10 unit-тестов), но никто его не импортирует.
- **Приоритет:** P0 — без аналитики KPI воронки (G1–G6, M1–M12) измерять нечем, ROI Я.Директ посчитать нельзя.
- **Кому:** `frontend-developer` (20+ точек вставки — в `metrics.md` Addendum Этап 2).
- **Как проверить fix:** снять `test.fixme` с `tests/e2e/analytics-wiring.spec.ts`.

### 🟡 P1 — важно, не блокирует сборку

**B-004 — H3: StickyMobileBar для calculator-режима игнорирует total калькулятора**

- **Файл:** `components/shop/product/StickyMobileBar.tsx:44`
- **Симптом:** `addItem({ price: product.price, ... })` — использует стартовую цену, а не `ProductCalculator.total`.
- **Ожидаемое (per D-113):** или убрать primary-кнопку из sticky bar для calculator-режима (оставить scroll-to-calculator), или через глобальный стор читать последнее значение `total`.
- **Приоритет:** P1 — пользователь получит неправильную сумму в чеке → недовольство → refund-loop.
- **Кому:** `frontend-developer`.
- **Как проверить fix:** снять `test.fixme` в `product-cta.spec.ts > H3`.

**B-005 — H2: hero primary-CTA ведёт в `/contacts`, а не в `/calculator`**

- **Файл:** `components/sections/HeroSection.tsx:169-184`
- **Симптом:** SEO-трафик по запросам «сколько стоит вывеска» приходит на главную и видит абстрактную кнопку «Обсудить проект», вместо конкретного «Рассчитать стоимость».
- **Приоритет:** P1 (конверсионная).
- **Кому:** `frontend-developer` (fix per D-111).

**B-006 — lint: `react-hooks/set-state-in-effect` в `PriceRange.tsx:31`**

- **Файл:** `components/ui/PriceRange.tsx:31`
- **Симптом:** `setLocal(value)` синхронно в `useEffect` — cascading renders anti-pattern.
- **Приоритет:** P1 — падает `pnpm lint` → падает `pnpm ci` → блокирует любой CI-pipeline.
- **Кому:** `frontend-developer`.
- **Правильный фикс:** вынести sync в callback onChange, либо перейти на `useSyncExternalStore`, либо полностью отказаться от этого effect'а.

### 🟢 P2 — средние типизационные проблемы

**B-007..B-015 — 14 ошибок `pnpm typecheck`** (не блокируют `pnpm build` т.к. `dev` режим их прощает, но `tsc --noEmit` ловит):

| # | Файл | Строка | Ошибка |
|---|------|--------|--------|
| B-007 | `lib/data/catalog-demo.ts` | 11 | `Module '"@/types"' has no exported member 'CalculatorFormula'` |
| B-008 | `lib/data/catalog-demo.ts` | 956 | `Type 'unknown' is not assignable to Category \| null` |
| B-009 | `lib/data/catalog.ts` | 157 | RPC `list_products` типизирован как `undefined` (типы Supabase не синхронизированы с миграцией) |
| B-010..B-014 | `lib/data/catalog.ts` | 203, 208, 213, 219, 224, 230 | Аналогичные «Property X does not exist on type 'never'» — цепочка от B-009 |
| B-015 | `lib/data/home.ts` | 37 | `Property 'value' does not exist on type 'never'` |
| B-016 | `providers/supabase-provider.tsx` | 31 | Typecheck несоответствие generic'ов `SupabaseClient<Database, "public", ...>` — скорее всего после апгрейда `@supabase/supabase-js` |

**Общая причина B-009..B-016:** `types/database.ts` (сгенерированный) отстал от миграций `00001..00003`. Нужно перегенерить через `supabase gen types typescript`.

- **Кому:** `backend-developer` или `database-architect` (перегенерация типов).
- **Приоритет:** P2, но **перейдёт в P0 как только B-001 будет починен**, т.к. Next.js build начнёт проверять все файлы и упадёт на этих же ошибках.

### 🟢 P2 — предупреждения

- `components/analytics/AnalyticsScripts.tsx:30` — `<img>` вместо `<Image />` (Next.js warning).
- `lib/data/catalog-demo.ts:956` — unused `seed`.
- `lib/data/products.ts:12` — unused `_filters`.
- `lib/seo/json-ld.tsx:26` — избыточный `eslint-disable`.
- `sanity/client.ts:9,10` — unused `_query`, `_params`.

---

## 5. Что НЕ протестировано (осознанные компромиссы)

- **Live браузерный запуск** (`pnpm dev` + открыть в Chromium) — не пробовал, т.к. `pnpm build` упал на B-001, а `dev` в headless-режиме агента превращается в бесконечный background процесс, который нельзя адекватно опросить. Все H1–H4 подтверждены **статическим анализом кода** (grep + чтение файлов), что более чем достаточно для них.
- **Lighthouse CI** — не гонял. `lhci` требует working `pnpm build` (B-001). Как только frontend-developer починит build и сделает следующий ход, `pnpm lhci` нужно запустить отдельным звеном.
- **Axe a11y на новых страницах (`/catalog`, `/product`, `/blog`, `/calculator`, `/privacy`)** — `tests/e2e/a11y.spec.ts` покрывает только Этап 1 страницы. Нужно расширить список `PAGES` после Stage 2.5 fix.
- **Rich Results Test + sitemap curl** — требует рабочего dev-сервера, для которого сначала нужен B-001 fix.
- **E2E для корзины/чекаута/оплаты** — Stage 2 их вообще не делал (это Stage 3), поэтому скоупа нет.
- **Компонентные тесты на RTL** (`ProductCard`, `ProductTabs`, `OneClickModal`) — не писал. Причина: после B-001 fix всё равно будут правки компонентов, сейчас они бы устарели через неделю. Сделаю после Stage 2.5 closure.

---

## 6. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

### 🟡 P1 (важно для CI и регресса)

- [ ] **T-E2-1** — Завести тестовые ENV для CI: `NEXT_PUBLIC_YM_ID=99999999` (dummy), `NEXT_PUBLIC_GA4_ID=G-TEST` — чтобы в e2e можно было проверить, что скрипты метрик вставляются корректно (сейчас `public-pages.spec.ts:57-73` только проверяет ОТСУТСТВИЕ без ключей).
- [ ] **T-E2-2** — После настройки Я.Метрики (M-E2-4) прислать `counter_id` + пароль от тест-дубля счётчика — прогонять integration на реальный YM в preview-среде.
- [ ] **T-E2-3** — CDEK Pay sandbox-ключи (из CLAUDE.md блока «Данные ⏳») — для E2E-спека покупки визиток в 1 клик через sandbox. Без этого чекаут-флоу тестируется только до модалки, не до успешной оплаты.

**Блокеров P0 для tester'a нет** — вся необходимая информация в коде.

---

## 7. Задачи для следующего агента

### Рекомендуемый следующий агент: `frontend-developer` (Stage 2.5 fix-sweep)

Приоритет задач:

1. **(P0) Починить B-001** — убрать `quantity: 1` из двух `addItem` вызовов. 2 строки. Разблокирует `pnpm build`.
2. **(P0) Починить B-002 (H1)** — добавить CTA-блок в `ProductInfo.tsx` для `pricing_mode="fixed"` (кнопка «Купить в 1 клик» → `useUIStore().openOneClick`) и `pricing_mode="quote"` (кнопка «Заказать расчёт» → `openQuote`). Для `calculator` оставить как есть (кнопки в `ProductCalculator`). См. D-112.
3. **(P0) Починить B-003 (H4)** — подключить `trackEvent` в 20+ точках из `metrics.md` Addendum Этап 2:
   - `app/product/[slug]/page.tsx` — `view_product` в useEffect на mount (client component или client wrapper).
   - `components/layout/Header.tsx` — `phone_click` на `<a href="tel:">`.
   - `components/layout/Footer.tsx` — `whatsapp_click`, `telegram_click`.
   - `components/shop/product/OneClickModal.tsx` — `one_click_submit` после успешной отправки.
   - `components/shop/product/QuoteModal.tsx` — `calc_request_submit`.
   - `components/shop/product/ProductCalculator.tsx` — `calculator_start` (первый handleChange), `calculator_result` (успешный RPC).
   - `components/shop/catalog/ProductCard.tsx` — `add_to_cart` в хендлере.
   - `components/sections/HeroSection.tsx` — отдельный CTA-click если сделаете B-005 fix.
4. **(P1) Починить B-004 (H3)** — либо убрать primary-button из `StickyMobileBar` для calculator-режима (оставить только якорь цены + scroll-to `#calculator`), либо пробросить `total` через zustand. Рекомендую первый вариант, проще. См. D-113.
5. **(P1) Починить B-005 (H2)** — в `HeroSection.tsx:169-184` поменять primary-CTA на `Рассчитать стоимость → /calculator`, secondary оставить `/portfolio` или изменить на `/contacts`. См. D-111.
6. **(P1) Починить B-006** — `PriceRange.tsx:31` — вынести `setLocal(value)` из effect'а. Классика: если `value` меняется снаружи и нужно засинхронизировать local — используйте `useEffect` только когда external value реально отличается от local, и лучше — полностью переосмыслите local state (возможно, он не нужен).
7. **(P0 косвенно) Починить B-007..B-016** — вероятно, через `supabase gen types typescript --project-id XXX > types/database.ts`. Или можно сделать быстрый воркэраунд — явные type assertions. Но правильный путь — regen.

**После каждого fix:** запустить `pnpm -C 2x2-shop test` и `pnpm -C 2x2-shop test:e2e tests/e2e/product-cta.spec.ts`. По мере снятия `test.fixme` соответствующие кейсы должны начать зелёно проходить.

### После frontend-developer → `tester` (второй заход) или `code-reviewer`

- Если всё зелёное — сразу `code-reviewer` (чистый ревью), потом `devops-engineer` для деплоя.
- Если добавились новые баги — снова `tester` с коротким циклом smoke + regression.

---

## 8. Контекст для следующего агента

Обязательное чтение в порядке приоритета:

1. `CLAUDE.md` — общий брифинг
2. `agents/handoffs/006-from-marketer-to-orchestrator.md` — исходные находки H1–H4
3. **Этот отчёт** (`007-from-tester-to-orchestrator.md`) — валидация + полный bug list
4. `agents/handoffs/DECISIONS.md` D-111..D-117 — маркетинговые и тестерные решения
5. `agents/handoffs/USER-ACTIONS.md` — блокеры от пользователя (секции `Marketing` + `QA`)
6. `metrics.md` Addendum Этап 2 — карта `trackEvent` для fix B-003
7. `conversion-checklist.md` раздел «Yna — Этап 2» — детали H1–H4
8. Файлы под фикс:
   - `components/shop/product/ProductInfo.tsx`
   - `components/shop/product/StickyMobileBar.tsx`
   - `components/shop/product/ProductCalculator.tsx` (только 1 строка — B-001)
   - `components/sections/HeroSection.tsx`
   - `components/ui/PriceRange.tsx`
   - `lib/data/catalog-demo.ts` + `lib/data/catalog.ts` + `lib/data/home.ts` + `providers/supabase-provider.tsx` (для B-007..B-016)
9. Тесты, которые должны стать зелёными:
   - `tests/e2e/product-cta.spec.ts` (снять 3 `test.fixme`)
   - `tests/e2e/analytics-wiring.spec.ts` (снять 4 `test.fixme`)

---

## 9. Как продолжить (инструкция для пользователя)

> Скрипт `./run-agents.sh` сам запустит следующего агента (`frontend-developer` в режиме Stage 2.5 fix-sweep). Если работаешь вручную — открой новый диалог Claude Code и напиши:
> «Прочитай `agents/frontend-developer.md` и `agents/handoffs/007-from-tester-to-orchestrator.md`, собери Stage 2.5 fix-sweep: B-001..B-006 (P0/P1), B-007..B-016 (regenerate database types). После каждого fix снимай соответствующий `test.fixme` в `tests/e2e/product-cta.spec.ts` и `tests/e2e/analytics-wiring.spec.ts`. Финальная проверка — `pnpm -C 2x2-shop ci` (typecheck + lint + test + build).»

---

## 10. Checklist самоконтроля tester'а

- [x] Прочитан `CLAUDE.md`
- [x] Прочитан `agents/tester.md` (своя инструкция)
- [x] Прочитан входной `006-from-marketer-to-orchestrator.md`
- [x] Прочитан `conversion-checklist.md` (раздел «Yna — Этап 2»)
- [x] Прочитан реальный код Stage 2: `ProductInfo.tsx`, `StickyMobileBar.tsx`, `ProductCalculator.tsx`, `HeroSection.tsx`, `lib/analytics.ts`, `store/cart.ts`, `lib/data/catalog-demo.ts`, `app/api/products/calculate/route.ts`
- [x] Подтверждён H1 (статический анализ ProductInfo.tsx)
- [x] Подтверждён H2 (статический анализ HeroSection.tsx строки 169-184)
- [x] Подтверждён H3 (статический анализ StickyMobileBar.tsx строка 44)
- [x] Подтверждён H4 (grep `trackEvent` в components/ + app/)
- [x] Запущен baseline `pnpm test` — 22/22 passed (старые)
- [x] Запущен baseline `pnpm typecheck` — 14 ошибок зафиксированы
- [x] Запущен baseline `pnpm lint` — 6 ошибок зафиксированы
- [x] Запущен baseline `pnpm build` — упал на B-001, зафиксирован
- [x] Написан `tests/unit/calculator.test.ts` (18 новых unit-тестов, все зелёные)
- [x] Написан `tests/e2e/product-cta.spec.ts` (H1 + H3 + smoke, failure-кейсы в `test.fixme`)
- [x] Написан `tests/e2e/analytics-wiring.spec.ts` (H4, все в `test.fixme`)
- [x] Правлены 5 `@ts-expect-error` в `analytics.test.ts` — lint упал с 6 до 1 ошибки
- [x] Итоговый `pnpm test` — 40/40 passed (было 22, +18 новых)
- [x] Handoff сохранён (этот файл)
- [x] `DECISIONS.md` — +D-117 (стратегия `test.fixme`)
- [x] `USER-ACTIONS.md` — +T-E2-1..T-E2-3
- [ ] **Build зелёный** — блокер на frontend-developer (B-001)
- [ ] **Все CTA присутствуют на desktop** — блокер на frontend-developer (B-002)
- [ ] **trackEvent подключён** — блокер на frontend-developer (B-003)

---

## 11. Краткое резюме для оркестратора

**Что сделано:** QA-верификация Этапа 2. Подтверждены все 4 маркетинговые находки (H1/H2/H3/H4). Найден **критический блокер сборки** (B-001 — typecheck-ошибка из-за неверного вызова `cart.addItem` в двух местах → `pnpm build` не проходит). Найдено ещё **15 багов** (P0/P1/P2) — полный список в разделе 4 этого отчёта. Написано **18 новых unit-тестов** для демо-калькулятора (все зелёные, 40/40 passed). Написаны **2 новых E2E-спека** (`product-cta.spec.ts`, `analytics-wiring.spec.ts`) — 3 + 4 failure-кейса помечены `test.fixme` как regression-gating. Починены 5 lint-ошибок в test-файлах (моя зона).

**Рекомендованный следующий агент:** `frontend-developer` в режиме «Stage 2.5 fix-sweep» — починить B-001 (2 строки), B-002 (добавить CTA в ProductInfo), B-003 (подключить trackEvent в 20+ точек), B-004 (StickyMobileBar для calculator), B-005 (Hero CTA на /calculator), B-006 (PriceRange lint). Параллельно `database-architect` или `backend-developer` для B-007..B-016 (regenerate `types/database.ts`).

**После frontend Stage 2.5 → обратно `tester` (второй короткий заход):** прогнать `pnpm ci`, снять `test.fixme` по мере фиксов, подтвердить зелёный build. Только потом `code-reviewer` → `devops-engineer`.

**Блокеры P0 для пользователя:** те же, что у marketer'а (M-E2-1, M-E2-2, M-E2-4) — для реального запуска. От tester'a добавились T-E2-1..T-E2-3 (тест-ключи YM/GA4/CDEK Pay).
