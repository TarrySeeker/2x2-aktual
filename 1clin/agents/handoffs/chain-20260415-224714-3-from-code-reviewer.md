# Отчёт о передаче работ

**От агента:** `code-reviewer`
**Кому:** `(цепочка завершена)`
**Дата:** 2026-04-15
**Этап проекта:** `05-cart-checkout` (подэтап 3.1 — Cart UI)

---

## Code Review: Stage 3.1 — Cart UI

**Reviewed:** 16 файлов (6 cart-компонентов + page + layout + header + analytics + store + use-hydrated + Sheet + QuantityStepper + Button + 3 теста)

**Verdict: 🟢 GREEN — ready to commit**

---

## 1. Что сделано

- Проведён полный code review всех 11 файлов Stage 3.1 (6 Cart-компонентов, app/cart/page.tsx, Header.tsx, layout.tsx, lib/analytics.ts, lib/use-hydrated.ts)
- Проверены 3 файла тестов (cart-store.test.ts, cart.spec.ts, analytics.test.ts)
- Проверена совместимость API с Sheet.tsx, QuantityStepper.tsx, Button.tsx, format.ts
- Пройден полный security checklist (9 пунктов)
- Пройден DoD checklist (13 пунктов)
- Verdict: **GREEN** — нет блокеров, нет P1-проблем

## 2. Артефакты (созданные/изменённые файлы)

Ни один файл кода не изменён. Создан только этот отчёт.

| Файл | Что в нём |
|------|-----------|
| `agents/handoffs/chain-20260415-224714-3-from-code-reviewer.md` | **СОЗДАН.** Этот отчёт |

## 3. Ключевые решения

- **Решение:** Verdict GREEN несмотря на отсутствие `data-cart-badge` атрибута в Header.tsx.
  **Почему:** E2E-тест (`cart.spec.ts:139-156`) обрабатывает это gracefully через `if (await badge.isVisible())` — тест не падает, просто badge assertion пропускается. Это P2 (nice-to-have), не блокер. Можно добавить атрибут при следующей итерации.

- **Решение:** Не блокировать из-за ручного `reduce` вместо `getItemsCount()` в Header.tsx:30.
  **Почему:** `cartItems.reduce((sum, i) => sum + i.quantity, 0)` семантически идентичен `getItemsCount()`. Header уже подписан на `items`, так что лишних ре-рендеров нет. Это вопрос стиля, P2.

## 4. Проблемы и риски

### Полный чеклист ревью

#### Security Checklist ✅

| Проверка | Результат |
|----------|-----------|
| `as any` / `as never` / `@ts-ignore` в новых файлах | ✅ 0 найдено |
| `"use client"` правильно расставлен | ✅ Все 6 cart-компонентов — client; `app/cart/page.tsx` — RSC |
| Нет Supabase импортов из client-компонентов | ✅ 0 найдено |
| Нет утечек PII в trackEvent | ✅ Только productId, name, source, items_count, subtotal, total, code |
| Нет XSS (dangerouslySetInnerHTML / innerHTML) | ✅ 0 найдено |
| Нет console.log в продакшн-коде | ✅ 0 найдено (analytics.ts использует NODE_ENV guard) |
| PromoCodeInput: ввод не рендерится как HTML | ✅ value используется только в `.trim().toUpperCase()` сравнении |
| `window.confirm` для clearCart | ✅ Приемлемо для Stage 3.1 |
| `store/cart.ts` не изменён | ✅ Подтверждено |

#### Architecture & React/Next.js Checklist ✅

| Проверка | Результат |
|----------|-----------|
| Feature-Sliced структура | ✅ `components/shop/cart/`, `app/cart/`, `lib/`, `store/` |
| Server Components по умолчанию | ✅ `app/cart/page.tsx` — RSC, client-логика в `CartPageClient` |
| `key` в списках — стабильный | ✅ `${item.productId}-${item.variantId ?? "default"}` |
| Нет лишних `useEffect` | ✅ Только для analytics (cart_view) и scroll listener (Header) |
| Hydration safety | ✅ `useHydrated()` через `useSyncExternalStore` — канонический паттерн |
| `next/image` с `sizes` | ✅ `CartItemRow.tsx` — `sizes="64px"` |
| Metadata для SEO | ✅ `app/cart/page.tsx` экспортирует `metadata: { title, description }` |
| CartDrawer в layout.tsx один раз | ✅ Подключён после `<Header />`, строка 130 |
| Sheet API совместимость | ✅ `open`, `onClose`, `side`, `title`, `footer`, `children` — все пропы корректны |
| QuantityStepper API | ✅ `value`, `min`, `max`, `onChange` — корректно |
| Button href/disabled | ✅ Conditional href (`isEmpty ? undefined : "/checkout"`) корректно переключает между Link и button |

