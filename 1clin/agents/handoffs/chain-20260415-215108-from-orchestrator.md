# Отчёт о передаче работ

**От агента:** `orchestrator`
**Кому:** `frontend-developer`
**Дата:** 2026-04-15
**Этап проекта:** Stage 2.5 fix-sweep (R-002, R-003, R-005, R-006, R-007)

---

## 1. Что сделано

Orchestrator составил план, см. `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/CHAIN-PLAN.md`.

- R-001 и R-004 закрыты предыдущей цепочкой.
- Baseline подтверждён: typecheck=0, test=40/40, build=green, lint=1 error (R-007) + 5 warnings.
- Подтверждено grep: `trackEvent` — 0 вызовов в `components/` и `app/`.
- Подтверждено grep: `as never` — 5 мест в API-роутах (не твоя зона, уйдёт backend-developer'у).
- `middleware.ts` существует в корне, `proxy.ts` — нет (R-010, тоже backend).
- `test.fixme` найдены в `tests/e2e/analytics-wiring.spec.ts` (4 шт) и `tests/e2e/product-cta.spec.ts` (3 шт).

## 2. Артефакты (созданные/изменённые файлы)

| Файл | Что в нём |
|------|-----------|
| `agents/handoffs/CHAIN-PLAN.md` | Полный план цепочки на 4 агентов |
| `agents/handoffs/chain-20260415-215108-order.txt` | Порядок: frontend → backend → tester → code-reviewer |
| Этот файл | Handoff для frontend-developer |

## 3. Ключевые решения

- **Решение:** R-003 (trackEvent) полностью на frontend-developer — все 7+ точек в components.
  **Почему:** grep подтвердил 0 вызовов в components/ и app/. Все события (view_product, phone_click, whatsapp_click, one_click_submit, calc_request_submit, calculator_start/result, add_to_cart, cta_click) — клиентские.

- **Решение:** R-008, R-009, R-010 на backend-developer.
  **Почему:** API-роуты, серверные типы, middleware-конвенция — серверная зона.

- **Решение:** test.fixme снимает tester (3-й в цепочке), не frontend.
  **Почему:** tester проверит что код работает и тогда снимет fixme. Frontend пишет код, но не отвечает за верификацию e2e.

## 4. Проблемы и риски

- ⚠️ `OneClickModal` / `QuoteModal` / `useUIStore` — нужно найти в кодовой базе. Если нет — создать минимальные.
- ⚠️ R-003 × R-006: `trackEvent('cta_click', ...)` в HeroSection — делать ОДИН раз в рамках R-006, не дублировать.
- ⚠️ `ProductInfo.tsx` — RSC (без "use client"). CTA-кнопки ОБЯЗАНЫ быть отдельными client-компонентами.

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

Ничего. Все данные есть в кодовой базе.

## 6. Задачи для следующего агента

**Агент:** `frontend-developer`
**Папка с кодом:** `/c/Users/pup/Desktop/2x2/2x2-shop`
**Документация:** `/c/Users/pup/Desktop/WORK/1clin`

### ЖЁСТКИЕ ОГРАНИЧЕНИЯ (прочитать ДО начала работы)

- НЕ трогать R-001, R-004, R-008, R-009, R-010, R-011..R-022.
- НЕ трогать `types/database.ts`.
- НЕ добавлять `as any`. TypeScript strict.
- НЕ менять версии пакетов.
- НЕ запускать `pnpm dev` (виснет в headless).
- НЕ коммитить в git.
- Handoff писать ТОЛЬКО в `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/`.

### Задача R-002: ProductInfo desktop CTA (P0)

**Файл:** `components/shop/product/ProductInfo.tsx` (~72 строки, RSC, 0 кнопок).
**Проблема:** Desktop (lg+) видит бейджи, заголовок, цену — но ни одного CTA. `StickyMobileBar` только `lg:hidden`.
**Что сделать (D-112):**

1. Найти `OneClickModal`, `QuoteModal`, `useUIStore` в кодовой базе (grep по `OneClickModal`, `QuoteModal`, `useUIStore`).
2. Создать два маленьких `"use client"` компонента-обёртки:
   - `components/shop/product/OneClickCtaButton.tsx` — кнопка «Купить в 1 клик», по клику вызывает `useUIStore().openOneClick(product)` (или аналог из найденного store).
   - `components/shop/product/QuoteCtaButton.tsx` — кнопка «Заказать расчёт», по клику вызывает `useUIStore().openQuote(product)`.
3. В `ProductInfo.tsx` (RSC) после блока `PriceTag` (около строки 69) добавить:
   ```tsx
   {product.pricing_mode === "fixed" && <OneClickCtaButton product={product} />}
   {product.pricing_mode === "quote" && <QuoteCtaButton product={product} />}
   ```
4. **НЕ добавлять** CTA для `pricing_mode === "calculator"` — там работает `ProductCalculator`.
5. Стиль кнопок: brand-orange (`bg-brand`), `rounded-xl`, как в D-091.

**Критерий приёмки:** На desktop для fixed-товара видна кнопка «Купить в 1 клик», для quote — «Заказать расчёт», для calculator — ничего нового.

### Задача R-003: Внедрить trackEvent в компоненты (P0)

**Файл-источник:** `lib/analytics.ts` (функция `trackEvent` уже реализована, 10 unit-тестов).
**Проблема:** 0 вызовов `trackEvent` в `components/` и `app/`. Аналитика мертва.
**Что сделать:**

Минимум 7 точек вставки (из metrics.md и handoff 007-from-tester):

| Событие | Где вставить | Как |
|---------|-------------|-----|
| `view_product` | Client-wrapper карточки товара (страница `/product/[slug]`) | `useEffect(() => trackEvent('view_product', { slug, name }), [slug])` |
| `phone_click` | Header и/или Footer — `<a href="tel:...">` | `onClick={() => trackEvent('phone_click', { source: 'header' })}` |
| `whatsapp_click` | Аналогично для WhatsApp-ссылки | `onClick={() => trackEvent('whatsapp_click', { source })}` |
| `telegram_click` | Аналогично для Telegram-ссылки | `onClick={() => trackEvent('telegram_click', { source })}` |
| `one_click_submit` | `OneClickModal` — после успешного submit | `trackEvent('one_click_submit', { productId })` |
| `calc_request_submit` | `QuoteModal` — после успешного submit | `trackEvent('calc_request_submit', { productId })` |
| `cta_click` | `HeroSection` primary CTA (делается в R-006) | `trackEvent('cta_click', { source: 'hero', target: 'calculator' })` |

Дополнительно (если найдёшь подходящие места):
- `calculator_start` — первый ввод в `ProductCalculator`
- `calculator_result` — получение total в `ProductCalculator`
- `add_to_cart` — в action «в корзину» (cart store или компонент)

**ВАЖНО:** Сверься с сигнатурой `trackEvent` в `lib/analytics.ts` — какие поля принимает. Не изобретай новые типы.

**Критерий приёмки:** `grep -r "trackEvent" components/ app/` возвращает ≥7 результатов.

### Задача R-005: StickyMobileBar calculator fix (P1)

**Файл:** `components/shop/product/StickyMobileBar.tsx` (~строка 44: `price: product.price`).
**Проблема:** Для calculator-режима primary-кнопка кладёт в корзину `product.price` (стартовую), а не total из калькулятора.
**Что сделать (D-113):**

1. В `StickyMobileBar.tsx` для `pricing_mode === "calculator"`:
   - **Убрать** primary-кнопку «В корзину».
   - **Заменить на** secondary-кнопку/якорь «Рассчитать стоимость» с `onClick={() => document.getElementById('calculator')?.scrollIntoView({ behavior: 'smooth' })}`
2. Убедиться, что для `fixed` и `quote` режимов поведение НЕ изменилось.
3. **НЕ** создавать глобальный `useProductCalcStore`.

**Критерий приёмки:** В StickyMobileBar для calculator-режима нет кнопки, которая добавляет product.price в корзину.

### Задача R-006: Hero CTA → /calculator (P1)

**Файл:** `components/sections/HeroSection.tsx` (строки ~169-184).
**Проблема:** Primary CTA «Обсудить проект» → `/contacts`. Нужно → `/calculator`.
**Что сделать (D-111):**

1. Primary CTA: label → «Рассчитать стоимость», href → `/calculator`.
2. Secondary CTA: оставить как есть (портфолио).
3. Добавить `trackEvent('cta_click', { source: 'hero', target: 'calculator' })` на клик primary CTA. **Это одновременно закрывает одну точку R-003 — не дублировать.**

**Критерий приёмки:** Primary CTA ведёт на `/calculator`, при клике вызывается `trackEvent`.

### Задача R-007: PriceRange controlled component (P1)

**Файл:** `components/ui/PriceRange.tsx` (строки ~28-32).
**Проблема:** `useEffect(() => setLocal(value), [value[0], value[1]])` вызывает lint error `react-hooks/set-state-in-effect`.
**Что сделать:**

1. **Убрать** `const [local, setLocal] = useState(value)` и `useEffect` целиком.
2. Работать напрямую с controlled `value` prop:
   ```tsx
   const pctLow = ((value[0] - min) / (max - min)) * 100;
   const pctHigh = ((value[1] - min) / (max - min)) * 100;
   ```
3. `onChange` кладёт новый диапазон напрямую в родителя.
4. Если нужен throttle/debounce — это забота родителя, не PriceRange.

**Критерий приёмки:** `pnpm lint` — 0 errors (R-007 закрыт). PriceRange — чисто controlled компонент без internal state.

### Порядок работы (рекомендация)

1. R-007 (самый простой, сразу убирает lint error)
2. R-006 (простая правка HeroSection + первый trackEvent)
3. R-005 (StickyMobileBar)
4. R-002 (ProductInfo CTA — нужно найти/создать обёртки)
5. R-003 (оставшиеся 6+ точек trackEvent)

### Верификация после каждого бага

```bash
pnpm -C /c/Users/pup/Desktop/2x2/2x2-shop typecheck
pnpm -C /c/Users/pup/Desktop/2x2/2x2-shop build
pnpm -C /c/Users/pup/Desktop/2x2/2x2-shop lint
```

**Финальная верификация (все 5 багов закрыты):**
```bash
pnpm -C /c/Users/pup/Desktop/2x2/2x2-shop typecheck  # → 0 errors
pnpm -C /c/Users/pup/Desktop/2x2/2x2-shop test       # → ≥40 passed
pnpm -C /c/Users/pup/Desktop/2x2/2x2-shop build      # → green
pnpm -C /c/Users/pup/Desktop/2x2/2x2-shop lint       # → 0 errors, ≤5 warnings
grep -r "trackEvent" /c/Users/pup/Desktop/2x2/2x2-shop/components/ /c/Users/pup/Desktop/2x2/2x2-shop/app/ # → ≥7 results
grep -r "as any" /c/Users/pup/Desktop/2x2/2x2-shop/components/ /c/Users/pup/Desktop/2x2/2x2-shop/app/ # → 0 new
```

### Handoff

По завершении напиши handoff в `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/chain-20260415-215108-1-from-frontend-developer.md` по шаблону `TEMPLATE.md`:
- В разделе «Кому»: `backend-developer`
- В разделе «6. Задачи для следующего агента» кратко: «Тебе нужно закрыть R-008, R-009, R-010. Подробности в CHAIN-PLAN.md и CHAIN-INPUT.md.»
- Таблица R-002..R-007 со статусами.

## 7. Контекст для следующего агента

Что обязательно прочитать перед стартом:

- `/c/Users/pup/Desktop/WORK/1clin/CLAUDE.md` — общий брифинг проекта
- `/c/Users/pup/Desktop/WORK/1clin/agents/tasks/CHAIN-INPUT.md` — полное описание всех 8 багов с диффами
- `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/CHAIN-PLAN.md` — план цепочки
- `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/009-from-code-reviewer-to-orchestrator.md` — оригинальный баг-репорт (секции R-002, R-003, R-005, R-006, R-007)
- Этот файл (`chain-20260415-215108-from-orchestrator.md`)

## 8. Как продолжить (инструкция для пользователя)

> Открой новый диалог Claude Code и напиши:
> «Ты — субагент `frontend-developer`. Прочитай `/c/Users/pup/Desktop/WORK/1clin/.claude/agents/frontend-developer.md` и `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/chain-20260415-215108-from-orchestrator.md`, выполни задачи из handoff'а. Код в `/c/Users/pup/Desktop/2x2/2x2-shop`.»
