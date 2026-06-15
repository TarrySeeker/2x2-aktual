# Отчёт: удалён каталог + починена кнопка «Заказать» (2х2-shop)

**От агента:** `frontend-developer`
**Кому:** `orchestrator` / `tester`
**Дата:** 2026-04-26 (deploy: 2026-04-27)
**Репо:** `c:/Users/pup/Desktop/2x2/2x2-shop`
**Прод:** https://erfgv.website
**Коммиты:**
  - `15efb22` fix(home): кнопка «Заказать» в блоке услуг теперь открывает QuoteModal
  - `059c23a` chore(catalog): удалить витрину /catalog и /product/[slug]
  - `0d7ccdc` test(home): закрывать PromoPopupBanner перед кликом «Заказать»

---

## 1. Что сделано

### Правка 1 — удалён каталог товаров (chore(catalog))

Сайт «2х2» продаёт только услуги — каталог товаров был legacy с этапа 04 и никогда не работал в проде.

Удалено:
- `app/catalog/**` (page, error, loading, [category])
- `app/product/[slug]/**` (page, error, loading)
- `app/api/products/**` и `app/api/categories/**` (orphan API)
- `components/shop/catalog/**` и `components/shop/product/**` (15 компонентов)
- `lib/data/catalog.ts`, `lib/data/catalog-demo.ts`
- `content/home.ts` (мёртвый код, нигде не импортировался)
- `tests/unit/calculator.test.ts` (тестировал удалённый catalog-demo)
- `tests/e2e/product-cta.spec.ts` (тестировал удалённую /product/[slug])

Очищены ссылки на `/catalog` и `/product/<slug>` в:
- `app/sitemap.ts` — убраны категории и products, остались services + статика
- `app/calculator/page.tsx` — все hrefs теперь `/services`
- `content/empty-states.ts` — cta-href → `/services`
- `content/seo-defaults.ts` — удалены записи `/catalog/*`
- `lib/seo/json-ld.tsx`, `lib/seo/metadata.ts` — примеры → `/services/<slug>`
- `features/admin/*` (ServicesPageClient, MenuPageClient, SiteSettingsPageClient, HomepageSectionEditor) — placeholder/hint → `/services`
- `features/admin/components/ReviewDetailDialog.tsx` — убрана orphan-кнопка перехода к товару
- `tests/e2e/{forms-consent,analytics-wiring,screenshots-qa}.spec.ts` и `tests/qa/screenshots.spec.ts`
- `features/admin/components/AdminSidebar.tsx` — комментарий обновлён

Добавлены 308-редиректы в `next.config.ts`:
- `/catalog` → `/services`
- `/catalog/:path*` → `/services`
- `/product/:path*` → `/services`

SQL-обновления на проде (выполнены через docker exec psql):
- `services.href` — 6 услуг ссылались на `/catalog/<slug>` и `/product/...` → заменено на `/services` (UPDATE 6)
- `page_sections` (`/calculator:categories`) — JSON-content содержал `/catalog/...` → заменено на `/services` (UPDATE 1)
- `site_settings` (navigation_header / navigation_footer / promo_bar / др.) — упоминаний `/catalog` или `/product/` НЕТ (UPDATE 0 на 3 запросах) — клиент уже всё настроил на `/services`

**Не удалено**:
- Таблицы `products` / `categories` / `product_images` в БД — оставлены для возможности восстановления данных в будущем
- `/admin/products` и `/admin/categories` — orphan-роуты, не отображаются в навигации сайдбара (уже до этого), но доступны по прямому URL

### Правка 2 — кнопка «Заказать» теперь открывает QuoteModal (fix(home))

**Корневая причина бага** в `components/sections/ServicesPreviewClient.tsx`:
оверлей `RulerBorder` (декоративные линейки 90×60см) рендерился как `absolute inset-0 z-10` поверх всей карточки услуги. На нём стояло `pointer-events-none` через Tailwind, но **inline-style `style={{ pointerEvents: 'auto' }}` его перебивал**. В результате оверлей перехватывал клики по кнопке «Заказать», лежащей внутри карточки. ни `onClick`, ни `useUIStore.openQuote(...)` не вызывались.

**Фикс:**
1. `RulerBorder` — теперь полностью `pointer-events-none` и `aria-hidden="true"` (декорация);
2. Слушатели mouse-событий (mousemove/enter/leave для координат курсора) перенесены с самого оверлея на родителя-карточку через переданный `hostRef: React.RefObject<HTMLDivElement>`;
3. Карточка вынесена в отдельный компонент `ServiceCard` (вне `data.items.map(...)`) — это требовалось чтобы:
   - не нарушать `react/no-unstable-nested-components` для `ServiceCard`;
   - дать оверлею ref на родителя для координатных расчётов;
