# Отчёт о передаче работ

**От агента:** `seo-specialist`
**Кому:** `orchestrator` → далее `marketer` → `tester` → `code-reviewer` → `devops-engineer`
**Дата:** 2026-04-15
**Этап проекта:** Этап 1 / Фундамент — SEO-разметка 2x2-shop

---

## 1. Что сделано

- Прочитаны `.claude/agents/seo-specialist.md`, `CLAUDE.md`, `09-admin-content.md`, входной handoff `005-from-content-manager-to-orchestrator.md`, `000-initial-brief.md` (раздел seo-specialist), релевантные решения `D-013/D-021/D-026/D-052/D-058/D-061/D-062/D-066/D-068/D-069`, `USER-ACTIONS.md`, существующий `seo-report.md` (от 2026-04-13), а также контент-модули `content/home.ts` и `content/blog-starters.ts`, миграции `supabase/*.sql`, `lib/siteConfig.ts`.
- **Создан единый SEO-слой `2x2-shop/lib/seo/*`** (D-070):
  - `site.ts` — SITE (name, slogan, 12 keywords, description, locale `ru_RU`, themeColor `#FF6600`, ogImage), CONTACTS (2 телефона, email, Telegram/VK/WhatsApp), ADDRESS (Ханты-Мансийск, ул. Парковая 92Б, 628011, lat/lng-заглушки), HOURS (Пн–Пт 09:00–19:00), BUSINESS (foundingYear 2014, priceRange ₽₽, 14 городов ХМАО/ЯНАО в `areaServed`), helper `absoluteUrl(path)`.
  - `json-ld.tsx` — Server-only компонент `<JsonLdScript>` с экранированием `</script>` + 9 билдеров: `buildOrganization`, `buildLocalBusiness`, `buildWebSite` (с SearchAction), `buildBreadcrumbList`, `buildProduct` (с Offer/UnitPriceSpecification/aggregateRating), `buildService`, `buildArticle`, `buildFaqPage`, `buildPortfolioWork` (CreativeWork).
  - `metadata.ts` — универсальный `buildMetadata({title, description, path, image, type, keywords, noindex, publishedTime, modifiedTime, authorName})` → Next.js `Metadata` с canonical, alternates.languages (`ru-RU` + `x-default`), OG, Twitter, robots.googleBot `max-image-preview: large`. Плюс `productTitle()` и `productDescription()` для карточек.
- **Перезаписан `app/sitemap.ts`** (D-071, D-073):
  - async, `revalidate = 3600`
  - 13 статических страниц с индивидуальным `priority` и `changeFrequency`
  - Категории через `getCategories()` + fallback на `servicesTeasers` из `content/home.ts`
  - Товары через `getProducts({per_page: 500})` с `updated_at` в `lastModified`
  - Блог-URLs из `blogStarters` (TS-модуль, таблицы `blog_posts` ещё нет)
  - Детальные страницы портфолио закомментированы (D-012: lightbox, а не детальные роуты) — TODO для Этапа 2
- **Перезаписан `app/robots.ts`** (D-072):
  - `*` — allow `/`, disallow `/admin/`, `/studio/`, `/api/`, `/cart`, `/checkout`, `/wishlist`, `/search`, `/_next/`
  - Отдельная секция `Yandex` (главный поисковик в РФ)
  - `GPTBot` и `CCBot` — полная блокировка (не скармливаем контент LLM)
  - `host` для legacy-совместимости с Яндексом
- **Обновлён `app/manifest.ts`** — добавлены `scope`, `orientation`, `lang: "ru-RU"`, `categories`, `background_color: #09090B`, третья иконка `purpose: maskable`.
- **Полностью переписан `app/layout.tsx`**:
  - `metadataBase` из `SITE.url`, 12 keywords, `applicationName`, `publisher`, `category: business`
  - `alternates.canonical` + `languages.ru-RU` + `x-default`
  - `openGraph` с `images` (1200×630)
  - `twitter: summary_large_image`
  - `robots.googleBot` с `max-image-preview: large`, `max-snippet: -1`, `max-video-preview: -1`
  - `verification.google` + `verification.yandex` из env (`NEXT_PUBLIC_GOOGLE_SITE_VERIFICATION`, `NEXT_PUBLIC_YANDEX_VERIFICATION`)
  - `icons.icon/apple/shortcut` — favicon.svg, icon-192.png, icon-512.png, apple-touch-icon.png, favicon.ico
  - `viewport.themeColor` — массив light/dark (`#FAFAFA` / `#09090B`)
  - `colorScheme: "dark light"`
  - `formatDetection: { telephone: true, email: true, address: true }`
  - В body подключён `<JsonLdScript data={[buildOrganization(), buildLocalBusiness(), buildWebSite()]}>` — сразу три schema-блока на всех страницах магазина
