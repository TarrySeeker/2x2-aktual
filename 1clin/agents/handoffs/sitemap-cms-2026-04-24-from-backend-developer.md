# Handoff: sitemap.xml — переезд на CMS

**От:** backend-developer  
**Кому:** orchestrator  
**Дата:** 2026-04-24  
**Коммит:** `7537cf8` — `feat(seo): sitemap from CMS`

## Что сделано

Переписан `app/sitemap.ts` — теперь читает динамические разделы из БД,
а не из захардкоженных TS-модулей.

### Изменённые / новые файлы
- `c:\Users\pup\Desktop\2x2\2x2-shop\app\sitemap.ts` — переписан
- `c:\Users\pup\Desktop\2x2\2x2-shop\lib\data\blog.ts` — **новый** публичный
  data-loader для блога (`getPublishedBlogPostsForSitemap`,
  `getPublishedBlogPosts`).

### Что взято из БД
| Раздел | Источник | Поле даты |
|---|---|---|
| Категории каталога `/catalog/<slug>` | `categories` (через `getCategories()`, фильтр `is_active=true`) | `categories.updated_at` |
| Карточки товаров `/product/<slug>` | `products` (через `getProducts({per_page:500})`, `status='active'`) | `products.updated_at` |
| Статьи блога `/blog/<slug>` | `blog_posts` (новый `getPublishedBlogPostsForSitemap()` — `status='published' AND (published_at IS NULL OR published_at <= NOW())`) | `COALESCE(updated_at, published_at)` |

### Что осталось hardcoded и почему
- **Список статических роутов** (`STATIC_PAGES`): `/`, `/about`, `/catalog`,
  `/services`, `/portfolio`, `/blog`, `/contacts`, `/faq`, `/calculator`,
  `/privacy`. Это файлы в `app/*` — единственный источник истины. Когда
  появится новый роут (например `/delivery`) — добавляется одной строкой.
- **`servicesTeasers` из `content/home.ts`** — больше **не используется**
  в sitemap. Раньше он добавлял URL'ы `/catalog/<slug>` как fallback
  для случая, когда `categories` пуст. После CMS-миграции категории
  гарантированно лежат в БД, а seed их заполняет; на dev без БД sitemap
  просто потеряет эти ссылки (но `/catalog` сам по себе останется).
  Решение: не дублировать. Если когда-то БД на проде окажется пустой,
  это будет видно и нужно чинить данные, а не sitemap.
- **`blogStarters`** оставлен как **fallback** для блога — см. ниже.

### Удалённые URL'ы
Из старого списка убраны несуществующие роуты — этих файлов нет в `app/*`,
а Google наказывает за 404 в sitemap:
- `/delivery`
- `/oferta`
- `/consent`

Поиск ссылок (`href="/oferta"` и т.п.) подтвердил — никто на сайте на эти
страницы не ссылается. Когда появятся — добавим в `STATIC_PAGES`.

### Поведение при пустой БД (fallback)
Каждый dynamic-блок обёрнут в `try/catch`, который логирует только в dev:

| Раздел | Поведение при ошибке/пустой выборке |
|---|---|
| Категории | Пропуск (`/catalog/<slug>` URL'ы не появятся, но `/catalog` остаётся в STATIC_PAGES) |
| Товары | Пропуск (`/product/<slug>` URL'ы не появятся) |
| Блог | **Авто-fallback на `blogStarters`** из `content/blog-starters.ts` (флаг `blogAdded`). Это даёт стартовые 5+ статей даже при недоступной БД и совместимо с текущим `app/blog/[slug]/page.tsx`, который тоже работает на `blogStarters` |
| Портфолио | На текущем этапе не добавляется — `/portfolio/[slug]` роута нет (D-012, lightbox). Импорт `getPortfolio` сохранён + блок закомментирован, чтобы не забыть включить, когда роут появится |

Sitemap **не падает** ни при каких условиях — даже если все БД-выборки
бросят, вернётся минимум `STATIC_PAGES + blogStarters`.

### Доп. правки
- `siteUrl` — берётся из `lib/siteConfig.ts` (`NEXT_PUBLIC_SITE_URL`,
  на проде = `https://2x2agency.ru` или `https://erfgv.website` —
  настраивается env'ом).
- `revalidate = 3600` (час) — оставлен как был.
- Хелпер `toDate()` — нормализует значения из postgres-js, который
  может вернуть `Date` или `string` в зависимости от настроек.

## Проверки

| Команда | Результат |
|---|---|
| `pnpm lint app/sitemap.ts lib/data/blog.ts` | OK (0 ошибок) |
| `pnpm typecheck` | По делу — 0 новых ошибок. Остаются 2 **пре-существующие** в `tests/unit/trust-bar.test.ts` (не моя зона; см. отдельный handoff designer/frontend) |
| `pnpm test` | **456/456 passed** (33 файла) |
| `pnpm build` | OK. Sitemap сгенерирован, все 16 ожидаемых URL'ов на месте |

Сгенерированный (на dev-build, без БД, с fallback) sitemap содержит:
- 10 статических страниц
- 6 статей блога (через `blogStarters` fallback)
- 0 категорий и продуктов (т.к. при `next build` БД не была подключена)

На проде с живой БД ожидаются дополнительно: ~6 категорий + до 500
продуктов + статьи из `blog_posts` (вытесняют fallback `blogStarters`).

## Команда для тестирования

После деплоя:
```bash
curl https://erfgv.website/sitemap.xml
```

Что проверить:
1. HTTP 200, content-type `application/xml`.
2. Минимум 10 статических `<url>`-блоков (главная + 9 страниц).
3. `<url>` на категории каталога (`/catalog/polygrafiya`,
   `/catalog/naruzhnaya-reklama`, ...).
4. `<url>` на статьи блога — слаги совпадают с реально существующими
   страницами в `app/blog/[slug]`.
5. Нет 404: пройти по 5–10 случайным URL из sitemap, все должны отвечать 200.
6. `<lastmod>` для блога/продуктов/категорий не совпадает с моментом сборки
   (= берётся из БД, а не `now`).

Локально можно проверить:
```bash
pnpm dev
curl http://localhost:3000/sitemap.xml | head -100
```

## Что замокано / отложено

- **Портфолио `/portfolio/[slug]`** — детальные страницы пока отсутствуют
  (`/portfolio` использует Lightbox-галерею). Когда фронт добавит роут,
  раскомментировать блок в `app/sitemap.ts` (≈10 строк, помечены TODO).

## Ограничения соблюдены

- `app/robots.ts` не тронут.
- Миграции на прод не применялись.
- Деплой не выполнялся.

## Рекомендация о следующем агенте

`tester` — проверить sitemap.xml после деплоя на стейдже/проде по чек-листу
выше (curl + ручной обход). Альтернативно `code-reviewer` если хотите
ревью изменений до деплоя.

## От пользователя ничего не требуется

Изменения чисто кодовые. Env (`NEXT_PUBLIC_SITE_URL=https://erfgv.website`
или `https://2x2agency.ru`) — уже задан в проде.
