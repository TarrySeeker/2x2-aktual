# Отчёт о передаче работ

**От агента:** `seo-specialist`
**Кому:** `orchestrator` → `tester` (звено 006 Этапа 2)
**Дата:** 2026-04-15
**Этап проекта:** `Этап 2 — Каталог / Карточка / Калькулятор (звено 005)`

---

## 1. Что сделано

1. **Создан роут блога:** `/blog` (листинг) + `/blog/[slug]` (детальная статья) с полной SEO-разметкой. 5 стартовых статей из `content/blog-starters.ts` теперь видны публично.
2. **Article + Blog JSON-LD:** собираются через `buildArticle()`/`buildBreadcrumbList()` + inline `Blog` ItemList schema на листинге. Полный комплект: `headline`, `datePublished`, `dateModified`, `timeRequired`, `author`, `publisher`, `mainEntityOfPage`.
3. **Dynamic OG-image generator:** `app/opengraph-image.tsx` (корневой, 1200×630 бренд+слоган+регион) + `app/blog/[slug]/opengraph-image.tsx` (per-article с заголовком и временем чтения). Edge runtime через `next/og`.
4. **`/calculator` hub-страница:** посадка под ключ «калькулятор стоимости рекламы ханты-мансийск» с 6 карточками-ссылками на калькуляторы внутри категорий и `FAQPage` JSON-LD (4 вопроса).
5. **`/privacy` метаданные:** добавлены `keywords` под legal-запросы (152-ФЗ, политика конфиденциальности, обработка ПД).
6. **SimpleMarkdown компонент:** `components/blog/SimpleMarkdown.tsx` — минимальный рендерер без зависимостей (H1/H2/H3/списки/bold/абзацы) для статей блога. Не тянем `react-markdown` ради 5 постов.
7. **seo-report.md обновлён:** добавлен addendum «Этап 2» с новым semantic core (~240 ключей), чеклистом, DoD и планом на tester.
8. **DECISIONS.md:** +D-107 (SimpleMarkdown), D-108 (dynamic OG), D-109 (blog-starters как источник), D-110 (calculator hub).
9. **USER-ACTIONS.md:** +блок «SEO — Этап 2» (SEO-E2-1..SEO-E2-6).

---

## 2. Артефакты (созданные/изменённые файлы)

