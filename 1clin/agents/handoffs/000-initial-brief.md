# Брифинг Этапа 2 — Каталог + Карточка товара + Калькулятор

**Дата старта:** 2026-04-15
**Предыдущий этап:** Этап 1 (Фундамент) — ✅ завершён, отчёты в `agents/handoffs/archive/phase1-foundation/`
**Текущий этап:** 2 из 7 — Каталог и карточка товара
**Время:** без ограничений, работаем качественно
**Цепочка агентов:** `database-architect → designer → frontend-developer → backend-developer → content-manager → seo-specialist → marketer → tester → code-reviewer → devops-engineer`

---

## 0. КРИТИЧНО: контекст перед стартом

**ВСЕ агенты ОБЯЗАНЫ прочитать перед работой:**
1. `CLAUDE.md` — общий брифинг проекта «2х2»
2. `agents/handoffs/PHASES.md` — 7-этапный план (мы на Этапе 2)
3. `agents/handoffs/DECISIONS.md` — D-001…D-082 (все решения предыдущих этапов)
4. `agents/handoffs/USER-ACTIONS.md` — блокеры от пользователя
5. `agents/handoffs/archive/phase1-foundation/` — отчёты Этапа 1 (БД, фронт, бэкенд уже готовы)
6. Свою роль в `agents/<имя-агента>.md`
7. Предыдущий handoff в цепочке Этапа 2 (001, 002, … 010)

---

## 1. Три папки проекта

| Папка | Путь | Режим | Что там |
|---|---|---|---|
| **SHOP_DIR** (куда пишем) | `C:\Users\pup\Desktop\2x2\2x2-shop` | **WRITE** | Код магазина. Тут уже лежит фундамент Этапа 1: Supabase клиент, миграции, store, типы, Yna-визуал |
| **YNA_REF** (визуал-донор) | `C:\Users\pup\Desktop\2x2\2x2-Yna` | **READ-ONLY** | Эталон визуала (блобы, typewriter, fractal noise, `rounded-2xl`, `[0.22,1,0.36,1]`). Если в Yna есть каталожные компоненты — копируй их стиль |
| **MY_REF** (функционал-донор) | `C:\Users\pup\Desktop\2x2\2x2-My` | **READ-ONLY** | Готовые реализации каталога, карточки товара, калькулятора, фильтров, API `/catalog`, `/product`, `calculate-price`. Бери логику оттуда, **но визуал подгоняй под Yna** |
| **1CLIN_DOCS** (ты сейчас здесь) | `C:\Users\pup\Desktop\WORK\1clin` | только md/handoffs | Документация агентов. Никакого TS/TSX кода — только `agents/handoffs/*.md` |

**Bash sandbox ограничение (наследие Этапа 1):** Bash работает только в `1clin`. Для работы с `2x2-shop` используйте Read/Write/Edit напрямую — они видят всю файловую систему. Для копирования бинарных файлов (картинки) — `node -e "fs.copyFileSync(...)"` через Bash запущенный в 1clin.

---

## 2. Цель Этапа 2

Сделать **работающий каталог с фильтрами и калькулятор в стиле Yna**, используя фундамент из Этапа 1 (Supabase-клиент, типы, store).

### Выход этапа (DoD)

После прогона цепочки `pnpm dev` в `2x2-shop` должен показать:

- ✅ Главная `/` — **без регрессии**, Yna-визуал сохранён 1:1 (добавить можно: секцию «Популярные услуги» с 6-8 товарами из БД, если органично впишется)
- ✅ **`/catalog`** — страница каталога со списком всех товаров/услуг из seed-данных, фасетными фильтрами слева (категория, ценовой диапазон, наличие калькулятора), сортировкой (популярные/дешевле/дороже/новые), пагинацией или infinite scroll. Стиль — Yna (rounded-2xl карточки, оранжевый акцент `#FF6B00`, Manrope+Rubik, fractal noise фон)
- ✅ **`/catalog?category=<slug>`** — фильтр по категории через query-params, SEO-friendly URL
- ✅ **`/product/[slug]`** — карточка товара с 3-режимным CTA (D-010):
  - **fixed** (визитки/листовки): «Добавить в корзину» + «Купить в 1 клик» с фиксированной ценой из БД
  - **calculator** (баннеры/световые буквы/стелы): интерактивный калькулятор с параметрами (размер, тираж, материал) → расчёт через `/api/products/calculate` → «В корзину» с рассчитанной ценой
  - **quote** (сложные/индивидуальные): кнопка «Заказать расчёт» → модалка с формой → запись в `calculation_requests`
