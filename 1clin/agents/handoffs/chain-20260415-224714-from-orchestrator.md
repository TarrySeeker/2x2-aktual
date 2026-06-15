# Отчёт о передаче работ

**От агента:** `orchestrator`
**Кому:** `frontend-developer`
**Дата:** 2026-04-15
**Этап проекта:** `05-cart-checkout` (подэтап 3.1 — Cart UI)

---

## 1. Что сделано

Orchestrator составил план, см. `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/CHAIN-PLAN.md`.

- Проанализирован CHAIN-INPUT.md с детальным ТЗ на Cart UI
- Определена цепочка: frontend-developer → tester → code-reviewer
- Scope жёстко ограничен: только UI корзины, без API/checkout/СДЭК/CDEK Pay

## 2. Артефакты (созданные/изменённые файлы)

| Файл | Что в нём |
|------|-----------|
| `agents/handoffs/CHAIN-PLAN.md` | План цепочки с декомпозицией и рисками |
| `agents/handoffs/chain-20260415-224714-order.txt` | Порядок агентов: frontend-developer → tester → code-reviewer |
| `agents/handoffs/chain-20260415-224714-from-orchestrator.md` | Этот файл — handoff для frontend-developer |

## 3. Ключевые решения

- **Решение:** Цепочка из 3 агентов (не 4, orchestrator не считается звеном исполнения).
  **Почему:** Задача чисто UI-ная, backend-developer не нужен (нет API), designer не нужен (дизайн-система уже готова, компоненты shadcn/ui есть), остальные специалисты вне scope.

- **Решение:** Frontend-developer делает ВСЮ реализацию включая EVENTS в analytics.ts.
  **Почему:** EVENTS — это 7 строк добавления ключей в объект, выносить в отдельного агента нецелесообразно.

- **Решение:** Tester пишет и unit-тесты и e2e, плюс запускает baseline.
  **Почему:** Unit-тесты cart-store — логическая часть QA. E2E — проверка интеграции. Baseline (typecheck/build/lint/test) — DoD.

## 4. Проблемы и риски

- :warning: Hydration mismatch при рендере бейджа корзины в Header — решается паттерном `mounted` state.
- :warning: E2E тесты могут не работать без seed-данных — tester должен пометить skip если нет seed'ов.
- :warning: Sheet.tsx API — frontend-developer должен прочитать файл перед использованием, убедиться что props совпадают.

## 5. ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

Ничего. Все данные для реализации Cart UI есть.

## 6. Задачи для следующего агента

**Агент: frontend-developer**
**Папка с кодом:** `/c/Users/pup/Desktop/2x2/2x2-shop`

### Обязательное чтение перед началом работы

1. Прочитай CHAIN-INPUT: `/c/Users/pup/Desktop/WORK/1clin/agents/tasks/CHAIN-INPUT.md` — **полное ТЗ** с деталями каждого компонента.
2. Прочитай существующие файлы (в указанном порядке):
   - `store/cart.ts` — Zustand store, shape финальный, НЕ менять
   - `components/ui/Sheet.tsx` — Radix Sheet, использовать для CartDrawer
   - `components/ui/Button.tsx`, `Input.tsx`, `QuantityStepper.tsx` — готовые UI-компоненты
   - `lib/analytics.ts` — EVENTS объект, добавить новые ключи
   - `lib/format.ts` — `formatPrice()` для форматирования цен
   - `components/layout/Header.tsx` — сюда добавить иконку корзины
   - `app/layout.tsx` — сюда подключить CartDrawer
   - `types/` — типы, в т.ч. `CartItemData`
3. Прочитай `components/shop/product/ProductCalculator.tsx` — как сейчас вызывается `addItem`, чтобы понять контракт.

### Задача 1: Добавить EVENTS в `lib/analytics.ts`

Добавить ключи в объект `EVENTS` (не ломая существующие):
- `cart_view`
- `cart_icon_click`
- `cart_item_remove`
- `cart_clear`
- `checkout_start`
- `promo_apply`

### Задача 2: Создать `components/shop/cart/CartEmptyState.tsx`

- `"use client"`
- Иконка/эмоджи + заголовок «Корзина пуста» + подтекст + `<Link href="/services">` primary button «Перейти в каталог»
- Стилизация: центрирование, padding, соответствие дизайн-системе (тёмная тема, glassmorphism)

### Задача 3: Создать `components/shop/cart/CartItemRow.tsx`

- `"use client"`, props: `item: CartItemData`, `compact?: boolean`
- Layout: картинка 64x64 + название + цена за единицу (`formatPrice`) + QuantityStepper (min=1) + кнопка удалить
- Итого за строку: `price * quantity` мелким шрифтом
- На изменение количества: `useCartStore().updateQuantity(productId, variantId, n)`
- На удаление: `useCartStore().removeItem(productId, variantId)` + `trackEvent(EVENTS.cart_item_remove, ...)`
- `compact` режим: уменьшенные отступы для drawer

### Задача 4: Создать `components/shop/cart/PromoCodeInput.tsx`

- `"use client"`, локальный state для ввода + error
- Статическая проверка: `"2X2"` → `setPromo('2X2', 500)`, иначе → ошибка «Промокод не найден»
- Если промо уже применён — показать «Применён: 2X2 (−500 руб.)» + кнопка «Убрать»
- `trackEvent(EVENTS.promo_apply, { code, success })`
- **TODO-комментарий** наверху: `// TODO(3.2): заменить статическую проверку на /api/promo/validate`