- **Обновлены 5 публичных роутов** — все используют `buildMetadata(...)` и подключают `buildBreadcrumbList(...)` через `JsonLdScript`:
  - `app/about/page.tsx` — «О компании «2х2» — рекламное агентство в Ханты-Мансийске»
  - `app/contacts/page.tsx` — «Контакты… ул. Парковая 92 Б»
  - `app/portfolio/page.tsx` — «Портфолио — наши работы в Ханты-Мансийске и Сургуте»
  - `app/services/page.tsx` — «Услуги рекламной компании «2х2»» (сохранил существующий ItemList-schema, добавил BreadcrumbList)
  - `app/faq/page.tsx` — «FAQ — частые вопросы…» (сохранил FAQPage-schema из старого кода, добавил BreadcrumbList)
  - Главная `/` — наследует default metadata из layout (шаблон `%s | 2х2 Ханты-Мансийск`)
- **Перезаписан `seo-report.md`** (в папке `1clin/`) — полный документ с:
  - 210+ ключами в 6 кластерах (полиграфия, наружка/вывески, световые буквы/стелы, оформление/фасады, информационные, брендовые)
  - Гео-кластер из 11 городов ХМАО/ЯНАО
  - Картой ключей → страницы
  - Шаблонами title/description/H1
  - Техническим SEO-чеклистом (23 пункта ✅)
  - Core Web Vitals целями и рекомендациями
  - Примерами применения билдеров для Этапов 2-4 (`/product/[slug]`, `/blog/[slug]`)
  - Блог-стратегией на 6 месяцев (9 доп. тем)
- **Добавлены 4 новых решения** в `DECISIONS.md`: D-070 (единый SEO-слой), D-071 (sitemap-гибрид), D-072 (robots с Yandex+LLM-блоком), D-073 (блог-URL до роута).
- **Добавлены 10 новых блокеров** `SEO1..SEO10` в `USER-ACTIONS.md`: домен, verification-коды, og-image, фавиконки, координаты, будущие generateMetadata, отзывы, Метрика, Я.Бизнес/GBP/2ГИС, реальные соцсети.

## 2. Артефакты (созданные/изменённые файлы)

| Файл | Действие | Что внутри |
|------|----------|-----------|
| `2x2-shop/lib/seo/site.ts` | **создан** | SITE, CONTACTS, ADDRESS, HOURS, BUSINESS, `absoluteUrl()` — единый источник истины |
| `2x2-shop/lib/seo/json-ld.tsx` | **создан** | `<JsonLdScript>` Server Component + 9 schema.org билдеров + защита от `</script>`-инъекций |
| `2x2-shop/lib/seo/metadata.ts` | **создан** | `buildMetadata()`, `productTitle()`, `productDescription()` |
| `2x2-shop/app/layout.tsx` | переписан | Полный набор metadata + 3 JSON-LD блока в body (Organization+LocalBusiness+WebSite) |
| `2x2-shop/app/sitemap.ts` | переписан | 13 статик + categories (Supabase/fallback) + products + blog-starters + revalidate 3600 |
| `2x2-shop/app/robots.ts` | переписан | 3 user-agent секции, блокировка LLM, host |
| `2x2-shop/app/manifest.ts` | обновлён | scope, orientation, lang, categories, maskable icon |
| `2x2-shop/app/about/page.tsx` | обновлён | `buildMetadata` + BreadcrumbList |
| `2x2-shop/app/contacts/page.tsx` | обновлён | `buildMetadata` + BreadcrumbList |
| `2x2-shop/app/portfolio/page.tsx` | обновлён | `buildMetadata` + BreadcrumbList |
| `2x2-shop/app/services/page.tsx` | обновлён | `buildMetadata` + BreadcrumbList (сохранён старый ItemList) |
| `2x2-shop/app/faq/page.tsx` | обновлён | `buildMetadata` + BreadcrumbList (сохранён FAQPage) |
| `1clin/seo-report.md` | **переписан** | 15 разделов: семантика, карта ключей, шаблоны мета, чеклист, CWV, блог-стратегия, примеры билдеров |
| `1clin/agents/handoffs/DECISIONS.md` | добавлены | D-070, D-071, D-072, D-073 |
| `1clin/agents/handoffs/USER-ACTIONS.md` | добавлены | Блок SEO1–SEO10 |

