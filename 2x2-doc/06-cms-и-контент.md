# 06. CMS и контент

Контент витрины редактируется в админке и хранится в БД, а не в коде. Три механизма: **`page_sections`** (структурные блоки страниц), **`page_content`** (markdown-страницы), **`site_settings`** (глобальные настройки). Плюс SEO-подсистема, собирающая метаданные из БД.

---

## 6.1. page_sections — блоки страниц

Каждая запись = блок страницы: `(page_path, section_key)` уникальны, `content_type` выбирает Zod-схему, `content` (JSONB) валидируется по этой схеме. Блоки сортируются `display_order ASC`, скрываются флагом `enabled`.

**Файлы:** `lib/cms/page-section-content.ts` (чтение/валидация), `features/admin/schemas/page-sections.ts` (Zod-схемы + whitelist), `lib/data/page-sections.ts` (БД).

### Типы контента (`content_type`)

| content_type | Поля `content` | Где используется |
|--------------|----------------|------------------|
| `hero` | `badge` (≤120), `title` (1–300), `description` (≤500) | hero не-главных страниц |
| `text_block` | `headline` (≤300), `paragraphs[]` (≤3000, max 15), `mission{title,text}`, `stats[]`, `image`, `image_alt` | /about → `story` |
| `values` | `headline`, `subheadline`, `items[]{icon,title,description}` (max 8) | /about → `values` |
| `cards_grid` | `headline`, `subheadline`, `items[]{icon,title,description,href,badge}` (max 24) | сетки карточек |
| `faq` | `headline`, `subheadline`, `items[]{question≤500, answer≤5000, emoji}` (max 40) | /faq → `items` |
| `cta` | `headline` (1–300), `subheadline` (≤1000), `button_text`, `button_url` (safeUrl) | /about, /faq → `cta` |
| `contact_info` | `items[]{icon,label,binding,value,link,external}` (max 20), `form_title`, `info_title`, `map_embed_url` | /contacts → `contact_info` |
| `stats_grid` | `items[]{value,label,icon}` (max 12) | статистика |

**Секции главной (`page_path='/'`)** имеют расширенные типы: `home_hero` (eyebrow, headline_line1/accent/line3, titles[] для чередования, typewriter, cta_*, cover_image), `home_about`, `home_services` (+ блок «Также мы делаем»), `home_promotions`, `home_portfolio`, `home_features`, `home_faq`, `home_cta`.

### Белый список (page_path, section_key)

В `PAGE_SECTIONS_ALLOWED` зафиксированы допустимые пары — `isAllowedPageSection()` проверяет их перед upsert:
- `/` : hero, about, services, promotions, portfolio, features, faq, cta
- `/about` : hero, story, values, cta
- `/contacts` : hero, contact_info
- `/portfolio` : hero
- `/faq` : hero, items, cta
- `/blog` : hero
- `/services` : hero

### Чтение и рендеринг

```ts
const cms = await readPageSectionContent("/about", "hero");
const data = { ...DEFAULT_HERO, ...(cms?.content ?? {}) }; // мердж с дефолтом
return <HeroSection data={data} />;
```
- `readPageSectionContent(path, key)` читает запись, валидирует `content` по схеме `PAGE_SECTION_SCHEMAS[content_type]`, возвращает `null` при отсутствии/disabled/невалидности (никогда не бросает).
- `readPageSections(path)` возвращает все `enabled`-секции в порядке `display_order`, невалидные отфильтровываются.
- Кеш: `unstable_cache` 60 сек, тег `page-sections:<path>`; инвалидация при upsert/reorder в админке.

### Редактирование в админке

`/admin/content/sections` (и `/admin/content/homepage` для главной). Server Action `upsertPageSectionAction(pagePath, sectionKey, data)` (ресурс `content.cms`, роли owner/content): проверяет whitelist → совпадение `content_type` → валидацию `content` по схеме → upsert → инвалидация кеша + аудит.

---

## 6.2. page_content — markdown-страницы

Длинные юридические/текстовые страницы (`/privacy` и т.п.). Поля: `path`, `title`, `content_markdown`, `version` (инкремент при изменении), `published` (false → 404). В markdown подставляются плейсхолдеры из `site_settings`: `{legal_name}`, `{inn}`, `{ogrn}`, `{legal_address}`, `{phone}`, `{email}`, `{policy_version}` и др.

---

## 6.3. SEO-подсистема (`lib/seo/**`, `app/sitemap.ts`, `app/robots.ts`, `app/manifest.ts`)

### Источники метаданных (приоритет)

1. **`page_metadata`** (path-specific) — title, description, keywords[], og_image, noindex, canonical.
2. **`site_settings.organization`** (глобальные) — name, slogan, description, theme_color (#FF6600), founding_year, area_served[] и т.д. (`getOrganization()`, кеш 60 сек, мердж с константами).
3. **Хардкод-константы** `lib/seo/site.ts` — `SITE`, `CONTACTS`, `ADDRESS` (геокоординаты), `HOURS`, `BUSINESS`. Юрлицо: «ИП Сивоконь А.А.».

`makeGenerateMetadata({ path, fallback })` возвращает `generateMetadata()` для экспорта из страницы; `buildMetadata(input)` собирает объект `Metadata` (title, description, canonical, hreflang ru-RU/x-default, OpenGraph 1200×630, Twitter summary_large_image, robots).

### JSON-LD (`lib/seo/json-ld.tsx` + `components/JsonLd.tsx`)

Компонент `JsonLdScript` рендерит `<script type="application/ld+json">` с экранированием `<`. Строители: `buildOrganization`, `buildLocalBusiness` (адрес, гео, часы, area_served), `buildWebSite` (+ SearchAction), `buildBreadcrumbList`, `buildService`, `buildArticle`, `buildFaqPage`, `buildPortfolioWork` (CreativeWork), а также `buildProduct` (наследие). `sameAs` собирается из `site_settings.socials` (vk/telegram/whatsapp/dzen/max), пустые и non-https отфильтровываются.

### Sitemap / robots / manifest

- **`app/sitemap.ts`** (revalidate 3600): статические страницы с приоритетами + динамика из БД (`services` enabled, `portfolio` published, `blog_posts` published; для блога fallback на `content/blog-starters`). `lastModified` из `updated_at`.
- **`app/robots.ts`:** `Allow: /`, `Disallow: /admin/`, `/studio/`, `/api/`, `/cart`, `/checkout`, `/wishlist`, `/search`, `/_next/`; отдельные правила для Yandex; полный запрет для `GPTBot` и `CCBot`; ссылка на sitemap + host.
- **`app/manifest.ts`:** PWA-манифест (name, short_name «2х2», theme_color #FF6600, background #09090B, иконки 192/512, locale ru-RU).

---

## 6.4. UI-строки (`ui_strings`)

Микротексты интерфейса (кнопки, формы, валидация, cookie-баннер, empty states) хранятся в таблице `ui_strings` с точечными ключами (`form.contact.name_label`, `cookie.title`, `validation.phone_invalid`, `button.get_quote` и т.д.) и группируются по `namespace`. Редактируются в `/admin/content/ui-strings`.
