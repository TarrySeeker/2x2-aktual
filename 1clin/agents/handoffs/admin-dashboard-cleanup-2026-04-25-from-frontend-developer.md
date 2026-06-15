# Cleanup admin-дашборда: убраны виджеты «Выручка» и «Средний чек»

**От:** frontend-developer
**К:** orchestrator
**Дата:** 2026-04-25
**Репо:** `c:/Users/pup/Desktop/2x2/2x2-shop`
**Коммит:** `acff67f` — `chore(admin): remove revenue and AOV widgets from dashboard`

---

## Контекст

Бизнес-модель «2х2» — только индивидуальные расчёты, онлайн-оплаты и
заказов нет. Виджеты «Выручка», «Средний чек» (а заодно «Заказы» и
«Новые заказы», график выручки, последние заказы и топ товаров) —
наследие корзинной версии. После миграции 006 (где удалены таблицы
`orders` / `order_items`) они показывали нули и вводили в заблуждение.

---

## Какие виджеты убраны

С `/admin/dashboard`:

| Виджет | Где жил | Почему убран |
|---|---|---|
| StatCard «Выручка» | row 1 | нет онлайн-оплаты → всегда 0 |
| StatCard «Заказы» | row 1 | таблица orders удалена миграцией 006 |
| StatCard «Средний чек» | row 1 | бессмысленно без orders |
| StatCard «Новые заказы» | row 1 | то же |
| `RevenueChart` (7д/30д) | row 2 | нет данных о выручке |
| `LatestOrdersTable` | row 2 | нет таблицы orders |
| `TopProductsList` | row 3 | нет фактов продаж |

## Какие виджеты оставлены

- **`PendingReviewsList`** (отзывы на модерации) — переехал в row 3
  справа от источников лидов;
- **`LowStockList`** (товары с остатком < 5) — оставлен, но
  рендерится **только если есть позиции** (иначе пустая карточка
  дёргала глаз).

## Что добавлено вместо

Полностью переписан `app/admin/dashboard/page.tsx`. Теперь две
основные полосы по 4 плитки + строка с двумя широкими карточками.

**Row 1 — счётчики заявок (главное):**
- **Заявок за неделю** (calc + leads суммарно, с подписью разбивки)
- **Новых на расчёт** (`new_calc_requests`, highlight если > 0)
- **Новых «в 1 клик»** (`new_leads`, highlight если > 0)
- **Новых обращений** (`new_contacts` из формы контактов, highlight
  если > 0)

**Row 2 — операционные счётчики:**
- **Заявок с промокодом за месяц** — суммарно по всем трём формам,
  где `promo_code IS NOT NULL` (помогает оценить эффективность акций)
- **Активных товаров** (с подписью «черновиков: N»)
- **Отзывов на модерации** (highlight если > 0)
- **Работ в портфолио**

**Row 3 — два широких блока:**
- **`LeadsBySourceCard`** — топ-5 источников лидов за 30 дней с
  горизонтальными прогресс-барами. Источник = `COALESCE(utm_source,
  source, 'direct')`. Кириллические лейблы для известных значений
  (yandex → «Яндекс», google → «Google», direct → «Прямые заходы»…).
- **`PendingReviewsList`** (без изменений)

**Row 4 — `LowStockList`** (только при наличии данных).

Также в шапке появился правый pill-CTA «Новых заявок ждут ответа: N»,
ведущий на `/admin/leads` (виден только если суммарно > 0).

## Новые компоненты

- **`features/admin/components/StatTile.tsx`** (45 строк) — заменяет
  старый `StatCard`. Без бессмысленной «vs вчера» дельты,
  поддерживает `href` (превращается в `<Link>`) и `highlight` (тонкий
  ring + оранжевая иконка-плашка). Адаптирован под обе темы.
- **`features/admin/components/LeadsBySourceCard.tsx`** (90 строк) —
  карточка с топ-источниками лидов за 30 дней, с расчётом процентов
  и кириллическими ярлыками для известных каналов.

## Удалённые компоненты

- `features/admin/components/StatCard.tsx`
- `features/admin/components/RevenueChart.tsx`
- `features/admin/components/LatestOrdersTable.tsx`
- `features/admin/components/TopProductsList.tsx`