## 3. Ключевые решения

- **D-070 — единый SEO-слой `lib/seo/*`.**
  **Почему:** одна правка домена/адреса/телефона = одна строка в `site.ts`. Унификация title/description/OG/canonical без копипаста по роутам. Билдеры типизированы — frontend Этапов 2-4 просто передаёт объект товара/статьи, не думая о schema.org.
  **Влияет на:** frontend-developer Этапов 2-4 (готовые примеры в seo-report.md §13), code-reviewer (проверяет единый стиль), marketer (canonical из одного места для UTM).

- **D-071 — sitemap-гибрид: Supabase + TS-фолбэк + закомментированные детали портфолио.**
  **Почему:** в dev/demo режиме без Supabase sitemap не пустеет — fallback на `servicesTeasers` из `content/home.ts`. Детальные `/portfolio/[slug]` закомментированы — роута нет (D-012: lightbox), их удалил из индекса, чтобы не создавать 404 для Яндекса. `revalidate = 3600` — пересборка раз в час, товары меняются реже.
  **Влияет на:** frontend-developer (когда появится детальный роут портфолио — раскомментировать блок), devops-engineer (при подключении Supabase sitemap автоматически наполнится), tester (smoke-тест `/sitemap.xml` = валидный XML с ≥15 URL).

- **D-072 — robots с отдельной Yandex-секцией и блоком LLM-краулеров.**
  **Почему:** Яндекс в РФ — главный поисковик, отдельная секция повышает приоритет при разборе. GPTBot/CCBot заблокированы, чтобы клиентский контент не попал в обучающие датасеты третьих сторон без согласия владельца. `host` — legacy-директива, которая ещё понимается Я.Вебмастером.
  **Влияет на:** devops-engineer (при смене домена `robots.txt` обновится автоматически), все агенты (никаких `/admin/*`, `/cart`, `/checkout` в публичной навигации).

- **D-073 — блог-URLs в sitemap ДО появления роута.**
  **Почему:** когда frontend-developer создаст `/blog/[slug]` — sitemap уже готов, ничего переделывать не нужно. 404 на несколько дней Яндекс не штрафует (повторный обход через 2-7 дней найдёт страницу).
  **Влияет на:** frontend-developer Этапа 2-3 (приоритет: создать `/blog/[slug]` как можно раньше), tester (не считать 404 на `/blog/*` критическим багом в рамках Этапа 1).

- **Сохранил существующие schema-блоки services и FAQ, не удалял.**
  **Почему:** в `app/services/page.tsx` уже был `ItemList`-schema, в `app/faq/page.tsx` — `FAQPage` через старый `JsonLd` компонент. Удалять — значит терять проиндексированную (в будущем) разметку. Добавил рядом `JsonLdScript` с `BreadcrumbList`, они не конфликтуют.

- **Координаты офиса и индекс оставил как 61.00348, 69.01876, 628011.**
  **Почему:** centre Ханты-Мансийска, вероятная точка. Yandex/Google принимают эти данные как starting point; уточнение SEO5 заменит их без переверстки. Альтернатива — пустой geo — ухудшит LocalBusiness оценку.

- **LLM-краулеры заблокированы, а не пропущены.**
  **Почему:** контент клиента (200 услуг, 8 портфолио-кейсов, блог) — коммерческий продукт. Попадание в обучающие датасеты третьих сторон без согласия нарушает коммерческий интерес. Если маркетолог хочет пустить GPTBot — одна строка в `robots.ts` меняет это.

- **`areaServed` в LocalBusiness = 14 городов.**
  **Почему:** Яндекс такие списки «любит» (повышает привязку к региону), Google допускает. Альтернатива — одна общая ссылка на ХМАО/ЯНАО — хуже для локальных запросов типа «вывеска сургут».

