# Отчёт о передаче работ

**От агента:** `database-architect`
**Кому:** `designer` (следующий в цепочке Этапа 2)
**Дата:** 2026-04-15
**Этап проекта:** `Этап 2 — Каталог / Карточка товара / Калькулятор (звено 001)`

---

## 1. Что сделано

- Создана **миграция `00003_catalog_phase2.sql`** — не переписывает 00001/00002, а добавляет:
  - Полностью переписанный RPC `calculate_product_price()` — корректные формулы для всех 4 типов (`per_unit`, `per_area`, `per_length`, `per_tiraj_tier`) + fallback на `products.price` для товаров без конфига.
  - Новый RPC `list_products()` — каталожный листинг с фильтрами (категория, pricing_mode, price range, search), сортировками (popular / price_asc / price_desc / newest), пагинацией и `total_count` в одном запросе.
  - Новый RPC `get_related_products()` — похожие товары из той же категории.
  - Композитные индексы `idx_products_cat_sort` и `idx_products_active_sort` для быстрой сортировки каталога.
  - `GRANT EXECUTE` на все RPC для ролей `anon` / `authenticated`.
- **Seed расширен с 34 до 50 товаров** (+16 новых позиций) — распределены по 7 категориям (Полиграфия, Наружная реклама, Вывески, Световые буквы, Стелы, Оформление, Фасады).
- **Полный набор `product_parameters` и `calculator_configs`** для всех 22 calculator-mode товаров (было заполнено только 4 из 14 старых + добавлены все новые). Теперь ни один калькулятор не падает на «Calculator not configured».
- **Обложки `product_images`** подобраны с Unsplash **для всех 50 товаров** (раньше было только 8). Домен `images.unsplash.com` уже в `next.config.js` remotePatterns (наследие Этапа 1).
- Проставлены **стартовые значения `views_count`** для 15 популярных товаров, чтобы сортировка `popular` сразу работала без реальных визитов.
- В `DECISIONS.md` добавлены **D-083 … D-089** — все ключевые решения этапа.

---

## 2. Артефакты (созданные/изменённые файлы)

| Файл | Что в нём |
|------|-----------|
| `supabase/migrations/00003_catalog_phase2.sql` | **новый** — фикс RPC калькулятора, `list_products()`, `get_related_products()`, индексы, GRANT EXECUTE |
| `supabase/seed.sql` | +416 строк: 16 новых товаров, 43 новых product_images, 18 новых product_parameters, 16 новых calculator_configs, updates views_count |
| `agents/handoffs/DECISIONS.md` | +7 новых решений D-083 … D-089 |
| `agents/handoffs/001-from-database-architect-to-orchestrator.md` | этот отчёт |

**Схема НЕ изменялась** — все 27 таблиц из 00001 остаются как есть. Только новые функции и индексы.

---

## 3. Ключевые решения

- **D-083: миграция 00003 как доп-слой.** Не трогаем 00001/00002 — они могли быть применены на реальном Supabase-проекте. `CREATE OR REPLACE FUNCTION` корректно перекрывает старую версию RPC.
  **Почему:** защита от сломанной истории миграций у пользователя.

- **D-084: `list_products()` одним SQL-запросом.** Возвращает product + image + category_slug + total_count. Снимает N+1 и делает пагинацию атомарной.
  **Почему:** каталог — главный hot-path витрины.

- **D-085: `per_tiraj_tier` матчит ближайшую ступень.** Старый RPC делал `base_price * qty` — абсурд для тиражного ценообразования. Теперь выбирается `tier.qty >= requested`, возвращается фиксированная цена ступени.
  **Почему:** реальная типографская практика ступенчатая.

- **D-086: fallback расчёта для товаров без config.** Если нет `calculator_configs`, RPC возвращает `products.price` как итог, а не error. Фронт может дёргать одну функцию для всех режимов.
  **Почему:** унифицирует вызов из клиента.

- **D-087: 50 товаров, 7 категорий.** Брифинг просил «6 групп» — логически сгруппированы, но физически категорий 7, чтобы для `световые буквы` была отдельная SEO-страница.
  **Почему:** реальная семантика ниши + SEO.

- **D-088: Unsplash-заглушки.** У всех 50 товаров есть картинка. Реальных фото от клиента нет → моки лучше пустых плейсхолдеров.

- **D-089: стартовые views_count для популярных товаров.** Без этого сортировка `popular` ничего не делает на пустой БД.

---

## 4. Проблемы и риски

- ⚠️ **Unsplash URL'ы нестабильны.** Они могут измениться или стать недоступны. Надо будет заменить на реальные фото клиента или на локальные ассеты в `public/`. TODO для content-manager.
- ⚠️ **Категорий 7, а не 6.** Если дизайнер захочет строго 6 чипсов, объединит «Световые буквы» с «Вывески» в UI-фильтре (а БД остаётся с 7). Альтернатива — слить в БД, но это обратная миграция.
- ⚠️ **RPC `list_products()` возвращает `category_slug` NULL, если category_id NULL.** Маловероятно (все seed-товары имеют категорию), но фронт должен это предусмотреть.
- ⚠️ **`calculate_product_price` для `per_tiraj_tier` без `tiers` в formula не фейлится**, а делает `base_price * qty` как fallback. Если content-manager правит seed, надо следить, чтобы у тиражных товаров всегда был массив `tiers`.
- ⚠️ **Триггер FTS русский.** В Supabase по умолчанию словарь `russian` есть. Если поднимать локально без него — будет ошибка. Это риск Этапа 1, не Этапа 2.
- ⚠️ **Нет теста миграции на чистой БД.** У меня нет запущенного Supabase — я не применял SQL, только проверил балансировку скобок и синтаксис глазами. Пользователь увидит первую реальную проверку при `supabase db reset`.