- ✅ Галерея на карточке товара (несколько фото, lightbox, skeleton loading)
- ✅ Блок «Похожие услуги» на карточке (3-4 товара из той же категории)
- ✅ Блок «Характеристики» (из `product_attributes` или `specifications` JSONB)
- ✅ Seed-данные: **~50 позиций** в БД по 6 категориям:
  - Визитки (fixed price, от 1,7 ₽/шт при тираже 1000) — 5-8 позиций
  - Листовки/флаеры (calculator: тираж+формат+бумага) — 5-8 позиций
  - Баннеры/наружная реклама (calculator: ширина×высота) — 5-8 позиций
  - Вывески/световые буквы (calculator: длина периметра см) — 5-8 позиций
  - Стелы/объёмные буквы (quote) — 5-8 позиций
  - Фасады/МАФы/оформление (quote) — 5-8 позиций
- ✅ Фото товаров через Unsplash (по ключевым словам типа «business card», «neon sign», «billboard»). `next/image` с `remotePatterns` уже настроен
- ✅ **SEO** для `/catalog` и `/product/[slug]`: мета-теги, OG, JSON-LD (`Product`, `BreadcrumbList`, `ItemList`)
- ✅ **Поиск** работает через RPC `search_products()` из Этапа 1 (либо простой `LIKE`-запрос, если `tsvector` нестабилен)
- ✅ Middleware не ломает публичные страницы, `/admin/*` продолжает быть защищён
- ✅ Никаких регрессий Этапа 1: `pnpm typecheck && pnpm lint && pnpm build` зелёные

### НЕ делается в Этапе 2 (отложено на Этап 3+)

- ❌ Страница `/cart` (полноэкранная корзина) — только кнопка «В корзину» и toast через Sonner
- ❌ Чекаут, СДЭК, оплата
- ❌ Админка
- ❌ Блог, портфолио
- ❌ Авторизация витрины (пользователь ещё не нужен для просмотра каталога)

---

## 3. Ключевые решения Этапа 1, которые продолжают действовать

- **D-001..D-007** — схема БД: `pricing_mode`, `calculator_configs`, `leads/calculation_requests/contact_requests` отдельные таблицы, `portfolio_items`, RPC `calculate_product_price`/`get_product_facets`/`get_dashboard_stats`
- **D-010** — 3-режимный CTA на карточке товара: `fixed` / `calculator` / `quote`. Режим определяется полем `products.pricing_mode`
- **D-051** — миграции скопированы из My как есть, 27 таблиц
- **D-053** — seed-skeleton ждёт наполнения товарами (**твоя задача, content-manager!**)
- **D-068..D-077** — frontend/backend-архитектура, rate-limit, валидация
- **D-078..D-082** — CI/CD, Nginx, PM2, бэкапы

**Визуал Yna (из Этапа 1):**
- Manrope (текст) + Rubik (акценты) через `next/font/google`
- Акцент `#FF6B00` (не `#FF6600` из CLAUDE.md — используем значение из Yna)
- `rounded-2xl` для карточек, `rounded-xl` для кнопок
- Easing `[0.22, 1, 0.36, 1]` для всех Framer Motion transition
- SVG fractal noise как фон секций
- InView-анимации на появление блоков при скролле

---

## 4. Задачи по агентам (цепочка 001…010)

### 001. database-architect
- Убедиться, что `supabase/migrations/00001` и `00002` не нужно менять (если нужно — добавить `00003_*.sql`)
- **Наполнить seed.sql товарами** — около 50 позиций по 6 категориям (визитки, листовки, баннеры, световые буквы, стелы, фасады). Для каждого товара:
  - `slug`, `name`, `short_description`, `description` (html/markdown), `category_id`
  - `pricing_mode` (fixed/calculator/quote), `base_price` (если fixed), `calculator_config` (JSONB для calculator-режима)
  - `images` (массив Unsplash URL — подбери релевантные)
  - `meta_title`, `meta_description`
  - `is_active = true`, `sort_order`