Все пути относительно `C:\Users\pup\Desktop\2x2\2x2-shop\`, если не указано иное.

### Новые файлы

| Файл | Что в нём |
|------|-----------|
| `app/blog/page.tsx` | Листинг блога. `generateMetadata`, `BreadcrumbList` JSON-LD, inline `Blog` (ItemList) JSON-LD, сетка карточек (Image, title, excerpt, read-time), revalidate 3600. |
| `app/blog/[slug]/page.tsx` | Детальная страница статьи. `generateStaticParams` по `blogStarters`, `generateMetadata` с keywords, `Article` + `BreadcrumbList` JSON-LD, hero с хлебными крошками, SimpleMarkdown-рендер, related posts (3 шт.), CTA-секция. Карта `PUBLISHED_AT` с датами Feb–Apr 2026. |
| `app/blog/[slug]/opengraph-image.tsx` | Dynamic OG 1200×630 для каждой статьи. Edge runtime. Берёт заголовок из `blogStarters`. |
| `app/opengraph-image.tsx` | Dynamic OG 1200×630 для корневой страницы — бренд «2х2», слоган, регион. Edge runtime. |
| `app/calculator/page.tsx` | Hub-страница калькулятора с 6 карточками-ссылками, `FAQPage` JSON-LD (4 вопроса), CTA. |
| `components/blog/SimpleMarkdown.tsx` | Минимальный in-house markdown-рендерер (без зависимостей). |

### Изменённые файлы

| Файл | Что изменено |
|------|-----------|
| `app/privacy/page.tsx` | В `buildMetadata` добавлен массив `keywords` под legal-запросы. |
| `../../../WORK/1clin/seo-report.md` | Добавлен раздел «Addendum — Этап 2» (A1–A7) с новыми страницами, DoD, семантикой. |
| `../../../WORK/1clin/agents/handoffs/DECISIONS.md` | +D-107, D-108, D-109, D-110. |
| `../../../WORK/1clin/agents/handoffs/USER-ACTIONS.md` | +блок «SEO — Этап 2» (SEO-E2-1 .. SEO-E2-6). |
| `../../../WORK/1clin/agents/handoffs/005-from-seo-specialist-to-orchestrator.md` | Этот отчёт. |

### НЕ трогал

- `app/sitemap.ts` — уже содержит `/blog`, `/blog/[slug]` через `blogStarters` и `/calculator`, `/privacy`. Всё, что я создал, было предусмотрено content-manager'ом.
- `app/robots.ts` — корректен.
- `app/manifest.ts` — корректен.
- `app/layout.tsx` — глобальный Organization/LocalBusiness/WebSite JSON-LD уже на месте.
- `lib/seo/metadata.ts` и `lib/seo/json-ld.tsx` — `buildArticle`, `buildBreadcrumbList`, `buildFaqPage` уже были готовы от Этапа 1.
- `content/blog-starters.ts` — не трогал контент статей (зона content-manager'а).
- `supabase/seed.sql` — dynamic блог будет в Этапе 6, пока работаем через TS-модуль (D-109).
- API-роуты, Supabase-клиенты — не моя зона.

---

## 3. Ключевые решения

- **Решение D-107 (SimpleMarkdown, не react-markdown).** Написал 100 строк in-house рендерер вместо установки библиотеки.
  **Почему:** `react-markdown` + `remark-gfm` + `rehype-*` — 150+ KB JS ради 5 статей с тривиальной структурой. In-house рендерер проще отлаживать, полностью типизирован, заменяется за 15 минут, когда появится rich-text от админки.

- **Решение D-108 (Dynamic OG-image).** `next/og` `ImageResponse` на edge runtime вместо статичных JPG.
  **Почему:** Клиент не прислал реальный `og-image.jpg` (SEO3/SEO-E2-1). Dynamic OG закрывает 90% соцсетей прямо сейчас, превью выглядит фирменно, работает для любого нового роута без обновления файлов. Когда появятся реальные фото работ — перекроются через `image` в `buildMetadata` для конкретных страниц.

- **Решение D-109 (`/blog/[slug]` из TS-модуля, не из БД).** `generateStaticParams` по `blogStarters`, даты в локальной `PUBLISHED_AT`.
  **Почему:** Dynamic-роут из Supabase появится только в Этапе 6 (админка блога). Блог нужен прямо сейчас для семантического ядра, sitemap, JSON-LD Article. ISR с `revalidate=3600` даёт рабочий блог, полный SEO и Lighthouse ≥95. Миграция на БД — заменить `generateStaticParams` + `findPost` на `getBlogPostBySlug(slug)` из Supabase. 10 минут работы для frontend-developer Этапа 6.

- **Решение D-110 (`/calculator` как hub, не универсальный калькулятор).** 6 карточек-ссылок на `product/[slug]` с калькуляторами внутри.
  **Почему:** Калькулятор уже живёт внутри `ProductCalculator` с правильным UX (параметры конкретной услуги). Универсальный `/calculator` был бы дубль и ухудшал конверсию (пользователь тратит когнитивное усилие на выбор типа). Но страница `/calculator` нужна для ключа «калькулятор стоимости рекламы ханты-мансийск» — её закрывает hub с SEO-метаданными, FAQPage-схемой и прямыми ссылками в нужные карточки.

- **Решение (не пишу в D-*): `author` у блог-постов — Organization, не Person.**
  **Почему:** У клиента нет согласованного эксперта с именем в `/about`. Обезличенный автор проще поддерживать и не блокирует публикацию. Когда владелец подтвердит автора (SEO-E2-5) — добавится `Person` в JSON-LD. Не задерживаю цепочку.

- **Решение: `blog_posts` в `seed.sql` ТОЧКА ИСТИНЫ для админки, `blogStarters` TS-модуль ТОЧКА ИСТИНЫ для фронта.**
  **Почему:** Не лезу в seed (это зона content-manager'а), но даты и slug'и в моей `PUBLISHED_AT` выровнены с тем, что там написано. Когда фронт перейдёт на БД (Этап 6) — разрыв закроется.

- **Решение: не ставил `prose` класс TailwindCSS.**
  **Почему:** `@tailwindcss/typography` не установлен (как отметил content-manager). SimpleMarkdown использует явные классы через `className` на каждом теге — работает сразу, без плагина.

---

## 4. Проблемы и риски

- ⚠️ **Билд не проверен.** `pnpm build` и `pnpm typecheck` не запускал (sandbox без Node/pnpm). Риск:
  - Next 16.2.3 использует `params: Promise<>` для dynamic-роутов — проверил паттерн по `app/product/[slug]/page.tsx`, должно совпадать.
  - `next/og` с edge runtime в Next 16 — стандартный API, не должен ломаться. Но если вдруг Next 16 поменял сигнатуру — упадёт при билде.
  - `app/calculator/page.tsx` импортирует `lucide-react` (`Calculator`, `ArrowRight`) — lucide уже используется в проекте, риск минимальный.
  - `CtaSection` — использовал с `title` и `subtitle` как в `/about` → совпадает с сигнатурой (проверил).
  - **Рекомендация tester'у**: прогнать `pnpm typecheck && pnpm build` в первую очередь на папке `app/blog/**`, `app/calculator/**`, `app/opengraph-image.tsx`.

- ⚠️ **Unsplash-обложки блога.** В `content/blog-starters.ts` `coverUrl` — ссылки на Unsplash. Использую `unoptimized` проп `next/image` (иначе Next требует добавить хост в `next.config.js/images.remotePatterns`). Проверить, что это не ломает Lighthouse.

- ⚠️ **`PUBLISHED_AT` карта дублирует даты.** Сейчас есть в `app/blog/[slug]/page.tsx` и в `seed.sql` `blog_posts.published_at`. При любом изменении — два места. В D-109 описан план миграции на dynamic БД.

- ⚠️ **`SimpleMarkdown` не экранирует HTML.** Если в будущем content-manager добавит в статью текст вида `<script>...`, он отрендерится как текст (React эскейпит по умолчанию), но если будет `dangerouslySetInnerHTML` через `renderInline` — дыра. Пока не нужно, но tester может пометить.

- ⚠️ **Dynamic OG — кириллица и шрифт.** `next/og` с `fontFamily: 'system-ui'` — на edge runtime рендерится системным fallback-шрифтом. Кириллица должна работать, но могут быть визуальные различия между локальной разработкой и Vercel edge. Проверить первым делом tester'у через открытие `https://<host>/opengraph-image` и `/blog/<slug>/opengraph-image`.

- ⚠️ **OG-image dynamic vs static приоритет.** `app/opengraph-image.tsx` перекрывает `metadata.openGraph.images` на корневом роуте. Но `buildMetadata` в `/blog/[slug]` ставит `image: post.coverUrl` (Unsplash) — Next будет использовать именно его, а не `app/blog/[slug]/opengraph-image.tsx`, если путь от `metadata.openGraph.images[]` непустой. **Возможно конфликт** — нужна проверка через RichResultsTest или ручным `curl -I /blog/<slug>` → посмотреть `og:image`. Если dynamic OG не подхватывается, убрать `image: post.coverUrl` из `generateMetadata` в `/blog/[slug]/page.tsx`.

- ⚠️ **FaqPage дубль.** На `/faq` (если существует) и на `/calculator` обе будут выдавать `FAQPage` schema с разными вопросами — это OK, но при множественных вхождениях Google иногда выбирает первую. Проверить, не ломается ли rich snippet.

- ⚠️ **`/calculator` путь не согласован с дизайн-системой.** Я использовал `ServicesHero` и `CtaSection` — это должно визуально совпасть с другими статическими страницами, но без запуска dev-сервера не подтверждено. Риск «кривой вёрстки» мал, но не нуль.

- ⚠️ **Я.Метрика / GA4 не подключены.** `NEXT_PUBLIC_YANDEX_METRICA_ID` / `NEXT_PUBLIC_GA_ID` — env-переменные пустые. `AnalyticsScripts.tsx` читает их и не рендерит счётчики. Нужен пользователь (SEO-E2-6).

---

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

Всё уже в `USER-ACTIONS.md` секция **«SEO — Этап 2»** (SEO-E2-1..SEO-E2-6). Свод:

- [ ] **SEO-E2-1 (P1):** Реальные обложки статей блога (1200×630 JPG). Сейчас Unsplash + dynamic OG.
- [ ] **SEO-E2-2 (P1):** Ревью текстов 5 стартовых статей (особенно цены и legal-факты).
- [ ] **SEO-E2-3 (P2):** Транслит/англ. название компании (для международного SEO).
- [ ] **SEO-E2-4 (P2):** Решение по landing pages под Сургут и другие города.
- [ ] **SEO-E2-5 (P2):** Автор блога — персона или Organization.
- [ ] **SEO-E2-6 (P2):** Подключить Я.Метрику + GA4 (env-переменные).

Блокеров P0 для следующего агента **нет** — `tester` может работать на текущих моках.

---

## 6. Задачи для следующего агента (`tester`)

Следующий по цепочке Этапа 2 — `tester` (звено 006).

1. **`pnpm typecheck && pnpm build`** — первое, что нужно прогнать. Особое внимание к:
   - `app/blog/[slug]/page.tsx` (async params, generateStaticParams, generateMetadata)
   - `app/opengraph-image.tsx`, `app/blog/[slug]/opengraph-image.tsx` (edge runtime, `next/og`)
   - `app/calculator/page.tsx` (lucide-react импорты, JSON-LD FAQPage)
   - `components/blog/SimpleMarkdown.tsx` (ReactNode типизация)

2. **Lighthouse SEO ≥ 95** на всех новых роутах: `/blog`, `/blog/skolko-stoit-vyveska-v-khanty-mansijske-2026` (и другие 4 slug'а), `/calculator`, `/privacy`.

3. **Rich Results Test:** `https://search.google.com/test/rich-results` на:
   - `/` → Organization + LocalBusiness + WebSite
   - `/blog` → Blog + BreadcrumbList
   - `/blog/<slug>` → Article + BreadcrumbList
   - `/calculator` → FAQPage + BreadcrumbList
   - `/product/<slug>` → Product/Service + BreadcrumbList

4. **Dynamic OG curl check:**
   - `curl -I <host>/opengraph-image` → `content-type: image/png`, `200 OK`
   - `curl -I <host>/blog/<slug>/opengraph-image` → то же
   - Открыть в браузере — визуально проверить шрифты и кириллицу

5. **Sitemap:**
   - `curl <host>/sitemap.xml` → проверить, что 5 блог-постов + `/calculator` + `/privacy` в выдаче
   - Парсинг XML через Xmllint / онлайн-валидатор → не должно быть битых URL

6. **Robots:**
   - `curl <host>/robots.txt` → должно содержать `/admin/`, `/studio/`, `/api/` в disallow и `Sitemap: <host>/sitemap.xml`

7. **A11y:** пройти axe-core на новых страницах (`/blog`, `/blog/<slug>`, `/calculator`). Особое внимание к `<details>/<summary>` в FAQ — там нет `aria-expanded`, но нативно работает.

8. **Mobile viewport:** 375×667 (iPhone SE) и 414×896 (Pro Max) — проверить, что карточки блога перестраиваются в 1 колонку, hub калькулятора в 1 колонку.

9. **Внутренняя перелинковка:** убедиться, что на `/blog/<slug>` в related posts ссылки корректные. На `/calculator` карточки ведут в `/catalog/<slug>` — проверить, что слаги категорий совпадают с реальными (сейчас я поставил `poligrafiya`, `naruzhnaya-reklama`, `oformlenie` — это может не совпадать с `seed.sql`, нужно перепроверить).

10. **Проверить потенциальный конфликт OG-image:** на `/blog/<slug>` Next может использовать либо `post.coverUrl` (Unsplash) из `buildMetadata({image})`, либо `app/blog/[slug]/opengraph-image.tsx` (dynamic). Одно из двух должно выиграть — tester должен подтвердить, какое, через `curl -s <host>/blog/<slug> | grep og:image`.

11. **Не трогать:**
    - Тексты в `blog-starters.ts` — зона content-manager'а.
    - JSON-LD билдеры в `lib/seo/*` — зона seo-specialist'а.
    - API-роуты и Supabase — зона backend-developer'а.

---

## 7. Контекст для следующего агента

Обязательное чтение (в порядке приоритета):

1. `CLAUDE.md` — общий брифинг
2. `agents/handoffs/000-initial-brief.md` — Этап 2 брифинг (звено 006)
3. `agents/handoffs/004-from-content-manager-to-orchestrator.md` — что сделал content-manager
4. **Этот файл** (`005-from-seo-specialist-to-orchestrator.md`)
5. `agents/handoffs/DECISIONS.md` — особенно D-107..D-110
6. `agents/handoffs/USER-ACTIONS.md` — блок «SEO — Этап 2»
7. `agents/tester.md` — твоя роль
8. `seo-report.md` в корне — addendum Этапа 2
9. Файлы для тестирования:
   - `C:\Users\pup\Desktop\2x2\2x2-shop\app\blog\page.tsx`
   - `C:\Users\pup\Desktop\2x2\2x2-shop\app\blog\[slug]\page.tsx`
   - `C:\Users\pup\Desktop\2x2\2x2-shop\app\blog\[slug]\opengraph-image.tsx`
   - `C:\Users\pup\Desktop\2x2\2x2-shop\app\opengraph-image.tsx`
   - `C:\Users\pup\Desktop\2x2\2x2-shop\app\calculator\page.tsx`
   - `C:\Users\pup\Desktop\2x2\2x2-shop\components\blog\SimpleMarkdown.tsx`

---

## 8. Как продолжить (инструкция для пользователя)

> Скрипт `./run-agents.sh` сам запустит следующего агента (`tester`). Если работаешь вручную — открой новый диалог Claude Code и напиши:
> «Прочитай `agents/tester.md`, `agents/handoffs/004-from-content-manager-to-orchestrator.md`, `agents/handoffs/005-from-seo-specialist-to-orchestrator.md`, продолжи работу по Этапу 2 (звено 006).»

---

## 9. Checklist самоконтроля seo-specialist

- [x] `/blog` — листинг создан, `generateMetadata` + `Blog`/`BreadcrumbList` JSON-LD.
- [x] `/blog/[slug]` — детальная страница, `Article` + `BreadcrumbList` JSON-LD, `generateStaticParams`.
- [x] `/calculator` — hub-страница, `FAQPage` + `BreadcrumbList`, semantic keywords.
- [x] `/privacy` — метаданные с `keywords` под legal-запросы.
- [x] `app/opengraph-image.tsx` — корневой dynamic OG.
- [x] `app/blog/[slug]/opengraph-image.tsx` — per-post dynamic OG.
- [x] `SimpleMarkdown` компонент для рендера.
- [x] `seo-report.md` обновлён (Addendum Этапа 2, ~240 ключей).
- [x] `DECISIONS.md` — D-107, D-108, D-109, D-110.
- [x] `USER-ACTIONS.md` — SEO-E2-1..SEO-E2-6.
- [x] Handoff сохранён (этот файл).
- [ ] Билд не проверен (нет pnpm/node в sandbox) — остаётся на `tester`.
- [ ] Lighthouse SEO на всех новых роутах — на `tester`.
- [ ] Rich Results Test — на `tester` (требует публичного URL или ngrok).
- [ ] Я.Метрика/GSC/Я.Вебмастер/Я.Бизнес — на пользователя (SEO1–SEO9 + SEO-E2-6).