### Задача 5: Создать `components/shop/cart/CartSummary.tsx`

- `"use client"`
- Subtotal / Promo discount (если > 0) / Total
- `<PromoCodeInput />` внутри
- Primary button: «Оформить заказ» → `<Link href="/checkout">` + `trackEvent(EVENTS.checkout_start, ...)`. Disabled если items.length === 0
- Ghost button: «Очистить корзину» → `window.confirm` → `clearCart()` + `trackEvent(EVENTS.cart_clear, ...)`

### Задача 6: Создать `components/shop/cart/CartDrawer.tsx`

- `"use client"`, использовать `components/ui/Sheet.tsx` с `side="right"`, `className="w-full sm:max-w-md"`
- Подписка на `useCartStore(s => s.isOpen)` и `s.setOpen`
- Заголовок: «Корзина» + счётчик из `getItemsCount()`
- Тело: пусто → `<CartEmptyState />`, иначе → список `<CartItemRow compact />`
- Футер: мини-итого + «Продолжить покупки» (закрывает) + «Перейти в корзину» (`<Link href="/cart">`)
- `trackEvent(EVENTS.cart_view, { source: 'drawer' })` на открытие (один раз через useEffect на isOpen)
- Убедиться что body не скроллится при открытом drawer (Radix обычно делает это сам)

### Задача 7: Создать `app/cart/page.tsx` + `components/shop/cart/CartPageClient.tsx`

- `app/cart/page.tsx` — RSC, `export const metadata = { title: 'Корзина | 2х2' }`, рендерит `<CartPageClient />`
- `CartPageClient.tsx` — `"use client"`, двухколоночный grid на desktop (список CartItemRow слева, sticky CartSummary справа), одна колонна на mobile
- Пустое состояние: `<CartEmptyState />`

### Задача 8: Обновить `components/layout/Header.tsx`

- Добавить иконку корзины (Lucide `ShoppingCart`) с бейджем `getItemsCount()`
- Расположение: перед кнопкой «Позвонить» в desktop-nav, аналогично в mobile drawer
- Клик: `useCartStore().setOpen(true)` + `trackEvent('cart_icon_click', { source: 'header' })`
- **Hydration-safe**: `const [mounted, setMounted] = useState(false); useEffect(() => setMounted(true), [])` — бейдж рендерить только когда `mounted && count > 0`

### Задача 9: Обновить `app/layout.tsx`

- Добавить `<CartDrawer />` после `<Header />` (один раз, глобально)
- CartDrawer внутри себя `"use client"`, это нормально для RSC layout

### Критерии приёмки (Definition of Done для frontend-developer)

- [ ] `pnpm typecheck` → 0 errors
- [ ] `pnpm build` → зелёный, без новых deprecation warnings
- [ ] `pnpm lint` → 0 errors, warnings ≤ 5
- [ ] `components/shop/cart/` содержит 6 файлов: CartDrawer, CartItemRow, CartSummary, CartEmptyState, PromoCodeInput, CartPageClient
- [ ] `app/cart/page.tsx` создан
- [ ] Header имеет иконку корзины с бейджем (desktop + mobile)
- [ ] CartDrawer подключён в layout.tsx
- [ ] `lib/analytics.ts` содержит новые EVENTS ключи
- [ ] Ни одного `as any` / `as never` (grep проверить перед завершением)
- [ ] `store/cart.ts` НЕ изменён (или только jsdoc)

### Жёсткие запреты

- НЕ создавать `/app/checkout/`
- НЕ создавать API-роуты
- НЕ менять `store/cart.ts` (кроме jsdoc)
- НЕ добавлять `as any` / `as never`
- НЕ менять версии пакетов
- НЕ запускать `pnpm dev`
- НЕ коммитить в git
- НЕ расширять scope за пределы Cart UI

### По завершении

Напиши handoff-отчёт по шаблону `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/TEMPLATE.md` в файл:
`/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/chain-20260415-224714-from-frontend-developer.md`

В handoff укажи:
- Что сделано (список файлов)
- Результаты `pnpm typecheck`, `pnpm build`, `pnpm lint`
- Проблемы/риски если есть
- Задачи для tester'а: написать unit-тесты cart-store + e2e cart.spec.ts + прогнать baseline

## 7. Контекст для следующего агента

Что обязательно прочитать перед стартом:

- `/c/Users/pup/Desktop/WORK/1clin/CLAUDE.md` — общий брифинг проекта
- `/c/Users/pup/Desktop/WORK/1clin/agents/tasks/CHAIN-INPUT.md` — полное ТЗ этапа 3.1
- `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/CHAIN-PLAN.md` — план цепочки
- Этот файл (`chain-20260415-224714-from-orchestrator.md`)
- Существующие файлы в `/c/Users/pup/Desktop/2x2/2x2-shop/`: `store/cart.ts`, `components/ui/Sheet.tsx`, `components/layout/Header.tsx`, `app/layout.tsx`, `lib/analytics.ts`, `lib/format.ts`, `types/`

## 8. Как продолжить (инструкция для пользователя)

> Открой новый диалог Claude Code и напиши:
> «Ты — субагент 'frontend-developer'. Прочитай `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/chain-20260415-224714-from-orchestrator.md` и `/c/Users/pup/Desktop/WORK/1clin/agents/tasks/CHAIN-INPUT.md`, выполни все задачи из handoff'а. Код в `/c/Users/pup/Desktop/2x2/2x2-shop`.»