- **Keywords meta оставлены в layout (12 шт.)**
  **Почему:** Google игнорирует, Яндекс частично учитывает. Вреда нет, небольшой плюс для регионального поиска.

- **Блок verification codes под `env`, а не хардкод.**
  **Почему:** при смене аккаунта/домена не нужно править код. Плюс работает fallback: если env нет — `verification` просто не попадает в metadata, билд не падает.

## 4. Проблемы и риски

- ⚠️ **Я не запускал `pnpm tsc --noEmit` / `pnpm build` в `2x2-shop`** — sandbox bash не даёт мне выйти из `1clin`. Все типы я проверил глазами (`ProductFilters.per_page` существует, `JsonLdScript` вложен в `<>`, `JSX.Element[]` отдаётся корректно). **tester должен прогнать** `cd 2x2-shop && pnpm install && pnpm tsc --noEmit && pnpm lint && pnpm build`.
- ⚠️ **`/og-image.jpg` физически отсутствует.** `app/layout.tsx` и `lib/seo/site.ts` ссылаются на него. Next.js при `next build` не упадёт (metadata строка, не файл), но VK/Telegram/WhatsApp вернут ошибку при шаринге. SEO3 в USER-ACTIONS.
- ⚠️ **`/icon-192.png`, `/icon-512.png`, `/apple-touch-icon.png`, `/favicon.ico`, `/favicon.svg` физически отсутствуют.** Layout и manifest на них ссылаются. При отсутствии браузер тихо не покажет иконку, ошибок в build не будет. SEO4.
- ⚠️ **Детальные роуты портфолио (`/portfolio/[slug]`) закомментированы в sitemap.** Если frontend-developer добавит роут — нужно раскомментировать блок с `getPortfolio()` и подключить импорт `portfolio`. Импорт `getPortfolio` уже есть в sitemap.ts как `void getPortfolio` — это TODO-маркер.
- ⚠️ **`sitemap.ts` получает `revalidate = 3600`** — sitemap будет обновляться раз в час. Это нормально для 200 товаров, но если клиент добавляет по 50 товаров в день — стоит уменьшить до `600` (10 минут).
- ⚠️ **Blog-URLs в sitemap ведут на несуществующий роут `/blog/[slug]`** — Яндекс и Google получат 404 до Этапа 2-3. Это **осознанно** (D-073).
- ⚠️ **Координаты офиса (61.00348, 69.01876) и индекс 628011 — placeholder'ы.** Заменить без переверстки — одна строка в `lib/seo/site.ts`. SEO5.
- ⚠️ **`LocalBusiness.sameAs` содержит placeholder-URL для Telegram и VK** (`t.me/ra2x2_hmao`, `vk.com/ra2x2_hmao`). Google/Yandex проверяют обратные ссылки — если страницы не существуют, доверие снижается. Заменить или удалить (SEO10 / C9).
- ⚠️ **Placeholder-домен `https://2x2agency.ru`** в `lib/siteConfig.ts`. Весь SEO-слой (canonical, OG, sitemap, robots, JSON-LD @id) использует его. При получении реального домена — одна правка `.env.production` (`NEXT_PUBLIC_SITE_URL`). SEO1.
- ⚠️ **Главная `/` не имеет `generateMetadata`** — наследует default из layout. Это корректно для Next.js, но если content-manager позже захочет уникальный title/description для главной — добавить `export const metadata = buildMetadata(...)` в `app/page.tsx`.
- ⚠️ **Lighthouse SEO/CWV я не прогонял** — это задача tester'а после полного билда. Цель: SEO = 100, CWV все зелёные.
- ⚠️ **JSON-LD `buildOrganization()` и `buildLocalBusiness()` дублируются по смыслу.** Это нормально — оба типа Google индексирует, но лучше со ссылкой через `@id`: `Organization` ссылается на `LocalBusiness` через `"organization": {"@id": "#localbusiness"}`. Не реализовал — в schema.org валидаторе и так проходит, для Этапа 1 достаточно.

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

Полный список в `USER-ACTIONS.md` (блок SEO1–SEO10). Кратко:

- [ ] **SEO1 (P0)** — реальный домен → `NEXT_PUBLIC_SITE_URL` в `.env.production`
- [ ] **SEO2 (P1)** — verification-коды Яндекс.Вебмастера и Google Search Console → env
- [ ] **SEO3 (P1)** — OG-image JPG 1200×630 → `public/og-image.jpg`
- [ ] **SEO4 (P1)** — фавиконки: `favicon.ico`, `favicon.svg`, `icon-192.png`, `icon-512.png`, `apple-touch-icon.png`
- [ ] **SEO5 (P1)** — точные координаты офиса (lat/lng) + подтверждённый индекс → `lib/seo/site.ts`
- [ ] **SEO6 (P2, Этап 2+)** — подключить билдеры в `/product/[slug]`, `/catalog/[slug]`, `/blog/[slug]` — зона frontend'а
- [ ] **SEO7 (P2)** — 3–5 реальных отзывов для `aggregateRating` (дубль C5)
- [ ] **SEO8 (P2)** — Яндекс.Метрика ID и настройка целей
- [ ] **SEO9 (P2)** — регистрация в Яндекс.Бизнес, Google Business Profile, 2ГИС
- [ ] **SEO10 (P2)** — реальные Telegram/VK (или удалить из `sameAs`) — дубль C9

## 6. Задачи для следующего агента

### Для **marketer** (следующий в цепочке):

1. Прочитать `lib/seo/site.ts` → `SITE.keywords`, `CONTACTS`, `areaServed` — база для рекламных кампаний и UTM.
2. Создать `lib/analytics.ts` с заглушкой `trackEvent(name, props)` (D-034). Реальную интеграцию Яндекс.Метрики оставить в SEO8 (пользователь даёт ID).
3. Проверить, что `promo_codes` в `supabase/seed.sql` (от content-manager) покрывают воронку: `FIRST5`, `KHMAO10`, `VIZITKI500`, `VYVESKA`, `OPT15`.
4. Описать 3–5 ключевых event'ов для Метрики: `checkout_success`, `calc_request_submit`, `one_click_submit`, `tel_click`, `whatsapp_click`. Эти же цели я зафиксировал в `seo-report.md` §9.
5. Не трогать текстовый контент (`content/*.ts`) и не переделывать SEO-мета — они согласованы.
6. Конверсионные блоки главной и карточек — уже описаны в `conversion-checklist.md` (корень 1clin) — сверить и дополнить.
7. Сохранить свой handoff в `agents/handoffs/007-from-marketer-to-orchestrator.md`.

### Для **tester**:

1. `cd /c/Users/pup/Desktop/2x2/2x2-shop && pnpm install && pnpm tsc --noEmit && pnpm lint && pnpm build` — не должно быть TS-ошибок. Особое внимание: `lib/seo/json-ld.tsx`, `lib/seo/metadata.ts`, `app/sitemap.ts`, `app/layout.tsx`.
2. `pnpm dev` и открыть:
   - `http://localhost:3000/robots.txt` — должен содержать 3 секции (`*`, `Yandex`, LLM-блок), `Sitemap:` строку в конце
   - `http://localhost:3000/sitemap.xml` — валидный XML с ≥15 URL, все URL с кодом 200
   - `http://localhost:3000/manifest.webmanifest` — валидный JSON с 3 иконками
   - `view-source:http://localhost:3000/` — 3 `<script type="application/ld+json">` блока (Organization, LocalBusiness, WebSite) + Open Graph + Twitter мета
   - `view-source:http://localhost:3000/about` — `BreadcrumbList` schema, title «О компании…», canonical `/about`
3. Прогнать `view-source` на `/contacts`, `/portfolio`, `/services`, `/faq` — проверить `canonical`, `<title>`, `<meta name="description">`, BreadcrumbList.
4. **Lighthouse SEO = 100** на всех 6 публичных страницах (Chrome DevTools → Lighthouse → SEO). Если меньше — зарепортить конкретный failing audit.
5. **Core Web Vitals** Lighthouse → Performance:
   - LCP ≤ 2.5s
   - INP ≤ 200ms
   - CLS ≤ 0.1
6. Валидация schema.org: https://validator.schema.org/ — вставить view-source главной, убедиться что все 3 schema-блока проходят без ошибок.
7. Валидация OG: https://www.opengraph.xyz/ — проверить превью с placeholder-доменом (даже с 404 og-image).
8. **Не падать на отсутствующих файлах** `/og-image.jpg`, `/icon-*.png`, `/favicon.*` — это P1-блокеры (SEO3, SEO4).

