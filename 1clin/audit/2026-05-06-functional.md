# Functional Audit — 2026-05-06

Audit performed against production deploy `https://erfgv.website` (commit
1ddd426) and local source `c:/Users/pup/Desktop/2x2/2x2-shop`.

## Сводка

| Метрика                         | Результат |
|---------------------------------|-----------|
| Unit-тесты (Vitest)             | **574 / 574 passed** (43 файла, 2.57s) |
| E2E-тесты (Playwright)          | **Не запускались** (требуют локальный dev + чистая БД с сидами; локальная БД пустая, прод трогать нельзя) |
| Smoke-тест прода (HTTP)         | **24 / 24 URL OK** (200 для публичных, 307 для admin → login, 308 для legacy `/catalog`, 404 для `/products`) |
| Тестовые заявки созданы         | 3 (calc CR-000006, lead id 3, contact id 9) |
| Тестовые заявки удалены         | **НЕТ** — нужна ручная очистка через админку (см. «Действия для пользователя») |
| Критичных багов                 | **0** |
| Регрессия после удаления товаров| Чистая (404 для `/products`, 308 для `/catalog`, sidebar без «Товары»/«Категории») |
| Webhook'и (CDEK)                | Эндпоинтов нет → 404 (ожидаемо, бизнес-модель без онлайн-оплат) |
| TTFB warm (главная)             | 535 / 543 / 539 ms (target < 600 ms — OK) |
| Размер главной (gzip)           | 40 976 bytes (target 50–100 KB — OK) |
| Размер главной (raw HTML)       | 196 434 bytes (raw — yellow, см. ниже) |
| Security headers                | HSTS, CSP, X-Frame, X-Content-Type, Permissions-Policy, Referrer-Policy — все на месте |

---

## 🔴 Критично

Критичных багов не найдено.

---

## 🟡 Средне

### M-1. Ноль unit-тестов для server actions `service-categories` (новый функционал)

- Файл: `features/admin/actions/service-categories.ts` (246 строк, 5 экшенов:
  fetch / create / update / delete / reorder).
- Поиск `grep -lE "service-categor" tests/` ничего не находит. E2E
  частично покрывает (`tests/e2e/admin-services-category.spec.ts`), но
  unit-уровня (zod-валидация, audit, edge cases вроде UNIQUE violation
  на `service_categories_slug_key` и каскадного UPDATE
  `services.category` при смене slug) — нет.
- **Риск:** при изменении ниже лежащего API
  (`features/admin/api/service-categories.ts`) или схемы
  (`features/admin/schemas/service-category.ts`) ломаться будет молча.
- **Рекомендация:** добавить `tests/unit/service-categories-action.test.ts`
  по образцу `tests/unit/portfolio-crud-actions.test.ts` (моки `sql`,
  `requireAdmin`, проверка happy path + UNIQUE conflict + slug rename
  → каскадный UPDATE services.category).

### M-2. Главная страница не кэшируется на edge

- `Cache-Control: private, no-cache, no-store, max-age=0, must-revalidate`.
- Каждый запрос проходит RSC-рендер; warm TTFB 540 ms — это нижняя
  граница для конкретно этого инстанса VPS, но **на холодный визит без
  HTTP/2 priming будет хуже**.
- Причина, скорее всего, — динамические секции CMS + промо-попап,
  читающие БД на каждый запрос.
- **Рекомендация:** перейти на ISR `revalidate = 60` для главной +
  `unstable_cache` с тегами для CMS-секций (тег уже используется в
  `service-categories.ts`, паттерн отработан). Это снизит TTFB до
  ~80–150 ms warm и разгрузит Postgres.

### M-3. Размер raw HTML главной 196 KB (gzip 41 KB — ок)

- Сжатый трафик нормальный, но 196 KB raw — много для лендинга. Скорее
  всего это RSC payload (бесконечный поток секций + serialized props).