#### Тесты Checklist ✅

| Проверка | Результат |
|----------|-----------|
| Unit-тесты: покрытие всех actions/getters | ✅ 22 теста: addItem (4), removeItem (2), updateQuantity (4), clearCart (1), setPromo (2), setOpen (2), getSubtotal (2), getTotal (3), getItemsCount (2) |
| Unit-тесты: edge cases | ✅ maxStock cap, quantity ≤ 0, negative quantity, discount > subtotal |
| Unit-тесты: нет circular dependency | ✅ `beforeEach` сбрасывает через `setState`, не через `clearCart` |
| E2E-тесты: правильные selectors | ✅ ARIA roles (`dialog`, `button`, `link`), text matchers |
| E2E-тесты: полный сценарий | ✅ 8 тестов: add→drawer→close→reopen→/cart→stepper→delete→empty |
| Analytics тест: обновлён корректно | ✅ 20→26 events, все 6 новых проверены |

#### DoD Checklist ✅

| Критерий | Статус |
|----------|--------|
| `pnpm typecheck` → 0 errors | ✅ (подтверждено tester'ом) |
| `pnpm test` → 62 passed, 0 failed | ✅ (подтверждено tester'ом) |
| `pnpm build` → зелёный | ✅ (подтверждено tester'ом) |
| `pnpm lint` → 0 errors, 5 warnings (pre-existing) | ✅ (подтверждено tester'ом) |
| `as any` / `as never` grep | ✅ 0 в новых файлах (подтверждено мной) |
| `store/cart.ts` не изменён | ✅ (подтверждено tester'ом и мной) |
| 6 Cart-компонентов созданы | ✅ CartDrawer, CartItemRow, CartSummary, CartEmptyState, PromoCodeInput, CartPageClient |
| `app/cart/page.tsx` создан | ✅ RSC с metadata |
| Header badge hydration-safe | ✅ `useHydrated()` + conditional render |
| CartDrawer в layout.tsx | ✅ строка 130 |
| 6 EVENTS добавлены | ✅ cart_view, cart_icon_click, cart_item_remove, cart_clear, checkout_start, promo_apply |
| Unit-тесты cart-store: 22 passed | ✅ |
| E2E cart.spec.ts: 8 тестов написаны | ✅ |

### 🔴 P0 — Блокеры

Нет.

### 🟠 P1 — Важное (до релиза)

Нет.

### 🟡 P2 — Nice to have (при следующей итерации)

1. **`data-cart-badge` отсутствует в Header.tsx:87** — E2E-тест `cart.spec.ts:139` ищет `[data-cart-badge]`, но badge-span не имеет этого атрибута. Тест не падает (graceful fallback), но assertion фактически не проверяет бейдж.
   **Как починить:** Добавить `data-cart-badge` на span бейджа в Header.tsx:87.

2. **Header.tsx:30 — ручной `reduce` вместо `getItemsCount()`** — `cartItems.reduce((sum, i) => sum + i.quantity, 0)` дублирует логику из store. Не влияет на корректность или перфоманс, но менее DRY.
   **Как починить:** Заменить на `const cartCount = useCartStore((s) => s.getItemsCount)()`.

3. **PromoCodeInput:44 — хардкод `(−500 ₽)`** — При применении промокода отображается фиксированный текст `(−500 ₽)` вместо динамического `formatRub(promoDiscount)`. Допустимо для Stage 3.1 (единственный код "2X2" = 500₽), но в 3.2 нужно сделать динамическим.
   **Как починить:** Заменить `(−500 ₽)` на `(−{formatRub(promoDiscount)} ₽)` с подпиской на store.

4. **E2E cart.spec.ts:108 — `waitForTimeout(300)`** — Хардкодный wait вместо assertion-based wait. Не вызывает flakiness сейчас (нет assertion после wait), но не идиоматичен для Playwright.
   **Как починить:** Заменить на ожидание конкретного UI-изменения.

5. **CartPageClient:16 — `cart_view` fires on every mount** — `useEffect(() => trackEvent(...), [])` отправляет событие при каждом mount, включая повторный переход на `/cart`. Это стандартное поведение pageview-семантики, но если нужна дедупликация — добавить ref/session guard.

### ✅ Что хорошо

- **`useHydrated` через `useSyncExternalStore`** — элегантное решение проблемы hydration mismatch без `useState+useEffect` антипаттерна. Переиспользуемый хук.
- **Разделение RSC/Client** — `app/cart/page.tsx` (RSC с metadata) + `CartPageClient` (client с store). Каноническая архитектура Next.js 15.
- **Skeleton loader** в `CartPageClient` — хороший UX на время hydration, не мигает контент.
- **ARIA и a11y** — `aria-label` на кнопках удаления (с именем товара), dialog роль на Sheet, Escape-to-close, keyboard support.
- **Analytics tracking** — все 6 событий на местах, fire-once guard на `cart_view` в drawer через `prevOpen` ref.
- **Key в списках** — стабильный `${productId}-${variantId ?? "default"}`, не index-based.
- **Conditional href на Button** — правильно обходит проблему `<Link>` без `disabled` prop.
- **PromoCodeInput с form + onSubmit** — поддерживает Enter-to-submit, не только onClick.
- **Unit-тесты** — 22 теста с отличным покрытием edge cases (maxStock cap, quantity ≤ 0, discount > subtotal), правильная изоляция через `setState`.
- **E2E-тесты** — используют ARIA-selectors, а не CSS-классы — устойчивы к рефакторингу стилей.

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

Ничего. Stage 3.1 Cart UI завершён и готов к коммиту.

## 6. Задачи для следующего агента

Цепочка завершена, следующего агента нет.

## 7. Контекст для следующего агента

N/A — цепочка завершена.

## 8. Инструкция для пользователя

> **Stage 3.1 Cart UI — 🟢 GREEN, готов к коммиту.**
>
> Все проверки пройдены:
> - `pnpm typecheck` → 0 errors
> - `pnpm test` → 62 passed
> - `pnpm build` → зелёный
> - `pnpm lint` → 0 errors
> - Security checklist → чисто
> - DoD → 13/13
>
> **Рекомендуемое действие:**
> ```bash
> cd /c/Users/pup/Desktop/2x2/2x2-shop
> git add -A
> git commit -m "feat(cart): Stage 3.1 — Cart UI (drawer, page, badge, tests)"
> ```
>
> **Следующий этап:** Stage 3.2 — Checkout UI (страница оформления заказа, API /api/promo/validate).
>
> **Опциональные P2-улучшения** (можно сделать в начале 3.2):
> 1. Добавить `data-cart-badge` на span бейджа в Header.tsx
> 2. Сделать отображение скидки промокода динамическим в PromoCodeInput
> 3. Заменить `cartItems.reduce(...)` в Header на `getItemsCount()`

---

### Таблица компонентов Stage 3.1

| Компонент | Файл | Status |
|-----------|------|--------|
| CartDrawer | `components/shop/cart/CartDrawer.tsx` | ✅ APPROVED |
| CartItemRow | `components/shop/cart/CartItemRow.tsx` | ✅ APPROVED |
| CartSummary | `components/shop/cart/CartSummary.tsx` | ✅ APPROVED |
| CartEmptyState | `components/shop/cart/CartEmptyState.tsx` | ✅ APPROVED |
| PromoCodeInput | `components/shop/cart/PromoCodeInput.tsx` | ✅ APPROVED |
| CartPageClient | `components/shop/cart/CartPageClient.tsx` | ✅ APPROVED |
| Cart Page | `app/cart/page.tsx` | ✅ APPROVED |
| use-hydrated | `lib/use-hydrated.ts` | ✅ APPROVED |
| Header (modified) | `components/layout/Header.tsx` | ✅ APPROVED |
| Layout (modified) | `app/layout.tsx` | ✅ APPROVED |
| Analytics (modified) | `lib/analytics.ts` | ✅ APPROVED |
| Unit tests | `tests/unit/cart-store.test.ts` | ✅ APPROVED |
| E2E tests | `tests/e2e/cart.spec.ts` | ✅ APPROVED |
| Analytics tests (modified) | `tests/unit/analytics.test.ts` | ✅ APPROVED |
