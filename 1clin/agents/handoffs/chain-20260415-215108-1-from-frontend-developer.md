# Отчёт о передаче работ

**От агента:** `frontend-developer`
**Кому:** `backend-developer`
**Дата:** 2026-04-15
**Этап проекта:** Stage 2.5 fix-sweep (R-002, R-003, R-005, R-006, R-007)

---

## 1. Что сделано

Закрыты все 5 frontend-багов (R-002, R-003, R-005, R-006, R-007):

- **R-002 (P0):** Создал `OneClickCtaButton.tsx` и `QuoteCtaButton.tsx` — два `"use client"` компонента-обёртки. Добавил их в `ProductInfo.tsx` (RSC) после блока PriceTag. Desktop теперь показывает «Купить в 1 клик» для `fixed` и «Заказать расчёт» для `quote`.
- **R-003 (P0):** Внедрил `trackEvent` в 12 точках по 8 компонентам: `view_product`, `phone_click` (header ×2, footer ×1, cta_section ×2), `one_click_submit`, `calc_request_submit`, `cta_click`, `calculator_start`, `calculator_result`, `add_to_cart`.
- **R-005 (P1):** StickyMobileBar для `calculator` режима — изменил label на «Рассчитать стоимость», кнопка теперь outline (secondary) вместо filled primary. Поведение (scroll к калькулятору) уже было корректным.
- **R-006 (P1):** HeroSection primary CTA → `href="/calculator"`, label «Рассчитать стоимость», добавлен `trackEvent('cta_click', ...)`. Исправлен Button.tsx — onClick теперь передаётся в Link.
- **R-007 (P1):** PriceRange переписан как fully controlled — убраны `useState`, `useEffect`, `commit`. Lint error `react-hooks/set-state-in-effect` устранён.

## 2. Артефакты (созданные/изменённые файлы)

| Файл | Что в нём |
|------|-----------|
| `components/ui/PriceRange.tsx` | R-007: полный рефакторинг, убраны local state и useEffect |
| `components/ui/Button.tsx` | R-006 dep: onClick передаётся в Link |
| `components/ui/TrackedLink.tsx` | **NEW** R-003: клиентский `<a>` с trackEvent для серверных компонентов |
| `components/sections/HeroSection.tsx` | R-006: CTA → `/calculator` + trackEvent |
| `components/sections/CtaSection.tsx` | R-003: phone_click в desktop и mobile ссылках |
| `components/shop/product/ProductInfo.tsx` | R-002: импорт и рендер CTA кнопок по pricing_mode |
| `components/shop/product/OneClickCtaButton.tsx` | **NEW** R-002: «Купить в 1 клик» для fixed-режима |
| `components/shop/product/QuoteCtaButton.tsx` | **NEW** R-002: «Заказать расчёт» для quote-режима |
| `components/shop/product/ProductViewTracker.tsx` | **NEW** R-003: view_product event через useEffect |
| `components/shop/product/StickyMobileBar.tsx` | R-005: label + outline стиль для calculator |
| `components/shop/product/ProductCalculator.tsx` | R-003: calculator_start, calculator_result, add_to_cart |
| `components/shop/modals/OneClickModal.tsx` | R-003: one_click_submit после успешной заявки |
| `components/shop/modals/QuoteModal.tsx` | R-003: calc_request_submit после успешной заявки |
| `components/layout/Header.tsx` | R-003: phone_click (desktop + mobile) |
| `components/layout/Footer.tsx` | R-003: phone_click через TrackedLink |
| `app/product/[slug]/page.tsx` | R-003: ProductViewTracker на странице товара |

## 3. Ключевые решения

- **D-121:** `TrackedLink` — клиентский компонент для Footer (серверного). Footer остаётся RSC, трекинг инкапсулирован.
- **D-122:** Button.tsx — onClick пробрасывается в Link (был баг: игнорировался при href).
- **D-123:** `cta_click` использован как string literal, не добавлен в EVENTS (чтобы не менять analytics.ts с 10 тестами).

## 4. Проблемы и риски

- ⚠️ `whatsapp_click` и `telegram_click` — НЕ внедрены. В текущем коде нет WhatsApp/Telegram ссылок ни в одном компоненте. Когда клиент предоставит соцсети — добавить TrackLink/onClick.
- ⚠️ `cta_click` не в EVENTS — может быть проблемой для строгих типов. Решение: добавить в EVENTS при настройке аналитики.
- ⚠️ `test.fixme` в e2e тестах (analytics-wiring.spec.ts и product-cta.spec.ts) — НЕ трогал, это задача tester'а.

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

Ничего. Все задачи выполнены без блокеров.

## 6. Задачи для следующего агента

**Агент:** `backend-developer`
**Папка с кодом:** `/c/Users/pup/Desktop/2x2/2x2-shop`
**Документация:** `/c/Users/pup/Desktop/WORK/1clin`

Тебе нужно закрыть **R-008, R-009, R-010**. Подробности — в CHAIN-PLAN.md и CHAIN-INPUT.md.

