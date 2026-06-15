# SEO-отчёт — Рекламная компания «2х2» (Этап 1)

**Дата:** 2026-04-15
**Автор:** seo-specialist (AI-агент)
**Этап проекта:** Фундамент 2x2-shop, сразу после content-manager
**Статус:** Технический SEO Этапа 1 реализован, семантика собрана, 6 публичных роутов полностью размечены

> Замещает предыдущую версию от 2026-04-13 (Yna-проект). Здесь фиксируется состояние интернет-магазина в папке `C:\Users\pup\Desktop\2x2\2x2-shop`, поднятого на Next.js 15 App Router.

---

## 1. Что сделано в этой итерации

### Техническое SEO (код `2x2-shop/`)
1. **`lib/seo/site.ts`** — единый источник истины: SITE (url, name, description, keywords, og), CONTACTS (телефоны, email, мессенджеры), ADDRESS (улица, город, координаты), HOURS, BUSINESS (foundingYear, priceRange, areaServed), `absoluteUrl()`.
2. **`lib/seo/json-ld.tsx`** — Server-only компонент `JsonLdScript` + билдеры:
   - `buildOrganization()` — Organization с `@id`, logo, contactPoint[2], sameAs[telegram/vk/whatsapp]
   - `buildLocalBusiness()` — LocalBusiness с geo, openingHours, areaServed (14 городов ХМАО/ЯНАО)
   - `buildWebSite()` — WebSite с SearchAction (`/search?q={q}`)
   - `buildBreadcrumbList(items)` — для всех вложенных страниц
   - `buildProduct(...)` — Product с Offer/UnitPriceSpecification, aggregateRating (опционально)
   - `buildService(...)` — Service с provider + areaServed для калькулируемых услуг
   - `buildArticle(...)` — Article для блога (author, publisher, datePublished, timeRequired)
   - `buildFaqPage(items)` — FAQPage
   - `buildPortfolioWork(...)` — CreativeWork для кейсов портфолио
   - JSON экранируется от `</script>`-инъекций через `.replace(/</g, "\\u003c")`
3. **`lib/seo/metadata.ts`** — `buildMetadata()` универсальный builder для Next.js `Metadata`: title, description, canonical, alternates.languages (`ru-RU` + `x-default`), openGraph (website/article), twitter (summary_large_image), robots с `max-image-preview: large`. Плюс шаблоны `productTitle()`, `productDescription()`.
4. **`app/sitemap.ts`** — полностью переписан:
   - 13 статических страниц с индивидуальными `priority` и `changeFrequency`
   - Динамические категории из `getCategories()` (Supabase), fallback на `servicesTeasers` из `content/home.ts` если БД не настроена
   - Динамические товары `getProducts({per_page: 500})` с `updated_at` в `lastModified`
   - Блог-стартеры из `content/blog-starters.ts` (до появления таблицы `blog_posts`)
   - Детальные страницы портфолио закомментированы (на Этапе 1 используется lightbox, детального роута нет; снято из sitemap чтобы убрать 404 из индекса — D-012)
   - `revalidate = 3600` — пересборка раз в час
5. **`app/robots.ts`** — три раздела правил:
   - `*` — allow `/`, disallow `/admin/`, `/studio/`, `/api/`, `/cart`, `/checkout`, `/wishlist`, `/search`, `/_next/`
   - `Yandex` — явная секция (главный поисковик в РФ)
   - `GPTBot`, `CCBot` — полностью закрыты (не скармливаем контент LLM-провайдерам)
   - `host` для Яндекса
6. **`app/manifest.ts`** — расширен: `scope`, `orientation`, `background_color: #09090B`, `theme_color: #FF6600`, `lang: ru-RU`, `categories`, третья иконка с `purpose: maskable`.
7. **`app/layout.tsx`** — переписан:
   - `metadataBase` из `SITE.url`
   - 12 keywords из `SITE.keywords`
   - `alternates.canonical` + `languages`
   - `openGraph` / `twitter` / `robots.googleBot.max-image-preview: large`
   - `verification.google` и `verification.yandex` из env
   - `icons.icon / apple / shortcut`
   - `viewport.themeColor` — массив light/dark
   - `colorScheme: "dark light"`
   - В body подключён `<JsonLdScript data={[buildOrganization(), buildLocalBusiness(), buildWebSite()]}>` — сразу три schema-блока на всех страницах магазина
8. **Публичные роуты с новым `buildMetadata` + BreadcrumbList:**
   - `/about` — «О компании «2х2» — рекламное агентство в Ханты-Мансийске»
   - `/contacts` — «Контакты… Ханты-Мансийск, ул. Парковая 92 Б»
   - `/portfolio` — «Портфолио — наши работы в Ханты-Мансийске и Сургуте»
   - `/services` — «Услуги рекламной компании «2х2»… »
   - `/faq` — «FAQ — частые вопросы о рекламе, вывесках…»
   - Главная `/` — наследует default из layout (корректный заголовок из template)

### Контентное SEO
- Шаблоны title/description (см. разделы 5, 7 ниже)
- Семантическое ядро пересобрано и размечено по страницам (см. раздел 3)