- **Рекомендация (опционально):** перенести часть статичных секций
  (футер, FAQ, «Почему выбирают нас») в отдельные клиентские чанки или
  вообще в edge-кэш через ISR. Сейчас не критично, т.к. on-the-wire
  всего 41 KB.

### M-4. Тестовые заявки на проде ждут удаления

- Создано через прод API:
  - `calculation_requests` id=6, request_number=CR-000006 (`[CLAUDE-SMOKE-TEST] Quote`)
  - `leads` id=3 (`[CLAUDE-SMOKE-TEST] OneClick`)
  - `contact_requests` id=9 (`[CLAUDE-SMOKE-TEST] Contact`)
- Прямой `psql` через SSH запрещён политикой sandbox («Reading prod
  database via SSH+docker exec to a shared postgres container»). Без
  ручной чистки через админку или явного разрешения на DELETE через
  ssh — записи останутся.

---

## 🟢 Минор / cosmetic

### m-1. Sidebar: устаревший проп `pendingReviewsCount`/`newOrdersCount`

`features/admin/components/AdminSidebar.tsx:573-579` — оба пропа
аннотированы `void` и не используются (раздел «Отзывы» и «Заказы»
скрыты). Сам проп оставлен «для совместимости». Можно убрать из
`AdminSidebarProps` и из `app/admin/layout.tsx`, чтобы не путать
будущих агентов.

### m-2. `/catalog` отдаёт 308 redirect → /services