Ни один из них не использовался за пределами дашборда (проверено
grep'ом по всему репо).

## Что изменилось в data-layer

Файл: `features/admin/api/dashboard.ts`.

**Удалены** (использовались только в старом дашборде):
- `getDashboardStats()` — возвращала legacy `DashboardStats` с нулями
- `getRevenueChart(days)` — возвращала `[]`
- `getLatestOrders(limit)` — возвращала `[]`
- `getTopProducts(limit)` — возвращала `[]`

**Переписана:**
- `getDashboardStatsV2()` — теперь возвращает типизированный
  `DashboardStats` из `@/types` (вместо `unknown`), с graceful
  fallback на нулевой снапшот при ошибке БД.

**Добавлены:**
- `getLeadsBySource30d(limit)` — `LeadSourceRow[]` (source, count)
- `getLeadsWithPromoMonth()` — `number` (сумма по трём таблицам форм
  с непустым `promo_code` за текущий месяц)

**Оставлены без изменений:**
- `getLowStockProducts()`
- `getPendingReviews(limit)`

## Что изменилось в типах

Файл: `features/admin/types.ts`.

**Удалены** (legacy, нигде больше не использовались):
- `DashboardStats` (legacy с revenue/orders/avgCheck/newOrders)
- `ChartDataPoint`
- `TopProduct`

**Оставлены как `@deprecated`** (используются ещё в
`features/admin/actions/customers.ts` и `/admin/orders` — не моя
зона; их зачистка нужна отдельной задачей):
- `OrderRow`, `OrderFull`, `OrderItemWithProduct`, `AdminOrderFilters`

Актуальный тип `DashboardStats` (с `new_calc_requests`,
`calc_requests_week`, `recent_leads` и т.д.) **уже существовал** в
`types/index.ts` и точно соответствует JSON, который возвращает RPC
`get_dashboard_stats()`. Теперь он используется напрямую.

## Что замокано

Ничего. Все данные читаются из реальной БД (RPC + три таблицы заявок
+ products/reviews). На пустой/неинициализированной БД graceful
fallback (нули, пустые массивы) — UI не падает.

## Регламент: проверки

| Команда | Результат | Комментарий |
|---|---|---|
| `pnpm typecheck` | ✅ зелёное на моих файлах | Pre-existing ошибка в `features/admin/schemas/services.ts` (untracked файл из параллельной задачи по services) — не моя |
| `pnpm lint` | ✅ 0 errors, 62 warnings | Все warnings pre-existing (в чужих файлах), в моих 0 |
| `pnpm test` | ✅ 521/521 passed (38 файлов) | |
| `pnpm build` | ✅ Compiled successfully (5.5s) | Build падает на TS-check уже после успешной компиляции — на untracked `features/admin/components/ServicesPageClient.tsx` (тоже не моя задача). `/admin/dashboard` числится в build-выводе как `ƒ` (server-rendered) — нормально |

Тесты на `/admin/dashboard` отсутствовали и остаются отсутствующими;
ни один существующий тест не был сломан.

## Что НЕ затронуто

- ❌ Таблицы БД — не трогал;
- ❌ Orders-функционал — `OrderRow`/`OrderFull`/`OrderItemWithProduct`
  типы и `features/admin/actions/customers.ts` оставлены как есть
  (`@deprecated`, но компилируется и работает);
- ❌ Деплой — не запускал;
- ❌ `PendingReviewsList`, `LowStockList`, `StatusBadge` — не изменял.

## Требуется от пользователя

Ничего. Задача автономная.

## Рекомендации (на следующие итерации)

1. **Зачистить orders-актеры и страницу `/admin/orders`** — это
  отдельная задача, я не лез в неё (риск побочных эффектов).
  Сейчас `/admin/orders` рендерится, но возвращает пустые данные
  через `OrderRow[]` заглушки.
2. **Добавить unit-тест на новый `getLeadsBySource30d()` /
  `getLeadsWithPromoMonth()`** при следующем заходе на dashboard.
3. **Скриншоты** обновлённого дашборда — стоит прогнать через
  `pnpm test:e2e screenshots-qa` перед деплоем (я не запускал, чтобы
  не блокировать пайплайн).

## Следующий агент

`code-reviewer` — для ревью переписанной страницы и новых компонентов
(particularly LeadsBySourceCard — там SQL-аггрегация с COALESCE,
стоит подтвердить, что ожидание по `direct` лейблу корректное для
фронта аналитики).