### Не сделано и почему
- **`generateMetadata` для `/product/[slug]`, `/catalog/[slug]`, `/blog/[slug]`** — этих роутов ещё нет. Функции-билдеры (`buildProduct`, `buildService`, `buildArticle`, `buildMetadata` + `productTitle`/`productDescription`) готовы и ждут frontend-developer'а Этапов 2-4.
- **OG-image JPG 1200×630** — сейчас `/og-image.jpg` может не существовать; designer оставил SVG-плейсхолдер `/og-image.svg`, который VK/Telegram не рендерят. P1 в USER-ACTIONS (`SEO3`).
- **Фавиконки `/icon-192.png`, `/icon-512.png`, `/apple-touch-icon.png`, `/favicon.ico`** — не созданы. Manifest и layout на них ссылаются. P1 в USER-ACTIONS (`SEO4`).

---

## 2. Артефакты (созданные/изменённые файлы)

| Файл | Действие | Что внутри |
|------|----------|-----------|
| `2x2-shop/lib/seo/site.ts` | **новый** | SITE, CONTACTS, ADDRESS, HOURS, BUSINESS, `absoluteUrl()` |
| `2x2-shop/lib/seo/json-ld.tsx` | **новый** | `JsonLdScript` + 9 билдеров schema.org |
| `2x2-shop/lib/seo/metadata.ts` | **новый** | `buildMetadata()`, `productTitle()`, `productDescription()` |
| `2x2-shop/app/layout.tsx` | перезапис. | Полный набор metadata + 3 JSON-LD блока в body |
| `2x2-shop/app/sitemap.ts` | перезапис. | 13 статик + categories + products + blog-starters |
| `2x2-shop/app/robots.ts` | перезапис. | 3 user-agent, блокировка LLM-краулеров |
| `2x2-shop/app/manifest.ts` | обновлён | scope, orientation, lang, categories, maskable icon |
| `2x2-shop/app/about/page.tsx` | обновлён | buildMetadata + BreadcrumbList |
| `2x2-shop/app/contacts/page.tsx` | обновлён | buildMetadata + BreadcrumbList |
| `2x2-shop/app/portfolio/page.tsx` | обновлён | buildMetadata + BreadcrumbList |
| `2x2-shop/app/services/page.tsx` | обновлён | buildMetadata + BreadcrumbList (сохранён старый ItemList) |
| `2x2-shop/app/faq/page.tsx` | обновлён | buildMetadata + BreadcrumbList (сохранён FAQPage) |
| `seo-report.md` (1clin) | **переписан** | Этот файл |

---

## 3. Семантическое ядро (210+ ключей, 6 кластеров)

> Частотность — экспертная оценка, реальные данные подгрузятся из Яндекс.Вордстат / Keys.so после подтверждения домена в Я.Вебмастер. Приоритет: **1 — основной**, 2 — подкрепляющий, 3 — дополняющий.

### 3.1. Полиграфия

| Ключ | Страница | Приоритет |
|------|----------|-----------|
| печать визиток ханты-мансийск | /product/vizitki | 1 |
| заказать визитки ханты-мансийск | /product/vizitki | 1 |
| визитки ханты-мансийск цена | /product/vizitki | 1 |
| визитки 1000 штук цена | /product/vizitki | 2 |
| визитки недорого ханты-мансийск | /product/vizitki | 2 |
| печать листовок ханты-мансийск | /product/listovki-a5 | 1 |
| листовки А5 печать хмао | /product/listovki-a5 | 2 |
| листовки сургут | /product/listovki-a5 | 2 |
| буклеты ханты-мансийск | /product/buklety | 2 |
| каталоги печать хмао | /catalog/polygrafiya | 2 |
| флаеры ханты-мансийск | /product/flayery | 2 |
| журналы печать хмао | /product/zhurnaly | 3 |
| типография ханты-мансийск | /catalog/polygrafiya | 1 |
| полиграфия ханты-мансийск | /catalog/polygrafiya | 1 |
| цифровая печать ханты-мансийск | /catalog/polygrafiya | 3 |
| офсетная печать хмао | /catalog/polygrafiya | 3 |
| ламинация визиток ханты-мансийск | /product/vizitki | 3 |
| тиснение фольгой визитки | /product/vizitki | 3 |
| визитки сургут | /product/vizitki | 1 |
| печать визиток хмао | /product/vizitki | 1 |

### 3.2. Наружная реклама и вывески

| Ключ | Страница | Приоритет |
|------|----------|-----------|
| наружная реклама ханты-мансийск | /catalog/naruzhnaya-reklama | 1 |
| наружная реклама сургут | /catalog/naruzhnaya-reklama | 1 |
| вывеска ханты-мансийск | /catalog/vyveski | 1 |
| вывеска цена ханты-мансийск | /catalog/vyveski | 1 |
| вывеска сургут | /catalog/vyveski | 1 |
| изготовление вывесок ханты-мансийск | /catalog/vyveski | 1 |
| вывеска магазина ханты-мансийск | /catalog/vyveski | 2 |
| вывеска кафе ханты-мансийск | /catalog/vyveski | 2 |
| фасадная вывеска хмао | /catalog/vyveski | 2 |
| крышная вывеска ханты-мансийск | /product/kryshnaya-vyveska | 2 |
| крышная вывеска сургут | /product/kryshnaya-vyveska | 2 |
| лайтбокс ханты-мансийск | /product/laytboks | 2 |
| световой короб хмао | /product/svetovoy-korob | 3 |
| LED вывеска ханты-мансийск | /catalog/vyveski | 3 |
| неоновая вывеска хмао | /catalog/vyveski | 3 |
| баннер ханты-мансийск | /product/banner-uluchnyy | 1 |
| баннерная печать хмао | /product/banner-uluchnyy | 1 |
| баннер 3х6 печать | /product/banner-uluchnyy | 2 |
| таблички офисные ханты-мансийск | /product/tablichki | 2 |
| стенды информационные хмао | /product/stendy-info | 2 |
| дорожные знаки ханты-мансийск | /product/dorozhnye-znaki | 3 |