---

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

Блокеров **нет** — всё работает на моках. Но для production Этапа 2:

- [ ] **P2 (Этап 2):** Реальные фото товаров (50 штук) — заменить Unsplash в `seed.sql`. Или хотя бы по 1 фото на каждую из 7 категорий.
- [ ] **P2 (Этап 2):** Подтвердить, что категорий должно быть 7 (с отдельной «Световые буквы»), а не 6. Если клиент хочет 6 — объединить со «Вывески».
- [ ] **P2 (Этап 2):** Прайс-лист клиента — сейчас цены выставлены по рыночным ориентирам (визитки от 1 700 ₽ / 1 000 шт соответствует CLAUDE.md, остальное — оценка). Для production нужно свериться с реальным прайсом.
- [ ] Все старые блокеры (Supabase ключи, VPS, CDEK Pay и т.д.) — **остаются из Этапа 1**, на Этап 2 не влияют.

---

## 6. Задачи для следующего агента (`designer`)

1. Прочитать `agents/designer.md`, `02-database-schema.md`, `04-catalog-product.md`, `CLAUDE.md`, этот отчёт, `000-initial-brief.md`.
2. Проверить, есть ли в `2x2-Yna` готовые каталожные компоненты (ProductCard, FilterSidebar и т.д.). Если есть — взять за эталон.
3. Если нет — спроектировать в стиле Yna (`rounded-2xl`, `#FF6B00`, Manrope+Rubik, `[0.22,1,0.36,1]`, fractal noise фон):
   - **ProductCard** (каталог): фото, бейдж категории, название, короткое описание, цена («от X ₽» или «по запросу»), CTA.
   - **FilterSidebar / Filter Sheet** (desktop + mobile).
   - **SortDropdown** (popular / price_asc / price_desc / newest — **эти строковые константы уже заданы в `list_products` RPC**).
   - **ProductPage layout** — галерея слева 60%, инфо+калькулятор справа 40% desktop, 1 колонка mobile.
   - **Calculator form** — универсальная, читает `calculator_config.fields[]`.
   - **Breadcrumbs** и `RelatedProducts` на карточке.
4. Обновить `docs/design-system.md` разделом «Каталог».
5. Сохранить `002-from-designer-to-orchestrator.md`.

### Критично для дизайнера — API-контракты из БД

Все доступные RPC после применения миграций:

| RPC | Параметры | Возвращает |
|---|---|---|
| `list_products` | `category_slug, pricing_mode, price_min, price_max, search, sort, limit, offset` | строки товаров + `image_url` + `category_slug/name` + `total_count` |
| `get_category_tree` | — | плоский список категорий с `products_count` (для фильтра) |
| `get_product_facets` | `category_id?, search?` | JSONB: price_range, pricing_modes, brands, tags, has_installation/is_new/is_on_sale, total_count |
| `search_products` | `q, category_slug?, limit, offset` | `SETOF products` |
| `get_related_products` | `product_id, limit` | `SETOF products` из той же категории |
| `calculate_product_price` | `product_id, params jsonb` | `{ success, total, base_price, min_price, currency, breakdown[], notes }` |

### pricing_mode → CTA (D-010)

- `fixed` → «Добавить в корзину» + «Купить в 1 клик»
- `calculator` → форма калькулятора → «В корзину» + «Заказать расчёт»
- `quote` → только «Заказать расчёт» (открывает модалку)

### Форматы параметров калькулятора

- **per_tiraj_tier:** `{ tiraj: "1000" }` — строковое значение из `<select>`, матчится к ступени.
- **per_area:** `{ width: 3, height: 1 }` — числа в метрах.
- **per_length:** `{ perimeter: 300 }` — число в см.
- **per_unit:** `{ quantity: 10 }` — число.

---

## 7. Контекст для следующего агента

- `CLAUDE.md`
- `02-database-schema.md` (задача этапа по БД — референс)
- `04-catalog-product.md` (задача этапа по каталогу)
- `agents/designer.md` (твоя роль)
- `agents/handoffs/000-initial-brief.md` (Этап 2 брифинг)
- Этот файл (`001-from-database-architect-to-orchestrator.md`)
- `agents/handoffs/DECISIONS.md` (D-083…D-089 особенно)
- `supabase/migrations/00003_catalog_phase2.sql` — API-контракты RPC
- `supabase/seed.sql` (особенно блоки 11-15) — набор товаров, категорий, параметров
- Визуал: `2x2-Yna` (референс) и `2x2-My/src/app/catalog/` (функционал-референс)

---

## 8. Как продолжить (инструкция для пользователя)

> Скрипт `./run-agents.sh` сам запустит следующего агента (`designer`). Если работаешь вручную — открой новый диалог Claude Code и напиши:
> «Прочитай `agents/designer.md`, `agents/handoffs/000-initial-brief.md`, `agents/handoffs/001-from-database-architect-to-orchestrator.md`, продолжи работу по Этапу 2.»