4. Кнопка «Заказать» завёрнута в `<div className="relative z-20">` для подстраховки на случай других overlay'ев в будущем;
5. `Icon` (lucide) теперь рендерится через `React.createElement(...)` вместо `const Icon = resolveIcon(...)` — иначе ESLint считал PascalCase-присваивание объявлением компонента (`Cannot create components during render`).

**Регрессия:** новый E2E `tests/e2e/services-order-cta.spec.ts` — кликает первую кнопку «Заказать» в секции услуг, проверяет, что открывается QuoteModal с маркером «пришлём коммерческое предложение». Тест зелёный против `https://erfgv.website` (chromium).

---

## 2. Артефакты

### Удалённые файлы (39 файлов, ~4 700 строк)
| Файл | Что было |
|------|----------|
| `app/catalog/{page,error,loading}.tsx` | Витрина каталога |
| `app/catalog/[category]/page.tsx` | Витрина категории |
| `app/product/[slug]/{page,error,loading}.tsx` | Карточка товара |
| `app/api/products/**` (6 routes) | API товаров |
| `app/api/categories/route.ts` | API категорий |
| `components/shop/catalog/*.tsx` (11 файлов) | UI каталога |
| `components/shop/product/*.tsx` (10 файлов) | UI карточки |
| `lib/data/catalog.ts`, `lib/data/catalog-demo.ts` | Data layer каталога |
| `content/home.ts` | Dead code (servicesTeasers, ctaBlock) |
| `tests/unit/calculator.test.ts` | Unit тест catalog-demo |
| `tests/e2e/product-cta.spec.ts` | E2E /product/[slug] |

### Изменённые файлы
| Файл | Что изменено |
|------|----------|
| `next.config.ts` | +редиректы `/catalog`, `/catalog/*`, `/product/*` → `/services` (308) |
| `app/sitemap.ts` | Убраны категории и products из карты сайта |
| `app/calculator/page.tsx` | hrefs карточек калькулятора → `/services` |
| `content/empty-states.ts` | cta-hrefs → `/services` |
| `content/seo-defaults.ts` | Удалены записи `/catalog/*` |
| `content/index.ts` | Убран реэкспорт `home.ts` |
| `lib/seo/json-ld.tsx` | URL примеров → `/services/<slug>` |
| `lib/seo/metadata.ts` | Комментарий → `/services` |
| `features/admin/components/AdminSidebar.tsx` | Комментарий о cleanup |
| `features/admin/components/{HomepageSectionEditor,MenuPageClient,SiteSettingsPageClient,ServicesPageClient}.tsx` | placeholders/hints → `/services` |
| `features/admin/components/ReviewDetailDialog.tsx` | Убрана orphan-кнопка перехода к товару |
| `tests/e2e/{forms-consent,analytics-wiring,screenshots-qa}.spec.ts` | Убраны сценарии для /product/[slug] |
| `tests/qa/screenshots.spec.ts` | `/catalog` → `/services` |
| `tests/unit/admin-{services,settings}-schemas.test.ts` | Тестовые URL → `/services` |

### Новые файлы
| Файл | Что в нём |
|------|----------|
| `components/sections/ServicesPreviewClient.tsx` | Рефактор: `ServiceCard` + `RulerBorder` с `hostRef` |
| `tests/e2e/services-order-cta.spec.ts` | E2E-регрессия на кнопку «Заказать» |

### Прод-БД (production write)
| Таблица | Что обновлено |
|---------|----------------|
| `services` | 6 строк: `href` LIKE `/catalog/%` или `/product/%` → `/services` |
| `page_sections` (`/calculator:categories`) | JSON-content: regexp_replace `/catalog[/<slug>]` → `/services` |
| `site_settings` | UPDATE 0 во всех 3 запросах (никаких упоминаний — клиент чист) |

---

## 3. Ключевые решения

- **Решение:** Не удалять таблицы `products` / `categories` / `product_images` из БД.
  **Почему:** Клиент мог в админке (`/admin/products` доступна по прямому URL) ввести данные. Если удалить таблицы и потом захотим вернуть — придётся восстанавливать из бэкапа. Дешевле сохранить и оставить orphan, как и было до этого.

- **Решение:** Использовать 308 (Permanent Redirect) для редиректов.
  **Почему:** SEO-весовое: внешние ссылки на `/catalog` (если индексировались) переходят на `/services` без потери ранжирования.

- **Решение:** Все `/catalog/<slug>` редиректят в `/services` (без сохранения slug).
  **Почему:** Категории/товары и услуги — разные сущности с разными slug'ами. Маппинга 1:1 нет, поэтому отправляем на общую страницу услуг.