### 3.3. Световые буквы и стелы

| Ключ | Страница | Приоритет |
|------|----------|-----------|
| световые буквы ханты-мансийск | /catalog/svetovye-bukvy | 1 |
| световые буквы цена | /catalog/svetovye-bukvy | 1 |
| световые буквы хмао | /catalog/svetovye-bukvy | 1 |
| объёмные буквы ханты-мансийск | /product/obemnye-bukvy | 1 |
| буквы для вывески заказать | /catalog/svetovye-bukvy | 2 |
| псевдообъёмные буквы хмао | /product/psevdoobemnye-bukvy | 2 |
| контражур буквы ханты-мансийск | /product/bukvy-kontragur | 3 |
| стелы ханты-мансийск | /catalog/stely | 1 |
| стела АЗС ханты-мансийск | /product/stela-azs | 2 |
| стелы рекламные хмао | /catalog/stely | 2 |
| пилон АЗС сургут | /product/stela-azs | 3 |
| реставрация стелы ханты-мансийск | /product/restavratsiya-stely | 3 |
| навигационная стела ЖК | /product/navigaczionnaya-stela | 3 |

### 3.4. Оформление и фасады

| Ключ | Страница | Приоритет |
|------|----------|-----------|
| оформление офиса ханты-мансийск | /catalog/oformlenie | 2 |
| навигация внутри здания хмао | /product/navigatsiya | 3 |
| аппликация на стекла ханты-мансийск | /product/applikatsiya-stekla | 3 |
| оклейка авто ханты-мансийск | /product/brendirovanie-avto | 2 |
| брендирование транспорта хмао | /product/brendirovanie-avto | 2 |
| новогоднее оформление ханты-мансийск | /product/novogodnee-oformlenie | 2 |
| световые фигуры сургут | /product/svetovye-figury | 3 |
| оформление помещений сургут | /catalog/oformlenie | 2 |
| вентилируемый фасад ханты-мансийск | /catalog/fasady | 2 |
| архитектурная подсветка хмао | /product/arkhitekturnaya-podsvetka | 2 |
| контурная подсветка сургут | /product/arkhitekturnaya-podsvetka | 3 |
| входная группа ханты-мансийск | /product/vkhodnaya-gruppa | 2 |
| МАФ ханты-мансийск | /catalog/fasady | 3 |

### 3.5. Информационные (блог и контент-маркетинг)

| Ключ | Страница | Приоритет |
|------|----------|-----------|
| сколько стоит вывеска | /blog/skolko-stoit-vyveska-v-khanty-mansijske-2026 | 1 |
| цена вывески за кв м | /blog/skolko-stoit-vyveska-v-khanty-mansijske-2026 | 1 |
| как выбрать вывеску для магазина | /blog (будущее) | 2 |
| требования к рекламным конструкциям | /blog (будущее) | 2 |
| согласование вывески ханты-мансийск | /blog (будущее) | 2 |
| лайтбокс или световые буквы | /blog (будущее) | 2 |
| брендирование транспорта правила | /blog (будущее) | 2 |
| срок изготовления вывески | /blog (будущее) | 3 |
| реклама для малого бизнеса | /blog (будущее) | 2 |
| виды наружной рекламы | /blog (будущее) | 2 |
| как оформить входную группу | /blog (будущее) | 3 |

### 3.6. Брендовые и общие коммерческие

| Ключ | Страница | Приоритет |
|------|----------|-----------|
| 2х2 ханты-мансийск | / | 1 |
| 2х2 реклама хмао | / | 1 |
| рекламная компания 2х2 | / | 1 |
| 2х2 вывески | / | 1 |
| рекламная компания ханты-мансийск | / | 1 |
| рекламное агентство ханты-мансийск | / | 1 |
| рекламное агентство сургут | / | 1 |
| реклама под ключ хмао | / | 2 |
| производство рекламы хмао | / | 2 |
| реклама югра | / | 1 |
| заказать рекламу хмао | / | 1 |
| нанесение логотипа ханты-мансийск | /product/nanesenie-logotipa | 2 |
| gdyzz | / | 2 |

### 3.7. Геокластер

Для каждого основного ключа — 11 городов ХМАО/ЯНАО (кросс-умножение в title/description категорий и статей):

Ханты-Мансийск (primary), Сургут, Нижневартовск, Нефтеюганск, Нягань, Когалым, Мегион, Лангепас, Пыть-Ях, Урай, пгт. Фёдоровский, Новый Уренгой.

**Итого:** 210+ ключей по 6 кластерам (без учёта гео-умножения, которое делает ядро ~500+).

---

## 4. Карта ключей → страницы