- Категории (`categories`): 6 штук с `slug`, `name`, `description`, `icon`, `sort_order`
- `calculator_configs` (JSONB примеры): для листовок — формулы по тиражу/формату/бумаге; для баннеров — цена за м²; для световых букв — цена за см периметра
- Проверить индексы `products(category_id, is_active)`, `products USING gin(search_vector)`
- Отчёт в `001-from-database-architect-to-orchestrator.md`

### 002. designer
- Посмотреть, есть ли в Yna-макете каталожные компоненты (карточки, фильтры, сортировка) — если есть, зафиксировать их стиль как эталон
- Если нет — спроектировать под стиль Yna:
  - Карточка товара для каталога (product-card): фото, название, категория, короткое описание, цена («от X ₽»), CTA («Подробнее»/«В корзину»)
  - Фильтр-панель (desktop: sidebar слева, mobile: drawer через `Sheet`)
  - Карточка товара на странице `/product/[slug]`: двухколоночный layout desktop (галерея слева 60%, инфо+калькулятор справа 40%), одноколоночный mobile
  - Калькулятор-форма: inputs под каждый параметр, live-preview цены справа
  - Breadcrumbs
- Создать/обновить `docs/design-system.md` (раздел «Каталог»)
- Отчёт `002-from-designer-to-orchestrator.md`

### 003. frontend-developer
**Главная задача: реализовать `/catalog`, `/product/[slug]`, калькулятор.** Можно копировать структуру из `2x2-My/src/app/catalog/` и `2x2-My/src/app/product/` как отправную точку, **но визуал подгонять под Yna** (колористика, типографика, скругления, анимации).

- `src/app/(shop)/catalog/page.tsx` — SSR с server-component, читает товары через `createClient()` из `lib/supabase/server.ts`, фильтрует по query-params
- `src/app/(shop)/catalog/loading.tsx` — skeleton
- `src/app/(shop)/catalog/error.tsx` — error boundary с предложением обновить
- `src/features/catalog/` — компоненты: `CatalogGrid`, `ProductCard`, `FilterSidebar` (client, Zustand для filter-state или `useSearchParams`), `SortDropdown`, `CatalogPagination`
- `src/app/(shop)/product/[slug]/page.tsx` — SSR + `generateMetadata`, `generateStaticParams` для ISR
- `src/features/product/` — `ProductGallery` (Embla или keen-slider), `ProductInfo`, `ProductCalculator` (client, RHF + Zod), `ProductTabs` (описание/характеристики/отзывы-заглушка), `RelatedProducts`, `AddToCartButton`, `QuoteModal`
- `src/features/calculator/` — универсальный движок калькулятора, читает `calculator_config` JSONB, рендерит форму по схеме, на submit вызывает `/api/products/calculate`
- Zustand cart store уже есть — добавить метод `addItem(product, calculatedPrice?, options?)`
- Toast через Sonner при добавлении в корзину: «Товар добавлен. [Перейти в корзину]» — ссылка ведёт в `/cart` (страница будет в Этапе 3, временно `#`)
- **НЕ ломать главную** — проверить `pnpm dev` и открыть `/`, `/catalog`, `/product/<slug>`
- Отчёт `003-from-frontend-developer-to-orchestrator.md`

