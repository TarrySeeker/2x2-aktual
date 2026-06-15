# Handoff 003 — frontend-developer → orchestrator

**Stage:** 2 (Catalog + Product + Calculator)
**Date:** 2026-04-15
**Scope:** Витрина (shop) — каталог, карточка товара, онлайн-калькулятор, лид-модалы

---

## 1. TL;DR

Реализовал **Этап 2** для интернет-магазина «2х2»: каталог с фильтрацией/сортировкой/пагинацией, карточка услуги с универсальным калькулятором стоимости, два лид-модала, SSR-страницы и loading/error boundaries. Все компоненты живут в `C:\Users\pup\Desktop\2x2\2x2-shop` и используют graceful-fallback на demo-данные (Supabase пока не сконфигурирован у пользователя).

Pipeline: browser → SSR page → `lib/data/catalog.ts` → `trySupabase()` → либо RPC, либо `catalog-demo.ts`. Калькулятор гоняет POST `/api/products/calculate` через `useTransition`.

---

## 2. Что реализовано

### 2.1. Data layer
| Файл | Назначение |
|---|---|
| `lib/data/catalog.ts` | Обёртка над RPC Supabase (list_products, get_category_tree, get_product_facets, calculate_product_price, get_related_products) + graceful fallback на demo. Также вручную select'ит `getProductBySlugWithRelations` (products + category + images + variants + parameters + calculator). |
| `lib/data/catalog-demo.ts` | 30 демо-товаров, 7 категорий, facets, ProductWithRelations детали, demo-калькуляторы. Хостит канонические типы `CatalogListItem` и `PriceCalculationResult` (чтобы разорвать циклическую зависимость). |
| `lib/format.ts` | `formatRub`, `formatPriceLabel({ price, priceFrom, unit })`. |

### 2.2. Shared UI primitives (`components/ui/*`)
Построены без Radix/Embla/shadcn, только React + framer-motion:
Modal, Sheet, Tabs, Checkbox, RadioTile, QuantityStepper, RangeSlider, PriceRange, Select, Input, Badge, Button.

### 2.3. Catalog components (`components/shop/catalog/*`)
- `PriceTag` — разные UI для `fixed`/`calculator`/`quote`
- `ProductCard` — 420px rounded-2xl карточка с fractal noise бэкграундом, motion.article с whileHover={y:-4}, badges, CTA по pricing_mode
- `Breadcrumbs`, `CategoryChips`
- `CatalogGrid` (1/2/3/4 колонки, priority на первых 4)
- `CatalogToolbar` (Select сортировки + mobile-only filter button, URL-driven через `useTransition`)
- `CatalogPagination` (buildPages алгоритм с ellipsis)
- `FilterSidebar` (desktop, PriceRange + pricing_mode + boolean flags)
- `FilterSheet` (wrapper для mobile)
- `CatalogMobileFilters` (новый тонкий клиентский враппер: owns `open` state для sheet, рендерит toolbar + sheet)
- `CatalogEmpty`

### 2.4. Product components (`components/shop/product/*`)
- `ProductGallery` — main image + thumbs, AnimatePresence mode="wait"
- `ProductInfo` — badges + H1 + short_description + мета (rating/lead time/installation) + PriceTag
- `CalculatorField` — диспетчер по `field.type`: radio/select/stepper/slider/number
- `ProductCalculator` — **универсальный**: мержит `calculator.fields[]` + `parameters[]` (affects_price), POST `/api/products/calculate` на каждое изменение через `useTransition`. Две CTA: "В корзину" (пробрасывает attributes в `addItem`) и "Уточнить у менеджера" (`openQuote` с prefillParams)
- `ProductTabs` — Описание / Характеристики / Доставка и оплата
- `RelatedProducts` — мапит `Product[]` → `CatalogListItem[]` и рендерит 4-column grid
- `StickyMobileBar` — fixed bottom bar, primary-кнопка меняется по `pricing_mode`

### 2.5. Lead modals (`components/shop/modals/*`)
- `OneClickModal` — 3 поля (name/phone/comment), фоновый POST `/api/leads/one-click` (silent fallback если backend 404)
- `QuoteModal` — 6 полей (name/phone/email/company/comment + prefillParams из калькулятора), POST `/api/leads/quote`, размер `lg`
- `ShopModals` — обёртка, монтируется **один раз** в `app/layout.tsx` между Footer и ToastProvider