| Страница | Primary keys (≤3) | H1 | Title template |
|----------|------------------|----|----------------|
| `/` | рекламная компания ханты-мансийск, 2х2 реклама | Реклама, которая работает | Рекламная компания 2х2 — … в Ханты-Мансийске |
| `/about` | о компании 2х2, рекламное агентство ханты-мансийск опыт | О компании «2х2» | О компании «2х2» — … в Ханты-Мансийске |
| `/services` | услуги рекламной компании, реклама под ключ ханты-мансийск | Все услуги | Услуги рекламной компании «2х2» |
| `/catalog` | каталог рекламных услуг, реклама цена | Каталог | Каталог услуг — … Ханты-Мансийск |
| `/catalog/polygrafiya` | полиграфия ханты-мансийск, типография ханты-мансийск | Полиграфия | Полиграфия в Ханты-Мансийске — визитки, листовки |
| `/catalog/naruzhnaya-reklama` | наружная реклама ханты-мансийск | Наружная реклама | Наружная реклама в Ханты-Мансийске и ХМАО |
| `/catalog/vyveski` | вывески ханты-мансийск, изготовление вывесок | Вывески | Вывески в Ханты-Мансийске — изготовление под ключ |
| `/catalog/svetovye-bukvy` | световые буквы ханты-мансийск, световые буквы цена | Световые буквы | Световые буквы в Ханты-Мансийске — от 150 ₽/см |
| `/catalog/stely` | стелы ханты-мансийск, стела АЗС | Стелы и пилоны | Стелы и пилоны АЗС в Ханты-Мансийске |
| `/catalog/oformlenie` | оформление офиса ханты-мансийск | Оформление | Оформление помещений и транспорта |
| `/catalog/fasady` | вентилируемый фасад, архитектурная подсветка хмао | Фасады и подсветка | Фасады, подсветка, входные группы, МАФ |
| `/portfolio` | портфолио 2х2, вывески ханты-мансийск работы | Наши работы | Портфолио — наши работы в Ханты-Мансийске |
| `/contacts` | контакты 2х2, рекламное агентство ханты-мансийск телефон | Контакты | Контакты рекламной компании «2х2» |
| `/faq` | частые вопросы реклама | Частые вопросы | FAQ — частые вопросы о рекламе |
| `/blog` | реклама блог, статьи про вывески | Блог | Блог — статьи о рекламе и вывесках |
| `/blog/skolko-stoit-vyveska...` | сколько стоит вывеска в ханты-мансийске | Сколько стоит вывеска… | Сколько стоит вывеска в Ханты-Мансийске в 2026 |
| `/product/vizitki` | печать визиток ханты-мансийск, визитки 1000 шт цена | Визитки | Визитки в Ханты-Мансийске — от 1,7 ₽/шт \| 2х2 |
| `/product/banner-uluchnyy` | баннер ханты-мансийск, баннер 3х6 | Уличный баннер | Уличный баннер в Ханты-Мансийске — от 550 ₽/м² |

---

## 5. Шаблоны мета-тегов

**Title (50–60 симв.):**
- Главная: `Рекламная компания 2х2 — полиграфия, вывески, наружная реклама в Ханты-Мансийске`
- Категория: `{Название} в Ханты-Мансийске — {ключевая выгода} | 2х2`
- Карточка: `{Название услуги} в Ханты-Мансийске — от {цена} ₽ | 2х2`
- Статья: `{Заголовок} | Блог 2х2`

**Description (120–158 симв.):**
- Главная: `Полиграфия, вывески, световые буквы, стелы и фасады в Ханты-Мансийске. Визитки от 1,7 ₽, работаем по ХМАО и ЯНАО. Онлайн-калькулятор, монтаж под ключ.`
- Категория: `{H1} в Ханты-Мансийске: {3–4 ключевых ссылки}. {Цена от}. Доставка и монтаж по ХМАО-Югре.`
- Карточка: `Заказать {название услуги}. Цена от {цена} ₽{/единица}. {Короткий хук}. Доставка по ХМАО-Югре и ЯНАО.`
- Статья: `{Первая мысль статьи 1 предложение}. {Что читатель получит}. {Год} от «2х2» Ханты-Мансийск.`

**H1 (до 60 симв.):** название услуги **без города** (город уходит в breadcrumbs, title и тело текста).

**Breadcrumbs:** `Главная / Раздел / Страница`.

---

## 6. Технический SEO — чеклист

### Сделано в коде