### 004. backend-developer
- `src/app/api/products/route.ts` (GET) — список товаров с фильтрами, пагинацией. Использовать `lib/supabase/server.ts`. Валидация query-params через Zod
- `src/app/api/products/[slug]/route.ts` (GET) — один товар по slug
- `src/app/api/products/calculate/route.ts` (POST) — приём параметров калькулятора, валидация Zod, вызов RPC `calculate_product_price(product_id, params jsonb)` из БД, возврат цены + breakdown
- `src/app/api/categories/route.ts` (GET) — дерево категорий через RPC `get_category_tree()`
- `src/app/api/facets/route.ts` (GET) — фасеты через `get_product_facets(category_id?, search?)`
- `src/app/api/quote/route.ts` (POST) — приём заявки «Заказать расчёт», запись в `calculation_requests`, отправка уведомления (EmailJS/Telegram)
- Rate-limit на все POST (переиспользовать `lib/rate-limit.ts` из Этапа 1)
- **ФИКС P1-багов Этапа 1** (из 009-code-reviewer):
  - BUG-013: добавить rate-limit на `/api/cdek/cities` и `/api/cdek/pvz`
  - BUG-014: добавить TTL-cache на список городов СДЭК
  - BUG-016: добавить `import 'server-only'` в server-only модули
- Отчёт `004-from-backend-developer-to-orchestrator.md`

### 005. content-manager
- Прописать реальные тексты для товаров в seed.sql (database-architect уже подготовил структуру, твоя задача — литературный текст):
  - `name`, `short_description` (1-2 предложения), `description` (3-5 абзацев с выгодами, характеристиками, примерами применения)
  - `meta_title` (до 60 символов), `meta_description` (до 160 символов)
  - Региональный тон (ХМАО/Югра/Ханты-Мансийск/Сургут) — D-024
- Описания категорий (`categories.description`)
- Написать тексты пустых состояний `/catalog`: «По вашему запросу ничего не найдено», «Сбросить фильтры»
- Тексты CTA на карточке товара: «Рассчитать стоимость», «Добавить в корзину», «Купить в 1 клик», «Заказать индивидуальный расчёт»
- **НЕ трогать** код компонентов — только строки в seed.sql и, если нужно, `src/lib/content/*.ts`
- Отчёт `005-from-content-manager-to-orchestrator.md`

### 006. seo-specialist
- `generateMetadata` для `/catalog` (учитывая query-params: если есть `?category=X`, то title меняется на «Категория X — 2х2»)
- `generateMetadata` для `/product/[slug]` из БД (meta_title/meta_description)
- JSON-LD компоненты: `<ProductJsonLd>`, `<BreadcrumbListJsonLd>`, `<ItemListJsonLd>` для `/catalog`
- Обновить `sitemap.ts` — добавить все продукты и категории из БД
- Canonical URL для `/catalog` (без query-params) и `/product/[slug]`
- OG-изображения: использовать первое фото товара как OG
- Проверить что рендерится на сервере (не в клиенте) для индексации
- Отчёт `006-from-seo-specialist-to-orchestrator.md`

### 007. marketer
- Проверить каталог и карточку товара на конверсионность:
  - Видна ли цена без скролла?
  - Есть ли trust-элементы (отзывы/количество заказов/сроки)?
  - Достаточно ли заметны CTA?
  - Работает ли «Купить в 1 клик»?
- Добавить/проверить `trackEvent`: `view_item_list`, `view_item`, `add_to_cart`, `begin_calculator`, `complete_calculator`, `quote_request`
- Рекомендации по улучшению конверсии без переделки (микротексты, цвета, позиционирование элементов)
- Если есть квик-вины — запросить у frontend-developer через задачи в 007-handoff
- Отчёт `007-from-marketer-to-orchestrator.md`

### 008. tester
- E2E Playwright тесты:
  - `catalog.spec.ts` — открывается, товары отображаются, фильтр по категории работает, сортировка работает, пагинация работает
  - `product.spec.ts` — открывается товар с `pricing_mode=fixed`, цена видна, кнопка «В корзину» добавляет товар, toast появляется
  - `calculator.spec.ts` — открывается товар с `pricing_mode=calculator`, меняем параметры, цена пересчитывается, «В корзину» работает с рассчитанной ценой
  - `quote.spec.ts` — открывается товар с `pricing_mode=quote`, кнопка «Заказать расчёт» открывает модалку, форма валидируется, отправляется (мок API)
- Unit-тесты Vitest:
  - `calculator-engine.test.ts` — проверка формул расчёта для всех 4 типов (пер-единица, по площади, по периметру, сложный)
  - `product-filters.test.ts` — логика парсинга query-params
