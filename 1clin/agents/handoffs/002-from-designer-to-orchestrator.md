# Отчёт о передаче работ

**От агента:** `designer`
**Кому:** `frontend-developer` (следующий в цепочке Этапа 2, звено 003)
**Дата:** 2026-04-15
**Этап проекта:** `Этап 2 — Каталог / Карточка товара / Калькулятор (звено 002)`

---

## 1. Что сделано

- **Расширена `docs/design-system.md` в `2x2-shop`** — добавлены разделы 17–22 с полной спекой каталога, карточки товара, калькулятора, модалок и анимаций. Разделы 1–16 (фундамент Этапа 1) не трогал.
- **Создан `docs/screens.md`** — макеты всех экранов Этапа 2: `/catalog` (desktop + mobile), `/product/[slug]` (с тремя вариантами по `pricing_mode`), FilterSheet, пустые состояния, overlay-компоненты, skeleton-состояния, a11y-чеклисты.
- **Создан `docs/flows.md`** — 12 пользовательских флоу (купить визитки, заказать баннер, заказать стелу, сравнить цены через фильтры, купить в 1 клик, глубокий SEO-заход, калькулятор с нестандартными размерами), keyboard-nav, analytics events, что тестировать.
- **Добавлены 8 решений D-090…D-097 в `DECISIONS.md`** — ключевые дизайнерские решения Этапа 2.
- **Добавлен блок P2 designer'а в `USER-ACTIONS.md`** — 7 пунктов (#37–#43) для уточнения у заказчика.
- **API-контракты синхронизированы** с RPC из 001-handoff (`list_products`, `get_product_facets`, `get_related_products`, `calculate_product_price`, `get_category_tree`) — в спеках компонентов явно указано, какой RPC дёргать.
- **Принято решение** опираться на уже существующий каркас `2x2-shop/components/ui/*` (Yna `Button`, `Card`, `Badge`, `Accordion`, `SectionTitle`, `AnimatedSection`) — не ломать, только расширять variant'ами.

---

## 2. Артефакты (созданные/изменённые файлы)