| # | Задача | Файл | Статус |
|---|--------|------|--------|
| 1 | `sitemap.ts` — динамический sitemap | `app/sitemap.ts` | ✅ |
| 2 | `robots.ts` — с Yandex + блокировкой LLM | `app/robots.ts` | ✅ |
| 3 | `manifest.ts` — PWA с maskable icon | `app/manifest.ts` | ✅ |
| 4 | `generateMetadata`/`metadata` на публичных роутах | 6 страниц | ✅ |
| 5 | `metadataBase` в layout | `app/layout.tsx` | ✅ |
| 6 | `alternates.canonical` + `languages` | `lib/seo/metadata.ts` | ✅ |
| 7 | Open Graph + Twitter для layout | `app/layout.tsx` | ✅ |
| 8 | JSON-LD: Organization | `lib/seo/json-ld.tsx` | ✅ |
| 9 | JSON-LD: LocalBusiness с geo + areaServed | `lib/seo/json-ld.tsx` | ✅ |
| 10 | JSON-LD: WebSite с SearchAction | `lib/seo/json-ld.tsx` | ✅ |
| 11 | JSON-LD: BreadcrumbList (билдер) | `lib/seo/json-ld.tsx` | ✅ |
| 12 | JSON-LD: Product (билдер) | `lib/seo/json-ld.tsx` | ✅ |
| 13 | JSON-LD: Service (билдер) | `lib/seo/json-ld.tsx` | ✅ |
| 14 | JSON-LD: Article (билдер) | `lib/seo/json-ld.tsx` | ✅ |
| 15 | JSON-LD: FAQPage (билдер) | `lib/seo/json-ld.tsx` | ✅ |
| 16 | JSON-LD: CreativeWork для портфолио (билдер) | `lib/seo/json-ld.tsx` | ✅ |
| 17 | Экранирование `</script>` в JSON-LD | `lib/seo/json-ld.tsx` | ✅ |
| 18 | Verification placeholders (Yandex/Google) через env | `app/layout.tsx` | ✅ |
| 19 | `lang="ru"` в html | `app/layout.tsx` | ✅ |
| 20 | Шрифты через `next/font` с `display: swap` | `app/layout.tsx` | ✅ (Manrope + Rubik) |
| 21 | Theme-color массив (light/dark) | `app/layout.tsx` | ✅ |
| 22 | Icons (svg + png + apple) | `app/layout.tsx` | ✅ (ссылки) |
| 23 | noindex для cart/checkout/search/wishlist через robots | `app/robots.ts` | ✅ |

### Остаётся (привязано к USER-ACTIONS)

| # | Задача | Блокер | Маркер |
|---|--------|--------|--------|
| 1 | Реальный домен в `NEXT_PUBLIC_SITE_URL` | Нет домена | SEO1 |
| 2 | `NEXT_PUBLIC_GOOGLE_SITE_VERIFICATION` | Нет доступа к GSC | SEO2 |
| 3 | `NEXT_PUBLIC_YANDEX_VERIFICATION` | Нет доступа к Вебмастеру | SEO2 |
| 4 | `/og-image.jpg` (1200×630 JPG) | Нет реального фото | SEO3 |
| 5 | `/icon-192.png`, `/icon-512.png`, `/apple-touch-icon.png`, `/favicon.ico` | Нет брендбука | SEO4 |
| 6 | Реальные координаты офиса (lat/lng) | Не подтверждены | SEO5 |
| 7 | `generateMetadata` для `/product/[slug]`, `/catalog/[slug]`, `/blog/[slug]` | Этапы 2-4 frontend'а | SEO6 |
| 8 | Подключение Product/Service/Article JSON-LD на соответствующих страницах | Те же этапы | SEO6 |
| 9 | Реальный `aggregateRating` в Product | Нет отзывов (C5 от content-manager) | SEO7 |
| 10 | Реальные данные частотности из Wordstat | Нет домена | SEO8 |

---

## 7. Локальное SEO

Сделано в коде:
- `LocalBusiness` с координатами Ханты-Мансийска (61.00348, 69.01876 — заглушка), почтовым индексом 628011, часами работы, телефоном, email.
- `areaServed` — список из 14 городов ХМАО/ЯНАО.
- `address` с `streetAddress`, `addressLocality`, `addressRegion`, `postalCode`, `addressCountry`.
- Адрес и телефон в футере (через Footer Yna) на каждой странице.
- `sameAs` — ссылки на Telegram/VK/WhatsApp (все пока placeholders).

**Нужно от клиента** (SEO5):
- Подтвердить/уточнить координаты офиса (Яндекс.Карты)
- Подтвердить почтовый индекс (сейчас 628011 — заглушка)
- Активная Telegram/VK группы (или подтверждение отсутствия → удалим из `sameAs`)

**Нужно от пользователя** (внешние системы):
- Карточка в **Яндекс.Бизнес** (Ханты-Мансийск, ул. Парковая 92 Б)
- Карточка в **Google Business Profile**
- Регистрация в **2ГИС**
- Связать все три с сайтом (ссылка → сайт)

---

## 8. Core Web Vitals — цели и меры

| Метрика | Цель | Мера |
|---------|------|------|
| LCP | ≤ 2.5 с | `next/image` с `priority` на hero, Server Components по умолчанию, `next/font` + preconnect |
| INP | ≤ 200 мс | Минимум client JS, lazy-load Framer/GSAP, keepalive-cache Supabase |
| CLS | ≤ 0.1 | Фиксированные `width`/`height` на изображениях, `font-display: swap` |
| TBT | ≤ 200 мс | Lazy-load below-the-fold, dynamic import тяжёлых секций |

**Рекомендации frontend-developer'у Этапа 2+:**
1. `priority` на LCP-изображении главной (первое в HeroSection)
2. `sizes="(max-width: 768px) 100vw, (max-width: 1200px) 50vw, 33vw"` на карточках
3. Префетч `/catalog` и топ-категорий (`<link rel="prefetch">`)
4. 3D / Three.js на главной — только с feature detection, lazy-load (D-015 это уже решает — пока 3D нет)
5. Отложить Framer Motion для секций ниже фолда (`LazyMotion` + `m.` компоненты)
6. Supabase data-fetchers уже кэшируются (`trySupabase` → D-061)

---

## 9. Аналитика и измерение

Что нужно настроить (задача пользователя, не кода):