- a11y через axe-core: `/catalog` и `/product/[slug]` должны пройти без critical/serious issues
- Mobile viewport тесты (375×667)
- Отчёт `008-from-tester-to-orchestrator.md`

### 009. code-reviewer
- Независимое статическое ревью всего кода Этапа 2
- Особое внимание: SQL-injection в API routes, XSS в user-generated content (description товаров), N+1 запросы к БД, правильное использование RSC vs client components
- Верификация багов тестера
- Вердикт: APPROVED / CHANGES_REQUESTED
- Отчёт `009-from-code-reviewer-to-orchestrator.md`

### 010. devops-engineer
- Обновить документацию деплоя, если появились новые env или шаги
- Проверить `.env.example` на актуальность
- Обновить `lighthouse.yml` — добавить `/catalog` и `/product/<любой-slug>` в список URL
- Smoke-тест через CI
- Отчёт `010-from-devops-engineer-to-orchestrator.md`

---

## 5. Что запрещено в Этапе 2

- ❌ **Ломать главную `/`** — Yna-визуал остаётся нерушимым. Добавить секцию можно, удалить/переделать существующую — нельзя
- ❌ Трогать `src/app/api/cdek/*` кроме фиксов BUG-013/014/016 (СДЭК — Этап 3)
- ❌ Создавать админ-страницы (`/admin/*`) — Этап 4
- ❌ Создавать `/cart`, `/checkout`, `/blog`, `/portfolio`, `/about` — более поздние этапы
- ❌ Удалять миграции 00001, 00002 или seed.sql skeleton — только дополнять
- ❌ Менять шрифты, акцентный цвет, токены из Этапа 1
- ❌ Устанавливать новые зависимости без крайней необходимости (всё нужное уже в `package.json` из Этапа 1)
- ❌ Писать код в `1clin/` — только handoff'ы в md

---

## 6. ❗ Блокеры от пользователя

Для Этапа 2 **блокеров нет** — работаем на seed-данных, без реальных API ключей. Все старые блокеры (Supabase ключи, VPS, домен, СДЭК prod, CDEK Pay) остаются в `USER-ACTIONS.md` и нужны только для прод-деплоя.

Если кому-то из агентов понадобится решение от пользователя — добавляй пункт в `USER-ACTIONS.md` с пометкой **«Этап 2»** и приоритетом P0/P1/P2, но **НЕ блокируй цепочку** — используй mock/fallback/TODO и продолжай работу.

---

## 7. Acceptance criteria Этапа 2

После прогона `./run-agents.sh` пользователь должен:

1. Открыть `pnpm dev` в `2x2-shop`
2. Зайти на `/` → увидеть Yna-лендинг без регрессий
3. Зайти на `/catalog` → увидеть каталог с 50 товарами, фильтрами, сортировкой
4. Применить фильтр категории → увидеть отфильтрованные товары + URL обновился
5. Кликнуть на товар визитки → увидеть карточку с фиксированной ценой и «В корзину»
6. Кликнуть «В корзину» → увидеть toast
7. Кликнуть на товар баннер → увидеть калькулятор, поменять размер → цена пересчиталась
8. Кликнуть «В корзину» на калькуляторе → товар добавился с рассчитанной ценой (в store, страница /cart пока не существует)
9. Кликнуть на товар стелы → увидеть кнопку «Заказать расчёт» → открывается модалка → форма отправляется
10. Открыть `/product/<любой-slug>` через прямой URL → работает SEO/OG
11. `pnpm typecheck && pnpm lint && pnpm build` — зелёное
12. `pnpm test && pnpm test:e2e` — зелёное (минимум 15/15 unit, 10/10 E2E)

---

## 8. Последовательность запуска

1. **Автомат через `./run-agents.sh`** — скрипт по очереди запустит 10 агентов headless-Клодом, каждый читает предыдущий handoff
2. После завершения цепочки — **orchestrator** (это я) прочитает все 010 отчётов, агрегирует, отчитается пользователю
3. Если где-то срыв (красный pnpm build / критичные баги) — запускается `./fix-bugs.sh` или вручную вызываются нужные агенты

---

**Этап 2 запускается сейчас. Удачи агентам.**