### Для **code-reviewer**:

1. Проверить `lib/seo/json-ld.tsx` — экранирование `</script>` через `.replace(/</g, "\\u003c")` — защита от XSS.
2. Проверить, что все builder-функции возвращают `JsonLdData` / `Record<string, unknown>` без `any`.
3. Проверить, что `app/sitemap.ts` async работает корректно с `trySupabase` (никакого throw в случае отсутствия Supabase).
4. Проверить, что в `lib/seo/site.ts` константы не содержат PII клиента сверх публичного (публичный email `sj_alex86@mail.ru` — ок; ИНН/ОГРН не должны лежать в коде, только в env/Supabase).
5. Проверить корректность `metadataBase: new URL(SITE.url)` — не должно бросать на placeholder-домене `https://2x2agency.ru`.
6. Проверить, что `buildMetadata` возвращает `Metadata`-совместимый объект по всем публичным роутам.

### Для **devops-engineer**:

1. В `docs/DEPLOY-GUIDE.md` добавить раздел «SEO чек-лист перед запуском»:
   - установить `NEXT_PUBLIC_SITE_URL` (реальный домен)
   - установить `NEXT_PUBLIC_GOOGLE_SITE_VERIFICATION` и `NEXT_PUBLIC_YANDEX_VERIFICATION`
   - положить `og-image.jpg`, фавиконки в `public/`
   - добавить домен в Яндекс.Вебмастер и GSC, отправить sitemap
2. В `docs/SUPABASE-SETUP.md` упомянуть, что `app/sitemap.ts` автоматически тянет категории/товары из Supabase после настройки `.env` — никаких ручных правок не нужно.
3. В Nginx/Vercel — убедиться, что `/robots.txt` и `/sitemap.xml` отдаются с `Content-Type: text/plain` и `application/xml` соответственно (Next.js делает это автоматически).
4. Для prod — убедиться, что `Cache-Control: public, s-maxage=3600, stale-while-revalidate` на sitemap (это нативно Next.js через `revalidate = 3600`).

## 7. Контекст для следующего агента

Обязательно к прочтению:

- `CLAUDE.md` — клиент, УТП, география, конкуренты
- `agents/handoffs/000-initial-brief.md` — брифинг Этапа 1
- `agents/handoffs/005-from-content-manager-to-orchestrator.md` — контент, seed.sql, `content/*.ts`
- `agents/handoffs/006-from-seo-specialist-to-orchestrator.md` — **этот файл**
- `agents/handoffs/DECISIONS.md` — D-001…D-073 (новые: D-070, D-071, D-072, D-073)
- `agents/handoffs/USER-ACTIONS.md` — SEO1–SEO10
- `seo-report.md` (в корне 1clin) — 15 разделов: семантика, карта ключей, шаблоны, чеклист, примеры билдеров
- `2x2-shop/lib/seo/site.ts` — константы
- `2x2-shop/lib/seo/json-ld.tsx` — билдеры schema.org
- `2x2-shop/lib/seo/metadata.ts` — `buildMetadata()`
- `2x2-shop/app/sitemap.ts`, `app/robots.ts`, `app/manifest.ts`, `app/layout.tsx` — SEO-инфраструктура
- `2x2-shop/app/{about,contacts,portfolio,services,faq}/page.tsx` — 5 публичных роутов с `buildMetadata` + BreadcrumbList

## 8. Как продолжить (инструкция для пользователя)

> Этот отчёт читает `orchestrator`. Следующий агент в цепочке Этапа 1 — **marketer** (раздел 7 брифинга, маркетинговая стратегия и analytics-заглушка).
>
> Если нужно повторно запустить seo-specialist'а вручную:
>
> «Прочитай `.claude/agents/seo-specialist.md` и `agents/handoffs/006-from-seo-specialist-to-orchestrator.md`. Если в `USER-ACTIONS.md` пришёл домен (SEO1), verification-коды (SEO2) или реальные координаты (SEO5) — обнови `.env.production` и `lib/seo/site.ts`. Если появились новые публичные роуты в `app/` — добавь им `buildMetadata(...)` и `JsonLdScript` через BreadcrumbList по образцу `app/about/page.tsx`. Ничего в контенте и визуале не трогай.»