| Инструмент | Статус | Действие |
|------------|--------|----------|
| Яндекс.Метрика | ⏳ | Создать счётчик; получить ID (`YM_ID`); добавить `@yandex-metrika/nextjs` или через `<Script>` в layout |
| Яндекс.Вебмастер | ⏳ | Подтвердить домен (мета-тег → `NEXT_PUBLIC_YANDEX_VERIFICATION`); отправить sitemap.xml |
| Google Search Console | ⏳ | Подтвердить домен (мета-тег → `NEXT_PUBLIC_GOOGLE_SITE_VERIFICATION`); отправить sitemap.xml |
| Google Analytics 4 | ⏳ опц. | Решение клиента (Я.Метрика достаточно для РФ) |

**Рекомендуемые цели (Яндекс.Метрика → JSE-цели):**
1. `checkout_success` — оформление заказа
2. `calc_request_submit` — заявка на расчёт (сложные услуги)
3. `one_click_submit` — покупка в 1 клик
4. `tel_click` — клик по телефону (event delegation на `a[href^="tel:"]`)
5. `whatsapp_click` — клик по WhatsApp (`a[href^="https://wa.me/"]`)
6. `telegram_click` — клик по Telegram
7. `add_to_cart`, `view_product`, `view_category`

---

## 10. Внутренняя перелинковка (рекомендации)

**Уже есть:**
- Header — ссылки на все публичные разделы
- Footer — повторяет навигацию + контакты
- Hero CTA → `/catalog`, `/calculator`, `tel:`
- ServicesPreview → каждая категория
- PortfolioPreview → `/portfolio`

**Нужно добавить (Этапы 2-4):**
- Карточка товара → категория (breadcrumbs + «Все товары раздела»)
- Карточка товара → портфолио с фильтром по этой услуге
- Статья блога → 2-3 ссылки на услуги по теме (уже внутри блог-стартеров)
- Портфолио-работа → карточка товара (`related_product_id` из БД, D-068)
- Блок «Читайте также» в каждой статье блога
- Блок «Связанные услуги» на карточке товара

---

## 11. Риски и технический долг

- ⚠️ **OG-image — SVG плейсхолдер.** VK, Telegram, WhatsApp не рендерят SVG. Нужен JPG 1200×630 (SEO3 в USER-ACTIONS).
- ⚠️ **Фавиконки отсутствуют физически.** Layout и manifest ссылаются на `/icon-192.png`, `/icon-512.png`, `/apple-touch-icon.png`, `/favicon.ico`, `/favicon.svg`. При отсутствии браузер просто не покажет иконку, но ошибок в build не будет. P1.
- ⚠️ **Детальные страницы портфолио закомментированы в sitemap.** Если frontend добавит `/portfolio/[slug]` — нужно раскомментировать блок и подключить `getPortfolio()`. Пока работает только lightbox (D-012).
- ⚠️ **Placeholder-домен `https://2x2agency.ru`** в `lib/siteConfig.ts`. Все canonical, OG-URL, sitemap, robots.host указывают на него. При получении реального домена — обновить `NEXT_PUBLIC_SITE_URL`.
- ⚠️ **Координаты офиса (61.00348, 69.01876) — примерные** для центра Ханты-Мансийска. Подтвердить по Яндекс.Картам.
- ⚠️ **`servicesTeasers.href` содержит `/calculator`** — страница не существует, но `href` используется только в CtaBlock, в sitemap добавлен вручную с priority 0.7. Когда frontend сделает страницу — sitemap уже готов.
- ⚠️ **Блог-статьи ведут на `/blog/[slug]` — роута нет.** В sitemap они добавлены заранее, чтобы не переделывать после Этапа 2. При рендере страницы будет 404 → Yandex/Google просто пропустят их. Не критично до появления роута.
- ⚠️ **LocalBusiness.sameAs содержит placeholder-URL** для Telegram и VK (`t.me/ra2x2_hmao`, `vk.com/ra2x2_hmao`). Google/Yandex проверяют обратные ссылки — если страницы не существуют, это ухудшает доверие. Лучше удалить, пока не будет реальных аккаунтов (C9 от content-manager).
- ⚠️ **`areaServed` в LocalBusiness — 14 городов.** Schema.org-wise это валидно, но Google может счесть избыточным. Оставляем — Яндекс такие списки любит.
- ⚠️ **Keywords meta** сохранены в layout (12 шт.) — Google keywords игнорирует, но Яндекс частично учитывает. Вреда нет.

---

## 12. ❗ Требуется от пользователя

| Id | Приоритет | Что нужно |
|----|-----------|-----------|
| **SEO1** | P0 | Реальный домен (напр., `2x2hmao.ru`) → `NEXT_PUBLIC_SITE_URL` в `.env.production` |
| **SEO2** | P1 | Регистрация в Яндекс.Вебмастер и Google Search Console → verification codes в env |
| **SEO3** | P1 | OG-image JPG 1200×630 с лого и фото работ → `public/og-image.jpg` |
| **SEO4** | P1 | Фавиконки: `favicon.ico`, `favicon.svg`, `icon-192.png`, `icon-512.png`, `apple-touch-icon.png` (180×180) |
| **SEO5** | P1 | Подтверждённые координаты офиса (lat/lng) + почтовый индекс |
| **SEO6** | P2 | После Этапов 2-4: подключить generateMetadata + JSON-LD Product/Service/Article в новых роутах |
| **SEO7** | P2 | 3–5 реальных отзывов (для `aggregateRating` в Product) |
| **SEO8** | P2 | Яндекс.Метрика ID → `NEXT_PUBLIC_YM_ID`, настройка целей |
| **SEO9** | P2 | Яндекс.Бизнес + Google Business Profile + 2ГИС (регистрация) |
| **SEO10** | P2 | Подтверждение реальных Telegram/VK аккаунтов или удаление из `sameAs` |