- **Решение:** Фикс кнопки «Заказать» через ref на родителя + вынос в отдельный компонент.
  **Почему:** Минимальное изменение визуала (RulerBorder работает идентично для пользователя). Альтернатива — убрать оверлей совсем — поломала бы дизайн.

- **Решение:** `Icon` через `React.createElement` вместо PascalCase-переменной.
  **Почему:** ESLint-правило `react/no-unstable-nested-components` срабатывает на присваивание компонента в теле другого компонента — иначе была бы ошибка lint, ломающая CI.

- **Решение:** Закрытие PromoPopupBanner в новом E2E через try/catch (best-effort).
  **Почему:** В dev-БД попапа нет, тест должен работать и локально, и на проде.

---

## 4. Проблемы и риски

- ⚠️ Lint warnings — 56 (pre-existing). Errors — 0. Не вводил новых warning'ов, ничего не правил из старых.
- ⚠️ Один e2e-тест `tests/e2e/leads-flow.spec.ts` — «submit без чекбокса не отправляется» — провалился локально (timeout на клик по кнопке), но это **не связано с моими правками**: он провалился до начала работ (был flaky pre-existing).
- ⚠️ Я не удалял каталог/товары/изображения из БД — это технический долг. Если когда-то клиент решит, что хочет освободить место, нужно дополнительной задачей сделать `DROP TABLE products, categories, product_images CASCADE` (предварительно убрать FK из orders/reviews).
- ⚠️ `/admin/products` и `/admin/categories` всё ещё рендерят админ-CRUD удалённого каталога. Они не в навигации, но доступны по прямому URL. Можно прибить за отдельную задачу — там много кода, который ничего не делает.

---

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

Ничего блокирующего. Изменения уже на проде, всё работает.

Опционально:
- [ ] Решить, оставлять ли `/admin/products` / `/admin/categories` (orphan-CRUD) или удалить за следующую итерацию
- [ ] Решить, дропать ли таблицы `products` / `categories` / `product_images` из БД (на сейчас — оставлены)

---

## 6. Задачи для следующего агента

1. **tester:** прогнать full e2e (`pnpm test:e2e`) против `https://erfgv.website` — проверить, что не сломалась витрина (Hero CTA, FAQ, портфолио, контакты, чекаут не задействован).
2. **tester:** проверить, что в админке (`https://erfgv.website/admin/login` → admin / tzUkuPbc8uo3q0HOnqwcGLHmJfcU) во всех формах редактирования меню/услуг placeholders «`/services` или https://...» вместо `/catalog`.
3. **content-manager:** проверить через `/admin/content/services`, что `href` всех услуг — `/services` (не `/catalog/...`). Если нужен deep-link — пусть введут полный URL.
4. **seo-specialist (опционально):** убедиться, что Yandex Webmaster и Google Search Console увидят 308-редиректы и обновят индексы (обычно автоматически, через 1–4 недели).

---

## 7. Контекст для следующего агента

- `CLAUDE.md` (в корне репо `2x2-shop` и в `WORK/1clin`) — общий брифинг
- `agents/handoffs/USER-ACTIONS.md` — текущие висящие задачи на пользователя
- Последние коммиты: `git log --oneline -5` (`0d7ccdc`, `059c23a`, `15efb22`, `a516016`)

---

## 8. Финальные проверки на проде

```
$ curl -sI https://erfgv.website/catalog | grep -E "HTTP|Location"
HTTP/1.1 308 Permanent Redirect
Location: /services

$ curl -sI https://erfgv.website/catalog/svetovye-bukvy | grep -E "HTTP|Location"
HTTP/1.1 308 Permanent Redirect
Location: /services

$ curl -sI https://erfgv.website/product/test | grep -E "HTTP|Location"
HTTP/1.1 308 Permanent Redirect
Location: /services

$ curl -sI https://erfgv.website/services | head -1
HTTP/1.1 200 OK

$ curl -s https://erfgv.website/ | grep -c "/catalog"
0

$ curl -s https://erfgv.website/ | grep -c "/product/"
0

$ curl -s https://erfgv.website/calculator | grep -c "/catalog"
0

# E2E против прода:
$ PLAYWRIGHT_BASE_URL=https://erfgv.website PLAYWRIGHT_SKIP_SERVER=1 \
    pnpm exec playwright test tests/e2e/services-order-cta.spec.ts
✓ клик открывает QuoteModal с pre-fill названия услуги (4.4s)
1 passed
```

Все локальные проверки:

```
$ pnpm typecheck
> tsc --noEmit
(no output, exit 0)

$ pnpm lint
✖ 56 problems (0 errors, 56 warnings)  # pre-existing, не вводил новых

$ pnpm test
Test Files  44 passed (44)
Tests  596 passed (596)

$ pnpm build
✓ Compiled successfully
ƒ /services, /services/[slug]    — есть
(no /catalog, no /product/)
```