### 2.6. Pages
| Route | Файл | Тип |
|---|---|---|
| `/catalog` | `app/catalog/page.tsx` | SSR, все фильтры через searchParams |
| `/catalog/[category]` | `app/catalog/[category]/page.tsx` | SSR, category-scoped, `notFound()` на невалидный slug |
| `/product/[slug]` | `app/product/[slug]/page.tsx` | SSR + metadata, `notFound()` |
| `/api/products/calculate` | `app/api/products/calculate/route.ts` | POST, runtime nodejs |
| + `loading.tsx` / `error.tsx` для `/catalog` и `/product/[slug]` |

### 2.7. Layout integration
В `app/layout.tsx` добавил импорт и монтаж `<ShopModals />` между `<Footer />` и `<ToastProvider />`.

---

## 3. Ключевые решения (см. DECISIONS.md)

- **D-090:** Фиксированная высота карточки 420px — одинаковая сетка на всех pricing_mode
- **D-091:** Единая brand-orange CTA на карточке; дополнительные действия (1-click / quote) живут на product page
- **D-093:** Универсальный `ProductCalculator` — один компонент читает `calculator.fields[]` + `parameters[]` и сам строит форму
- **D-094:** Sticky mobile bar только на product page (не на карточках в каталоге)
- **D-095:** 24 товара на страницу, SSR-пагинация через URL
- **D-097:** Split `OneClickModal` (fixed) и `QuoteModal` (quote/calculator) — разные UX потоки
- **D-013 (продолжение):** graceful-fallback: при отсутствии Supabase `trySupabase()` возвращает demo-данные без сетевого запроса

---

## 4. Blockers / что нужно от пользователя

Вынесено в `USER-ACTIONS.md`. Коротко:
1. **Supabase проект** (URL + anon key) — сейчас работает только на demo-данных
2. **Запуск миграций** `00001_initial_schema.sql` и последующих (особенно `00003_catalog_phase2.sql` с RPC, если ещё нет)
3. **Seed каталога** — реальные товары/категории взамен demo
4. **Фото работ** — hero и product gallery используют плейсхолдеры unsplash
5. **API-endpoints для лидов** — `/api/leads/one-click` и `/api/leads/quote` пока не реализованы backend'ом; модалы толерантны к 404

---

## 5. Что не вошло в Этап 2

- **Поиск** (`/search`) — есть `search_vector` в БД и `search` в RPC, но UI instant-search не строил (вне scope)
- **Wishlist UI** — store есть, UI отдельным этапом
- **Cart page / slide-over** — относится к Этапу 3
- **Portfolio filtering** — отдельный модуль
- **JSON-LD для Product** — только базовый layout-уровень, структурированные данные продукта стоит добавить seo-specialist'ом

---

## 6. Технический долг / TODO для кого-то дальше

1. `CatalogToolbar` и `FilterSidebar` используют свой `useTransition` — при одновременных изменениях может подвисать. Рассмотреть общий транзишн-контекст на каталог.
2. Demo-калькулятор в `catalog-demo.ts` — упрощённый. После появления реальных RPC можно удалить fallback-ветку `calculateDemoPrice()`.
3. `ProductCalculator` POSTит на каждый change без дебаунса. Для тяжёлых форм (сотни параметров) добавить 200ms debounce.
4. `StickyMobileBar` перекрывает последнюю строчку контента — добавил `pb-24 lg:pb-16` на main, проверить при реальной вёрстке.
5. Лишний import в pages `ProductPricingMode` — можно вынести парсер в `lib/catalog/parseSearchParams.ts`.

---

## 7. Next agent

**Рекомендую:** `tester` (E2E на каталог + карточку + калькулятор), затем `backend-developer` (реальные роуты `/api/leads/*` и конфигурация Supabase), параллельно `content-manager` (заполнение описаний товаров) и `seo-specialist` (JSON-LD Product, OG-картинки, sitemap для /catalog и /product/[slug]).

**Готово к передаче: ✅**