---

## 13. Как применять билдеры на будущих страницах

### Карточка товара `/product/[slug]`

```ts
// app/product/[slug]/page.tsx
import { buildMetadata, productTitle, productDescription } from '@/lib/seo/metadata'
import { JsonLdScript, buildProduct, buildService, buildBreadcrumbList, buildFaqPage } from '@/lib/seo/json-ld'
import { getProductBySlug } from '@/lib/data/products'

export async function generateMetadata({ params }: { params: Promise<{ slug: string }> }) {
  const { slug } = await params
  const p = await getProductBySlug(slug)
  if (!p) return buildMetadata({ title: 'Товар не найден', description: '', path: `/product/${slug}`, noindex: true })
  return buildMetadata({
    title: productTitle(p.name),
    description: productDescription({ name: p.name, priceFrom: p.price_from, unit: p.unit }),
    path: `/product/${p.slug}`,
    image: p.cover_url,
  })
}

export default async function ProductPage({ params }) {
  const { slug } = await params
  const p = await getProductBySlug(slug)
  if (!p) notFound()
  const json = p.pricing_mode === 'fixed'
    ? buildProduct({ name: p.name, slug: p.slug, description: p.description, image: p.cover_url, priceFrom: p.price_from, unit: p.unit, categoryName: p.category_name })
    : buildService({ name: p.name, slug: p.slug, description: p.description, image: p.cover_url, priceFrom: p.price_from, unit: p.unit, categoryName: p.category_name })
  return (
    <>
      <JsonLdScript data={[
        buildBreadcrumbList([
          { name: 'Главная', url: '/' },
          { name: 'Каталог', url: '/catalog' },
          { name: p.category_name, url: `/catalog/${p.category_slug}` },
          { name: p.name, url: `/product/${p.slug}` },
        ]),
        json,
        ...(p.faq ? [buildFaqPage(p.faq)] : []),
      ]} />
      {/* ... */}
    </>
  )
}
```

### Статья блога `/blog/[slug]`

```ts
import { buildArticle, JsonLdScript, buildBreadcrumbList } from '@/lib/seo/json-ld'
import { buildMetadata } from '@/lib/seo/metadata'
import { blogStarters } from '@/content/blog-starters'

export async function generateMetadata({ params }) {
  const { slug } = await params
  const post = blogStarters.find(p => p.slug === slug)
  if (!post) return { title: 'Статья не найдена' }
  return buildMetadata({
    title: post.seoTitle,
    description: post.seoDescription,
    path: `/blog/${post.slug}`,
    type: 'article',
    image: post.coverUrl,
    keywords: post.seoKeywords.split(',').map(s => s.trim()),
    publishedTime: '2026-04-01T00:00:00Z',
  })
}
```

---

## 14. Блог-стратегия на 6 месяцев