| Файл | Что в нём |
|------|-----------|
| `C:\Users\pup\Desktop\2x2\2x2-shop\docs\design-system.md` | **Расширен** разделами 17 (Каталог), 18 (Карточка товара), 19 (OneClickModal), 20 (QuoteModal), 21 (чеклист компонентов), 22 (анимации) |
| `C:\Users\pup\Desktop\2x2\2x2-shop\docs\screens.md` | **Новый**. Макеты `/catalog`, `/product/[slug]`, FilterSheet, пустые состояния, overlay, skeleton, a11y |
| `C:\Users\pup\Desktop\2x2\2x2-shop\docs\flows.md` | **Новый**. 12 пользовательских флоу, keyboard-nav, analytics events, что тестировать |
| `agents/handoffs/DECISIONS.md` | **+8 решений** (D-090 … D-097) в секции «Этап 2 — Каталог» |
| `agents/handoffs/USER-ACTIONS.md` | **+7 пунктов** (#37–#43) в P2 от designer'а |
| `agents/handoffs/002-from-designer-to-orchestrator.md` | этот отчёт |

**Код НЕ писал** — designer не пишет .tsx (по инструкции в `.claude/agents/designer.md`), только спеки для frontend-developer'а.

---

## 3. Ключевые решения

### D-090: ProductCard фиксированной высоты 420 px
**Почему:** Yna уже зафиксировал `rounded-2xl + shadow-sm`. Фиксированная высота нужна, чтобы grid не прыгал при разной длине названий (от 8 до 40+ символов). Length varies widely в нише рекламных услуг.
**Применение:** frontend рендерит `CatalogGrid` где каждая карточка = `min-h-[420px]`, `line-clamp-2` на заголовке.

### D-091: Единый brand-orange для всех CTA карточки товара, варьируется только текст/вариант
**Почему:** Один визуальный якорь «оранжевая кнопка = действие». `fixed`/`calculator` → primary orange, `quote` → outline orange (менее агрессивно, т.к. «не готовая цена, нужно общение»).
**Применение:** `ProductCard.tsx` и `ProductInfo.tsx` используют один и тот же `<Button variant="primary|outline">`.

### D-092: Категории как горизонтальные Chips сверху, а не в sidebar
**Почему:** У конкурентов категории прячутся в sidebar и теряются. Chips — быстрый визуальный переключатель. В sidebar оставляем только уточнения (цена, режим оплаты, характеристики).
**Применение:** `CategoryChips.tsx` под Hero каталога, `FilterSidebar.tsx` **без** группы «Категории».

### D-093: Калькулятор — единый универсальный движок
**Почему:** 4 типа формул → 4 UI-сценария, но логика «параметры → debounced API → live-цена» одна и та же. Отдельные компоненты = копипаста.
**Применение:** `ProductCalculator.tsx` читает `calculator_config.fields[]`, дочерний `CalculatorField.tsx` рендерит нужный инпут (`radio|number|slider|stepper`) и zod schema генерится из конфига.

### D-094: Sticky mobile bottom bar на карточке товара
**Почему:** На мобиле CTA уходит за экран при скролле на описание. Baymard research — +20% к конверсии мобильных добавлений в корзину.
**Применение:** `StickyMobileBar.tsx`, `fixed bottom-0 inset-x-0 z-40`, показывается при `scroll > 300 px`, скрывается при клике.

### D-095: Пагинация SSR, не infinite scroll
**Почему:** SEO — каждая страница = отдельный URL в sitemap. Infinite scroll ломает scroll-restoration при возврате. 24 товара на странице (50/24 = 2–3 страницы, достаточно).
**Применение:** `CatalogPagination.tsx` + `?page=N` query-param.

### D-096: ProductGallery через Embla (уже в Yna), без lightbox на мобиле
**Почему:** Embla в зависимостях — не добавляем новое. Lightbox на мобиле избыточен (полная ширина = и так фуллскрин). Магнифайер-лупа отложена до реальных HD фото (Этап 4).
**Применение:** `ProductGallery.tsx` — Embla на мобиле, main+thumbs на десктопе, Radix Dialog lightbox только `≥lg`.

### D-097: OneClickModal и QuoteModal — две отдельные модалки
**Почему:** OneClick — 3-секундный submit (Имя + Телефон). Quote — осознанная заявка с параметрами, файлами, комментарием. Разные цели, разный UX. Объединённый вариант превратился в «огромную модалку с if'ами».
**Применение:** Две компонента в `components/shop/modals/`, два экшена в UI store, два API-эндпоинта (`/api/leads`, `/api/quote`).

---

## 4. Проблемы и риски

- ⚠️ **Unsplash-заглушки везде.** Карточки каталога визуально «живые», но это stock-фото. Когда клиент пришлёт реальные работы (USER-ACTIONS #37) — нужно менять `seed.sql` и, возможно, подрезать кроп/композицию. Сейчас aspect-[4/3] `object-cover` — работает для любых фото.

- ⚠️ **7 категорий vs 6 в брифинге.** Database-architect оставил 7 (D-087), designer использует это число в `CategoryChips`. Если клиент категорически хочет 6 — объединить «Световые буквы» и «Вывески» в фильтре UI (БД оставить как есть). USER-ACTIONS #41.

- ⚠️ **Shadcn/ui зависимости.** Designer планирует точечно добавить `Sheet`, `Dialog`, `Tabs`, `Slider`, `Checkbox`, `RadioGroup`, `Select` — это ~7 новых deps. Альтернатива — писать всё на Radix Primitives (уже в пакете), но +1-2 дня frontend-разработки. USER-ACTIONS #43.

- ⚠️ **Scroll-restoration при возврате из карточки в каталог.** Сейчас теряется scroll-позиция. Решение — `Zustand catalog.lastScrollY` или `history.scrollRestoration`. Не критично для Этапа 2, но в фидбеке пользователя всплывёт. Откладываю на Этап 4.

- ⚠️ **Калькулятор loading flicker.** При debounced 300 ms + latency 200 ms пользователь может увидеть «мигание» цены. Решил через: (1) анимация `scale: [1, 1.08, 1]` при успехе, (2) не убираем старую цену до прихода новой. Если на реальных данных будет плохо — frontend-developer добавит skeleton placeholder.

- ⚠️ **ProductGallery zoom.** Простой `hover:scale-110` — не «настоящий» magnifier-loupe. Для премиум-сегмента (вывески, фасады) клиент может захотеть лупу с детализацией. Это Этап 4. Сейчас — достаточно.

- ⚠️ **Темная тема.** D-059 зафиксировал `forcedTheme="light"` на витрине. Каталог и карточка рассчитаны только на light mode. Если клиент попросит dark — придётся отдельно прорабатывать палитру для «чернильного» варианта Yna (п. 10.2 design-system.md уже даёт намётки).

- ⚠️ **Нет прямого доступа к Bash в 2x2-shop.** Из-за sandbox'а bash работает только в `1clin`. Для чтения/записи `.md` в `2x2-shop\docs\` — Read/Write напрямую, это работает. Но если frontend-developer захочет `pnpm dev` прямо из этого диалога — не получится, нужен отдельный терминал.

---

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

Блокеров нет. Все решения приняты самостоятельно, проект идёт на моках.
Но для полноценного запуска Этапа 2 нужны ответы на:

- [ ] **P2:** реальные фото товаров (хотя бы по 1 на категорию) — USER-ACTIONS #37
- [ ] **P2:** подтвердить флоу OneClick (SLA 15 минут?) — USER-ACTIONS #38
- [ ] **P2:** подтвердить поля QuoteModal (нужны ли ИНН, адрес объекта?) — USER-ACTIONS #39
- [ ] **P2:** OK ли фиксированная высота карточки 420 px — USER-ACTIONS #40
- [ ] **P2:** 7 или 6 категорий? — USER-ACTIONS #41
- [ ] **P2:** OK ли sticky mobile bottom bar — USER-ACTIONS #42
- [ ] **P2:** OK ли добавить shadcn/ui точечно — USER-ACTIONS #43

Все они добавлены в `USER-ACTIONS.md` секция «P2 от designer (Этап 2)».

---

## 6. Задачи для следующего агента (`frontend-developer`)

**Главное:** реализовать `/catalog`, `/product/[slug]`, калькулятор в стиле Yna в папке `/c/Users/pup/Desktop/2x2/2x2-shop`. Спеки лежат в `2x2-shop/docs/design-system.md` (разделы 17–22), `docs/screens.md`, `docs/flows.md`.

### 6.1 Страницы

1. **`app/catalog/page.tsx`** — SSR, читает query-params → вызывает `list_products` RPC. В `2x2-shop` используется `app/` без `(shop)` wrapper — учти это, не копируй слепо из 2x2-My.
   - `app/catalog/loading.tsx` — skeleton (см. screens.md п. 6.1)
   - `app/catalog/error.tsx` — error boundary с кнопкой «Обновить»
2. **`app/product/[slug]/page.tsx`** — SSR + `generateMetadata` (SEO делает seo-specialist, твоё дело — скелет + передача product в компоненты).

### 6.2 Новые компоненты (все в `components/shop/catalog/` и `components/shop/product/`)

Порядок реализации (от простого к сложному):
1. `PriceTag.tsx` — форматирование RUB (`Intl.NumberFormat('ru-RU')`) + 3 режима (`fixed` → «1 700 ₽», `calculator` → «от 1 700 ₽», `quote` → «По запросу»)
2. `ProductCard.tsx` — см. design-system п. 17.3. Высота 420 px, `rounded-2xl`, hover lift. Для референса функционала — `2x2-My/src/features/catalog/components/ProductCard.tsx`, но визуал подгони под Yna (`text-brand-orange`, Manrope/Rubik, `[0.22,1,0.36,1]` easing).
3. `CategoryChips.tsx` — см. п. 17.6. Горизонтальный scroll на мобиле, `flex-wrap` на десктопе.
4. `CatalogGrid.tsx` — responsive grid обёртка над `ProductCard`. Stagger анимация через framer-motion.
5. `CatalogToolbar.tsx` — count + Radix Select для сортировки. Варианты: `popular | price_asc | price_desc | newest` (строки из `list_products` RPC).
6. `CatalogPagination.tsx` — 5-кнопочная (`‹ 1 … 5 6 7 … 10 ›`), `?page=N`.
7. `FilterSidebar.tsx` (desktop sticky `top-24`) и `FilterSheet.tsx` (mobile Radix Sheet). Состав фильтров: цена (Slider), режим оплаты (3 Checkbox), характеристики (3 Checkbox). См. п. 17.4.
8. `CatalogEmpty.tsx` — пустое состояние (см. п. 17.7).
9. `ProductGallery.tsx` — Embla (уже в deps) + thumbnails + `hover:scale-110`. На мобиле — full-width swipe с dots. На `≥lg` — клик открывает Radix Dialog lightbox.
10. `ProductInfo.tsx` — правая колонка карточки товара (overline, h1, rating, PriceTag, short description, calculator slot, CTAs, trust list).
11. `ProductCalculator.tsx` + `CalculatorField.tsx` — **универсальный движок**, читает `calculator_config.fields[]`. См. п. 18.4 для всех 4 типов формул.
12. `ProductTabs.tsx` — Radix Tabs на десктопе, Accordion на мобиле. 4 таба: Описание / Характеристики / Отзывы / Доставка.
13. `RelatedProducts.tsx` — 4 `ProductCard` из `get_related_products` RPC.
14. `StickyMobileBar.tsx` — fixed bottom mobile bar, появляется при `scroll > 300`. См. п. 18.7.
15. `OneClickModal.tsx` — см. п. 19.
16. `QuoteModal.tsx` — см. п. 20.
17. `Breadcrumbs.tsx` — простая хлебная крошка, JSON-LD BreadcrumbList делает seo-specialist.

### 6.3 Расширения Yna-компонентов

- `components/ui/Badge.tsx` — добавить variant `success` (green), `danger` (red), `info` (blue). Сохранить существующий API.
- `components/ui/Button.tsx` — убедиться, что есть `outline` variant. Если нет — добавить (border-brand-orange, bg-transparent, hover fill).

### 6.4 Shadcn/ui — **ставить точечно** (D-043/custom)

Эти Radix-обёртки нужны и в репе Yna их ещё нет:
- `components/ui/Sheet.tsx` — Radix Dialog + slide-in from bottom/right
- `components/ui/Dialog.tsx` — базовая модалка
- `components/ui/Tabs.tsx` — Radix Tabs
- `components/ui/Select.tsx` — Radix Select
- `components/ui/Slider.tsx` — Radix Slider (для цены и per_length)
- `components/ui/Checkbox.tsx` — Radix Checkbox
- `components/ui/RadioGroup.tsx` — Radix RadioGroup (для калькулятора визиток)
- `components/ui/Input.tsx` — обычный input с нашими токенами
- `components/ui/QuantityStepper.tsx` — -/+/число

**Каждый shadcn-компонент** — адаптировать под наши токены (`rounded-lg`, `font-sans`, `border-[var(--color-border)]`, `focus-visible:ring-brand-orange`). НЕ копировать дефолтные `bg-background`/`text-foreground`.

### 6.5 API-контракты (из 001-handoff + design-system п. 21)

Компоненты вызывают **только эти роуты** (backend-developer напишет их в звене 004):

```
POST /api/products/list           → list_products RPC
GET  /api/categories              → get_category_tree RPC
GET  /api/products/facets         → get_product_facets RPC
GET  /api/products/[slug]         → один товар + images + parameters
POST /api/products/calculate      → calculate_product_price RPC
GET  /api/products/[id]/related   → get_related_products RPC
POST /api/leads                   → INSERT leads (1-click)
POST /api/quote                   → INSERT calculation_requests
```

**Важно:** backend-developer сделает эти роуты в звене 004 **после тебя**. Чтобы не блокироваться — в `components/shop/*` пиши fetch-calls **как будто роуты уже есть** (с правильным URL и payload'ом). Если хочешь сделать `/catalog` рабочим уже сейчас — вызывай `supabase.rpc('list_products', ...)` напрямую из server-component (это SSR, нет проблемы с экспозицией ключей).

### 6.6 Zustand store

Уже есть `store/cart`, `store/wishlist`, `store/ui` (из Этапа 1). Проверь:
- `store/ui.ts` — нужны действия `openOneClick(product)`, `openQuote(product, prefillParams?)`, `closeAll()`
- `store/cart.ts` — метод `addItem(product, calculatedPrice?, options?)` (цена может быть рассчитана калькулятором)

Если этих действий нет — добавь.

### 6.7 Анимации

Всё через `tokens.easings.softOut = [0.22, 1, 0.36, 1]` (уже экспортируется из `styles/tokens.ts`). См. п. 22 в design-system.md — полная таблица анимаций. Обязательно — `useReducedMotion()` везде, где есть transform.

### 6.8 Acceptance criteria (как проверить, что твоя работа готова)

1. `pnpm dev` в `2x2-shop` — стартует без ошибок
2. `/` — главная Yna работает как раньше, без регрессий
3. `/catalog` — 50 карточек в grid, фильтры работают, сортировка меняет порядок, пагинация листается
4. `/catalog?category=poligrafiya` — URL обновляется через CategoryChips
5. `/product/vizitki-standart` — открывается карточка fixed-товара, кнопка «В корзину» добавляет в store, toast появляется
6. `/product/banner-pvh` — открывается карточка calculator-товара, калькулятор меняет цену live, «В корзину» добавляет с рассчитанной ценой
7. `/product/stela-azs` — открывается карточка quote-товара, «Заказать расчёт» открывает модалку
8. Mobile 375 px — все страницы работают, sticky bar появляется на карточке, FilterSheet открывается снизу
9. `pnpm typecheck && pnpm lint && pnpm build` — зелёное
10. Никаких регрессий — Hero главной не сломан

### 6.9 Что НЕ трогать

- ❌ Главная `/` и её секции — не переписывать, только добавлять секцию «Популярные услуги» **если органично впишется**
- ❌ `app/globals.css` и `styles/tokens.ts` — не менять токены, только использовать
- ❌ Шрифты и цвета — из design-system, без импровизаций
- ❌ `next.config.js` — `remotePatterns` для Unsplash уже есть (наследие Этапа 1)
- ❌ Не ставить `embla-carousel-react` отдельно — уже в Yna deps

---

## 7. Контекст для следующего агента

Обязательное чтение перед стартом:

1. `CLAUDE.md` — общий брифинг
2. `04-catalog-product.md` — задача Этапа 2
3. `agents/frontend-developer.md` — твоя роль
4. `agents/handoffs/000-initial-brief.md` — брифинг Этапа 2
5. `agents/handoffs/001-from-database-architect-to-orchestrator.md` — API-контракты RPC
6. **`agents/handoffs/002-from-designer-to-orchestrator.md`** (этот файл)
7. `agents/handoffs/DECISIONS.md` — особенно D-083…D-097
8. **`C:\Users\pup\Desktop\2x2\2x2-shop\docs\design-system.md`** — разделы 17–22 (новые, Этап 2)
9. **`C:\Users\pup\Desktop\2x2\2x2-shop\docs\screens.md`** (новый) — макеты всех экранов Этапа 2
10. **`C:\Users\pup\Desktop\2x2\2x2-shop\docs\flows.md`** (новый) — пользовательские флоу
11. `C:\Users\pup\Desktop\2x2\2x2-shop\supabase\migrations\00003_catalog_phase2.sql` — контракты RPC из БД
12. `C:\Users\pup\Desktop\2x2\2x2-shop\supabase\seed.sql` — структура 50 seed-товаров

Референсы (read-only):
- `C:\Users\pup\Desktop\2x2\2x2-Yna\components\*` — визуальный язык Yna
- `C:\Users\pup\Desktop\2x2\2x2-My\src\features\catalog\` — функционал-референс (CatalogFilters, ProductCard, etc.)
- `C:\Users\pup\Desktop\2x2\2x2-My\src\features\product\components\*` — ProductGallery, ProductCalculator, OneClickModal и т.д.
- `C:\Users\pup\Desktop\2x2\2x2-My\src\app\(shop)\catalog\page.tsx` и `product\[slug]\page.tsx` — структура SSR

**Запомни главный принцип (D-053):** визуал главной Yna неприкосновенен. Новые экраны каталога должны выглядеть как его естественное продолжение, а не как вкрученный shadcn-дашборд.

---

## 8. Как продолжить (инструкция для пользователя)

> Скрипт `./run-agents.sh` сам запустит следующего агента (`frontend-developer`). Если работаешь вручную — открой новый диалог Claude Code и напиши:
> «Прочитай `agents/frontend-developer.md`, `agents/handoffs/000-initial-brief.md`, `agents/handoffs/001-from-database-architect-to-orchestrator.md`, `agents/handoffs/002-from-designer-to-orchestrator.md`, `C:\Users\pup\Desktop\2x2\2x2-shop\docs\design-system.md` (разделы 17–22), `docs/screens.md`, `docs/flows.md`, продолжи работу по Этапу 2.»