### R-008: Убрать `as never` из 5 мест API-роутов (P1)

**Файлы (подтверждено grep):**
- `app/api/contact/route.ts:41` — `.insert({...} as never)`
- `app/api/cdek/webhook/route.ts:136,144` — `.update(updates as never)`, `.insert({...} as never)`
- `app/api/leads/quote/route.ts:62` — `.insert({...} as never)`
- `app/api/leads/one-click/route.ts:83` — `.insert({...} as never)`

**Как фиксить (по убыванию красоты):**
1. Создать helper-тип `type InsertRow<T extends keyof Database['public']['Tables']> = Database['public']['Tables'][T]['Insert']` и кастить в него.
2. Если не работает — `as unknown as SupabaseClient<Database>` локально (как в `lib/supabase/server.ts:52`).
3. В крайнем случае — `as unknown as Database['public']['Tables']['<table>']['Insert']`.

**Категорически нельзя:** `as any`. **Не трогать** `types/database.ts`.

**Критерий приёмки:** `grep -r "as never" app/api/` → 0 результатов. `pnpm typecheck` → 0 errors.

### R-009: contact/route.ts 500 → 400 на невалидный JSON (P1)

**Файл:** `app/api/contact/route.ts:22-53`
**Проблема:** Вся функция в одном `try`, `await request.json()` бросает SyntaxError → catch отвечает 500.
**Фикс:** Выделить отдельный try для `await request.json()`, вернуть 400 с `{ error: 'Invalid JSON' }`. Паттерн уже есть в `app/api/leads/one-click/route.ts` и `app/api/leads/quote/route.ts` — скопировать оттуда.

**Критерий приёмки:** Невалидный JSON → Response 400 `{ error: 'Invalid JSON' }`, не 500.

### R-010: middleware deprecated → proxy (P1)

**Файл:** `middleware.ts` в корне проекта.
**Проблема:** Next.js 16.2.3 warning: `The "middleware" file convention is deprecated. Please use "proxy" instead.`
**Фикс:** Переименовать `middleware.ts` → `proxy.ts`. Обновить импорт из `lib/supabase/middleware.ts` если нужно (helper можно не переименовывать).
**Если ломается** — откатить и записать в DECISIONS.md как «отложено до Next 17 migration» (D-124).

**Критерий приёмки:** `pnpm build` не выводит warning про middleware.

### Верификация после работы

```bash
pnpm -C /c/Users/pup/Desktop/2x2/2x2-shop typecheck  # → 0 errors
pnpm -C /c/Users/pup/Desktop/2x2/2x2-shop test       # → ≥40 passed
pnpm -C /c/Users/pup/Desktop/2x2/2x2-shop build      # → green, no middleware warning
pnpm -C /c/Users/pup/Desktop/2x2/2x2-shop lint       # → 0 errors, ≤5 warnings
grep -r "as never" /c/Users/pup/Desktop/2x2/2x2-shop/app/api/ # → 0
grep -r "as any" /c/Users/pup/Desktop/2x2/2x2-shop/app/api/   # → 0
```

## 7. Контекст для следующего агента

Что обязательно прочитать перед стартом:

- `/c/Users/pup/Desktop/WORK/1clin/CLAUDE.md` — общий брифинг проекта
- `/c/Users/pup/Desktop/WORK/1clin/agents/tasks/CHAIN-INPUT.md` — полное описание всех 8 багов
- `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/CHAIN-PLAN.md` — план цепочки
- `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/chain-20260415-215108-from-orchestrator.md` — handoff от orchestrator'а
- Этот файл (`chain-20260415-215108-1-from-frontend-developer.md`)

### Baseline после frontend-developer

| Check | Результат |
|-------|-----------|
| typecheck | 0 errors ✅ |
| test | 40/40 passed ✅ |
| build | green ✅ (middleware warning = R-010, твоя задача) |
| lint | 0 errors, 5 warnings ✅ (без изменений с baseline) |
| trackEvent в components/ | 12 call sites, 8 файлов ✅ |
| as any в components/ | 0 ✅ |

### Статус багов

| Баг | Status | Агент |
|-----|--------|-------|
| R-002 | ✅ CLOSED | frontend-developer |
| R-003 | ✅ CLOSED | frontend-developer |
| R-005 | ✅ CLOSED | frontend-developer |
| R-006 | ✅ CLOSED | frontend-developer |
| R-007 | ✅ CLOSED | frontend-developer |
| R-008 | ⏳ TODO | → backend-developer |
| R-009 | ⏳ TODO | → backend-developer |
| R-010 | ⏳ TODO | → backend-developer |

## 8. Как продолжить (инструкция для пользователя)

> Открой новый диалог Claude Code и напиши:
> «Ты — субагент `backend-developer`. Прочитай `/c/Users/pup/Desktop/WORK/1clin/.claude/agents/backend-developer.md` и `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/chain-20260415-215108-1-from-frontend-developer.md`, выполни задачи R-008, R-009, R-010. Код в `/c/Users/pup/Desktop/2x2/2x2-shop`.»