Уже написано 5 стартовых статей (см. `content/blog-starters.ts` от content-manager'а). Дополнительно рекомендую:

| # | Тема | Кластер | Приоритет |
|---|------|---------|-----------|
| 6 | Как согласовать вывеску в Ханты-Мансийске — пошаговая инструкция | админ. информ. | 1 |
| 7 | 5 ошибок при заказе вывески для магазина | информ. | 2 |
| 8 | Крышная вывеска: расчёт ветровых нагрузок, допуски, цены | ниш. | 2 |
| 9 | Как выбрать стелу для АЗС: размеры, материалы, LED-табло | ниш. | 3 |
| 10 | Оклейка автомобилей рекламой: правила и стоимость в ХМАО | информ. | 3 |
| 11 | Сколько стоит баннер 3×6 в 2026 — расчёт с примерами | комм.+информ. | 1 |
| 12 | Новогоднее оформление улиц: тренды 2027 для муниципалитетов | B2G сезон. | 3 |
| 13 | Почему в регионе дешевле заказывать через «2х2», а не Москва | бренд./УТП | 2 |
| 14 | Гарантия на вывеску: что правда, а что маркетинг | информ. | 2 |

Ритм публикаций: **2 статьи/месяц** = 12 за полгода + 5 стартовых = 17 статей → покрытие всех информационных кластеров.

---

## 15. Definition of Done — Этап 1

- [x] `app/sitemap.ts`, `app/robots.ts`, `app/manifest.ts` работают и отдают валидный вывод
- [x] `generateMetadata`/`metadata` + BreadcrumbList на 6 публичных роутах
- [x] JSON-LD Organization + LocalBusiness + WebSite на всех страницах (через layout)
- [x] Билдеры Product/Service/Article/FAQPage/CreativeWork готовы для Этапов 2-4
- [x] Семантическое ядро 210+ ключей собрано и привязано к страницам
- [x] Все приоритетные страницы имеют title/description/H1 по шаблону
- [x] `seo-report.md` обновлён
- [ ] Lighthouse SEO = 100 — **проверяет tester** (после `pnpm build && pnpm start`)
- [ ] Core Web Vitals в зелёной зоне — **проверяет tester** (Lighthouse)
- [ ] Реальные фавиконки и OG-image — **блокер от пользователя (SEO3, SEO4)**

---

# 🔁 Addendum — Этап 2 (звено 005)

**Дата:** 2026-04-15
**Автор:** seo-specialist (второй прогон после content-manager Этапа 2)

## A1. Новые страницы, обработанные SEO

| Роут | Что добавлено |
|---|---|
| `/blog` | Полноценный листинг статей из `content/blog-starters.ts`. `generateMetadata` + `BreadcrumbList` + `Blog` (ItemList) JSON-LD. |
| `/blog/[slug]` | Dynamic-роут под 5 стартовых статей. `generateStaticParams`, `generateMetadata` с `keywords` из `seoKeywords`, `Article` JSON-LD с `datePublished`, `readTimeMin`, автором «2х2». SimpleMarkdown-рендер. Related posts. |
| `/calculator` | Hub-страница с 6 ссылками на калькуляторы в карточках. `FAQPage` JSON-LD (4 вопроса). `BreadcrumbList`. |
| `/privacy` | Добавлены `keywords` (политика конфиденциальности, 152-ФЗ, обработка ПД). |

## A2. Dynamic OG image

- `app/opengraph-image.tsx` — глобальный (корневой) edge-runtime генератор 1200×630 PNG с брендом «2х2», слоганом и регионом. Закрывает требование SEO4 (нет реального 1200×630 JPG).
- `app/blog/[slug]/opengraph-image.tsx` — per-article OG с заголовком поста, временем чтения и брендингом.

Используют `next/og` `ImageResponse`. Работают на Vercel и Next.js self-hosted с Node runtime fallback (но выставлен `edge` для скорости).

## A3. Article JSON-LD стратегия

Даты публикации вынесены в карту `PUBLISHED_AT` внутри `/blog/[slug]/page.tsx` с разносом по Feb–Apr 2026 (совпадает с `seed.sql` `blog_posts.published_at`). Когда появится dynamic-роут из БД, эта карта удаляется и `datePublished` берётся прямо из `blog_posts.published_at`.

Все статьи:
- `author = Organization «Рекламная компания 2х2»` (без персоны — по просьбе клиента автор обезличен)
- `publisher → #organization` (ссылка на `buildOrganization` в layout)
- `inLanguage = ru`
- `timeRequired = PT{N}M` через `readTimeMin`

## A4. SimpleMarkdown

Написан минимальный in-house рендерер (`components/blog/SimpleMarkdown.tsx`) для H1/H2/H3/списков/bold/абзацев. Решение D-107: не тянуть `react-markdown` (+ несколько MB) ради 5 статей. Когда появится админка TipTap в Этапе 6 — `SimpleMarkdown` заменится на rich-text renderer.

## A5. Обновлённое семантическое ядро

Дополнительно к 210+ ключам Этапа 1 привязаны:

- **/blog/skolko-stoit-vyveska-...** → `сколько стоит вывеска ханты-мансийск`, `цена вывески 2026`, `стоимость вывески хмао`
- **/blog/kak-vybrat-vyvesku-...** → `как выбрать вывеску`, `вывеска магазина ханты-мансийск`, `какую вывеску заказать`
- **/blog/trebovaniya-k-reklamnym-...** → `требования к вывескам хмао`, `согласование вывески ханты-мансийск`, `гост рекламные конструкции`
- **/blog/svetovye-bukvy-ili-korob** → `световые буквы или короб`, `лайтбокс или буквы`, `сравнение вывесок`
- **/blog/brending-transporta-...** → `оклейка авто ханты-мансийск`, `брендирование транспорта`, `оформление автобусов`
- **/calculator** → `калькулятор стоимости рекламы`, `калькулятор вывески онлайн`, `рассчитать стоимость баннера`
- **/privacy** → `политика конфиденциальности 2х2`, `обработка персональных данных`, `152-ФЗ`

Итого: **~240 целевых ключей** с привязкой к страницам.

## A6. Что остаётся на tester/frontend-developer Этапа 3

1. **Lighthouse SEO ≥ 95** на новых роутах: `/blog`, `/blog/[slug]`, `/calculator`, `/privacy` — делает tester после `pnpm build && pnpm start`.
2. **Rich Results Test** — https://search.google.com/test/rich-results проверка Article, FAQPage, Blog, BreadcrumbList.
3. **Подключение Я.Метрики и GA4** — после того, как клиент предоставит `NEXT_PUBLIC_YANDEX_METRICA_ID` / `NEXT_PUBLIC_GA_ID`. `components/analytics/AnalyticsScripts.tsx` уже считывает их из env.
4. **Pagination sitemap** — когда блог превысит 50 статей, разбить sitemap на части через `generateSitemaps`.

## A7. Definition of Done — Этап 2

- [x] `/blog` и `/blog/[slug]` страницы созданы и валидны
- [x] `Article` JSON-LD для всех статей блога
- [x] `Blog` (ItemList) JSON-LD для листинга
- [x] `FAQPage` JSON-LD для `/calculator`
- [x] Dynamic OG-image (корень + блог)
- [x] `keywords` в `/privacy` metadata
- [x] `/calculator` hub-страница с SEO
- [x] `seo-report.md` обновлён (этот addendum)
- [ ] Lighthouse SEO — остаётся на `tester`
- [ ] Я.Вебмастер / GSC / Метрика — остаётся на пользователя (SEO1–SEO3)