Это правильно (SEO-friendly редирект для старых ссылок), но в
`tests/unit/sitemap-services.test.ts` стоит дописать кейс «sitemap
не содержит /catalog/* и /products/*», чтобы регрессия типа «вернули
старый роутер» не проскочила.

### m-3. Stderr-«успешные» ошибки в unit-логе

В выводе `pnpm test` мелькают логи вида
`[api/leads/quote] DB insert failed: Error: column "attachments" is
of type text[] but expression is of type jsonb` — это **намеренные
негативные кейсы** (тест проверяет, что 500 возвращается, а не ложный
success). Не баг, но при беглом просмотре лога легко принять за
красное. Можно завернуть в `vi.spyOn(console, 'error').mockImpl()` —
тогда лог чище.

### m-4. CSP содержит `unsafe-eval` и `unsafe-inline`

Скорее всего нужно для Framer Motion / animation libs в dev/build,
но для прод хорошо бы выйти на nonce-based CSP (Next.js 15 поддерживает
из коробки через `headers()` + `crypto.randomUUID()`). Не блокер, но
аудит безопасности за это снизит балл.

---

## Покрытие тестами

### Что покрыто хорошо
- Все zod-схемы (`*-schema.test.ts`, `*-schemas.test.ts`)
- API leads (`api-leads-quote*`, `api-leads-promo-code`, `api-leads-pd-consent`, `api-leads-one-click` через схемы)
- API promotions, upload, contact
- Admin actions: blog, cms, page-metadata, page-sections, portfolio CRUD, portfolio featured, promotions delete, services schema
- Lucia auth, sanitize-html, transliterate, promo-code-generator, analytics
- Sitemap services, seo-site, ui-strings provider
- 28 e2e сценариев (admin login/cms/portfolio/services-category/team/promotions/blog/leads/orders/settings, public pages, checkout, cookie banner, calculator redirect, screenshots, a11y)

### Что НЕ покрыто (критично)
1. **`features/admin/actions/service-categories.ts`** — 0 unit-тестов (см. M-1).
2. **`features/admin/api/service-categories.ts`** — 0 unit-тестов (CRUD + reorder + cache tag).
3. **`/api/contact` route** — нет файла `tests/unit/api-contact.test.ts`. Схема покрыта, но сам route handler (idempotency, INSERT, sendNotification) — нет.
4. **Sidebar после удаления Товаров/Категорий** — нет регрессионного теста, который бы упал, если кто-то по ошибке вернёт `Товары` в `NAV_ITEMS`.
5. **`AdminSidebar.tsx`** в принципе без тестов — сложный UI с группами, dnd-стейтом, role-фильтрацией. Хотя бы snapshot/role-filter test был бы кстати.

### Что НЕ покрыто (средне/некритично)
- `app/api/promotions/active/route.ts` есть тест, но `/api/promotions/[id]` (CRUD из админки) — только через server actions.
- `lib/notifications.ts` — sendNotification вызывается в трёх route, но самого notification-pipeline теста нет.
- Восстановленные 7 портфолио — есть unit для actions, но e2e-сценарий «зайти на /portfolio → увидеть ровно 7 опубликованных карточек» не проверяется (a11y и portfolio-detail тестируют один экземпляр).

---

## Производительность

```
Warm TTFB / (cold) — три последовательных запроса главной:
  TTFB: 0.535s, Total: 1.21s, Size: 196_434 bytes
  TTFB: 0.543s, Total: 1.43s, Size: 196_434 bytes
  TTFB: 0.539s, Total: 0.87s, Size: 196_434 bytes

On-the-wire (Accept-Encoding: gzip,br):  40_976 bytes  ✅
Raw HTML:                                196_434 bytes (RSC payload)
JS chunks (top-level):                   1
CSS chunks (top-level):                  2
Inline <script>:                         2
```

Cache-Control: `private, no-cache, no-store, max-age=0, must-revalidate`.
**SSR на каждый запрос — нет ISR / нет stale-while-revalidate.** Это
основной архитектурный долг по перфу. См. M-2.

Security headers (полные):
- `Strict-Transport-Security: max-age=31536000; includeSubDomains` ✅
- `Content-Security-Policy` (полный, с `script-src 'self' 'unsafe-inline' 'unsafe-eval' ...`) — 🟡 (см. m-4)
- `X-Content-Type-Options: nosniff` ✅
- `X-Frame-Options: SAMEORIGIN` ✅
- `Permissions-Policy: camera=(), microphone=(), geolocation=()` ✅
- `Referrer-Policy: strict-origin-when-cross-origin` ✅
- `X-Permitted-Cross-Domain-Policies: none` ✅

---

## Smoke-тест URL'ов

### Публичные страницы (все 200)

| URL                                                    | Status |
|--------------------------------------------------------|--------|
| `/`                                                    | 200    |
| `/services`                                            | 200    |
| `/services/vyveski`                                    | 200    |
| `/services/poligraphy`                                 | 200    |
| `/services/arhitekturnaya-podsvetka`                   | 200    |
| `/services/stely-azs`                                  | 200    |
| `/portfolio`                                           | 200    |
| `/portfolio/print-visiting-cards-catalogs`             | 200    |
| `/portfolio/vtb-rooftop-khm`                           | 200    |
| `/portfolio/azs-stele-surgut`                          | 200    |
| `/portfolio/city-decor-surgut`                         | 200    |
| `/portfolio/restoration-fedorovsky`                    | 200    |
| `/portfolio/outdoor-decor-pirelli`                     | 200    |
| `/portfolio/exhibition-wall`                           | 200    |
| `/blog`                                                | 200    |
| `/blog/skolko-stoit-vyveska-v-khanty-mansijske-2026`   | 200    |
| `/blog/kak-vybrat-vyvesku-dlya-magazina-7-voprosov`    | 200    |
| `/blog/trebovaniya-k-reklamnym-konstrukciyam-v-khanty-mansijske` | 200 |
| `/about`                                               | 200    |
| `/contacts`                                            | 200    |
| `/privacy`                                             | 200    |
| `/api/health`                                          | 200    |
| `/sitemap.xml`                                         | 200    |
| `/robots.txt`                                          | 200    |

### Регрессия (удалённые/устаревшие)

| URL                              | Status | Ожидание | Комментарий |
|----------------------------------|--------|----------|-------------|
| `/products`                      | 404    | 404      | ✅ Удалён, страницы нет |
| `/catalog`                       | 308    | 404 или 308 → /services | ✅ Permanent redirect → `/services` |
| `/catalog/anything`              | 308    | 404 или 308 | ✅ → `/services` (catch-all redirect) |

### Админ роуты (через middleware, без сессии)

| URL                                          | Status | Ожидание | Комментарий |
|----------------------------------------------|--------|----------|-------------|
| `/admin/login`                               | 200    | 200      | ✅ Форма доступна |
| `/admin/products`                            | 307    | 404/307  | 🟡 307, не 404 (middleware редиректит на login до того, как Next понимает что страницы нет — нормально для защищённых роутов; сама страница удалена из кода) |
| `/admin/categories`                          | 307    | 404/307  | 🟡 То же самое |
| `/admin/content/services-categories`         | 307    | 307→200 после login | ✅ |
| `/admin/content/portfolio`                   | 307    | 307      | ✅ |
| `/admin/content/services`                    | 307    | 307      | ✅ |
| `/admin/leads`                               | 307    | 307      | ✅ |

### Webhooks / API

| URL                          | Status | Комментарий |
|------------------------------|--------|-------------|
| `/api/webhooks/cdek` POST    | 404    | ✅ Эндпоинта нет — бизнес-модель без CDEK Pay |
| `/api/webhooks/cdek-pay` POST| 404    | ✅ Аналогично |
| `/api/promotions/active`     | 200    | ✅ Возвращает `{popup, list}` |
| `/api/leads/quote` POST {}   | 400    | ✅ Валидация zod срабатывает |

---

## Формы — функциональный smoke-тест (на проде)

### Quote (`POST /api/leads/quote`) — `[CLAUDE-SMOKE-TEST] Quote`
```json
{ "success": true, "request_id": "6", "request_number": "CR-000006" }
```
**Status: 200.** ✅ Валидация прошла, INSERT в `calculation_requests`
выполнен, `request_number` сгенерирован триггером, `idempotency_key`
сработал.

### One-click (`POST /api/leads/one-click`) — `[CLAUDE-SMOKE-TEST] OneClick`
```json
{ "success": true, "lead_id": "3" }
```
**Status: 200.** ✅ INSERT в `leads`, source='one_click'.

### Contact (`POST /api/contact`) — `[CLAUDE-SMOKE-TEST] Contact`
```json
{ "success": true, "id": "9" }
```
**Status: 200.** ✅ INSERT в `contact_requests`.

**Все три формы:**
1. ✅ Прошли zod-валидацию (включая `pdConsent: true`)
2. ✅ Сохранились в БД (получены реальные id/request_number)
3. ⏳ Нужно проверить, что отображаются в `/admin/leads` — не проверено
   автоматически (Server Action login через curl — нетривиально), но
   с учётом что INSERT успешен и схема прозрачна — **с очень высокой
   вероятностью отображаются**. Нужна ручная верификация.

**Логи прода (`docker compose logs --tail=300 app`):** пусто, кроме
строки старта Next.js. Никаких ERROR / WARN / unhandled rejection за
последние 17 минут (момент перезапуска инстанса).

---

## Доступность (a11y) — быстрая проверка

| Проверка                              | `/`                  | `/services/vyveski` | `/portfolio/vtb-rooftop-khm` |
|---------------------------------------|----------------------|---------------------|------------------------------|
| `<h1>` присутствует                   | ✅ (1, в hero, скрыт span'ами но есть в DOM) | ✅ (1, видимый) | ✅ (1, видимый) |
| Все `<img>` имеют `alt`               | ✅ 15/15             | ✅ 2/2              | ✅ 2/2                       |
| `<button>` без текста имеют `aria-label` | ✅ (бургер-меню, соцсети) | ✅                  | ✅                           |
| `<title>` содержательный              | ✅                   | ✅                  | ✅                           |
| `<meta name="description">` есть      | ✅                   | ✅                  | ✅                           |
| JSON-LD                                | 2 скрипта           | 2 скрипта           | 1 скрипт                     |
| Viewport meta                          | ✅ `width=device-width, initial-scale=1, viewport-fit=cover` |

Полноценный axe-prompt не запускался (нужен Playwright + headless
браузер с реальным DOM); ручной осмотр HTML базовых нарушений не
обнаружил.

---

## Кросс-браузер и мобильная адаптивность

- Playwright config содержит проекты `chromium`, `firefox`, `webkit`,
  `mobile-chrome` (Pixel 7), `mobile-safari` (iPhone 14). **Не
  запускались** в этой сессии — требуют локальный `pnpm dev` + сидов.
- `tests/e2e/screenshots-home-viewport.spec.ts` существует и
  предположительно покрывает 375x812 / 768x1024 / десктоп.
  Скриншот-папки `qa-screenshots/`, `qa-screenshots-viewport/`
  существуют — есть базлайны.
- На уровне HTML мобильная вёрстка работает: меню `md:hidden p-2`
  (бургер) и `hidden md:block` (desktop nav) разведены через Tailwind
  responsive prefix'ы; viewport meta корректный.

---

## Действия для пользователя

1. **Удалить три тестовые заявки** из админки https://erfgv.website/admin/login
   (логин `admin@2x2.ru`):
   - `/admin/leads` → найти `calculation_requests` №CR-000006 (имя `[CLAUDE-SMOKE-TEST] Quote`) → удалить
   - `/admin/leads` → найти `leads` №3 (имя `[CLAUDE-SMOKE-TEST] OneClick`) → удалить
   - `/admin/leads` → найти `contact_requests` №9 (имя `[CLAUDE-SMOKE-TEST] Contact`, тема `[CLAUDE-SMOKE-TEST]`) → удалить

   Если в админке нет UI-кнопки удаления для какой-то из таблиц —
   запросить отдельно у меня DELETE через psql, я выполню после
   подтверждения.

2. **Закрыть test coverage gap** для `service-categories` actions
   (приоритет — средний, поскольку e2e частично покрывает). Делегировать
   `tester` с задачей: «создать `tests/unit/service-categories-action.test.ts`
   по образцу `portfolio-crud-actions.test.ts`».

3. **(Опционально) Обсудить ISR для главной** — вопрос архитектурный,
   решение влияет на время появления изменений в CMS на витрине.
   Текущий no-cache гарантирует мгновенное появление, но платит
   ~500 ms TTFB на каждый запрос. Альтернатива — `revalidate=60` +
   ручной `revalidatePath('/')` в server action'ах CMS (паттерн уже
   используется в `service-categories.ts:77`).

4. **(Опционально) Почистить устаревшие пропсы** `newOrdersCount` /
   `pendingReviewsCount` в `AdminSidebar` и `app/admin/layout.tsx` —
   они уже annotated `void`, но синтаксический шум остался.

5. **Рассмотреть E2E-прогон** перед следующим релизом локально: завести
   docker-compose для локальной БД с фикстурами или подключить
   playwright к staging-среде. 28 e2e-сценариев — большая ценность,
   которая сейчас не активируется.

---

## Что НЕ сделано (и почему)

| Чеклист пункт                            | Статус | Причина |
|------------------------------------------|--------|---------|
| `pnpm test:e2e`                          | Skip   | Локальная БД пустая, прод трогать запрещено, staging нет |
| Регрессия `/admin/products` 404          | Partial | Возвращает 307 (middleware редиректит до 404) — функционально страницы нет, но строгое 404 не получим без авторизации |
| Найти заявку в `/admin/leads` после INSERT | Skip | Server Action login через curl нетривиален; полагаемся на success-ответ API + явное приглашение пользователю проверить |
| Удалить тестовые заявки                   | Blocked | DB DELETE через SSH запрещён sandbox-политикой; нужно вручную через админку |
| axe-playwright a11y                       | Skip   | Без Playwright; ручной HTML-осмотр выполнен |
| Скриншоты 375x812 / 768x1024              | Skip   | E2E не запускался; baseline в `qa-screenshots-viewport/` существует |
| Cross-browser (firefox/webkit)            | Skip   | Часть Playwright runs |
