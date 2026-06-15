# Отчёт о передаче работ

**От агента:** `database-architect`
**Кому:** `orchestrator` → далее `backend-developer` + `frontend-developer`
**Дата:** 2026-04-24
**Этап проекта:** full-CMS-migration (перевод hardcoded-контента на CMS)

---

## 1. Что сделано

1. Спроектировано и написано **5 миграций (009–013)** для перевода всего
   hardcoded-контента сайта 2х2-shop на CMS-управление.
2. Созданы **4 новые Zod-схемы** для валидации content-JSONB в server actions.
3. Расширена существующая схема `site-settings.ts` (+4 новых ключа).
4. Seed-данные для всех новых таблиц — перенесены из текущих TS-констант,
   чтобы витрина не сломалась после миграции.
5. `pnpm typecheck` проходит без ошибок.

## 2. Артефакты (созданные/изменённые файлы)

### SQL-миграции (новые)

| Файл | Что внутри |
|------|-----------|
| `db/migrations/009_page_metadata.sql` | Таблица `page_metadata` (SEO title/description/keywords/og/noindex/canonical по страницам) + триггер `updated_at` + индекс. **Seed:** 9 страниц (/, /about, /services, /portfolio, /contacts, /calculator, /faq, /blog, /privacy) с текущими значениями из `app/*/page.tsx`. |
| `db/migrations/010_page_sections.sql` | Таблица `page_sections` (универсальные блоки страниц: hero, text_block, values, cards_grid, faq, cta, contact_info, stats_grid). **Seed:** 16 секций (/about × 4, /contacts × 2, /calculator × 4, /portfolio × 1, /faq × 3, /blog × 1, /services × 1). |
| `db/migrations/011_ui_strings.sql` | Таблица `ui_strings` (key/value с namespace). **Seed:** ~100 микротекстов — навигация, cookie, empty-states, success, errors, validation, placeholders, agreements, buttons, forms, modals. |
| `db/migrations/012_site_settings_extend.sql` | 4 новых ключа в `site_settings`: `organization`, `navigation_header`, `navigation_footer`, `homepage_trust_bar`. |
| `db/migrations/013_page_content.sql` | Таблица `page_content` (markdown для /privacy, /terms, /offer) + триггер + индекс. **Seed:** полная политика /privacy (все 13 разделов). |

### Zod-схемы (новые)

| Файл | Что внутри |
|------|-----------|
| `features/admin/schemas/page-metadata.ts` | `pageMetadataSchema`, `PAGE_METADATA_ALLOWED_PATHS`, `isAllowedPageMetadataPath()`. |
| `features/admin/schemas/page-sections.ts` | 8 схем секций (`heroPageSectionSchema`, `textBlockSectionSchema`, `valuesSectionSchema`, `cardsGridSectionSchema`, `faqSectionContentSchema`, `ctaSectionContentSchema`, `contactInfoSectionSchema`, `statsGridSectionSchema`) + registry `PAGE_SECTION_SCHEMAS` + whitelist `PAGE_SECTIONS_ALLOWED`. |
| `features/admin/schemas/ui-strings.ts` | `uiStringInsertSchema`, `uiStringUpdateSchema`, `uiStringsBulkUpdateSchema`, константы `UI_STRING_NAMESPACES` и `UI_STRING_NAMESPACE_LABELS`. |
| `features/admin/schemas/page-content.ts` | `pageContentSchema`, `PAGE_CONTENT_ALLOWED_PATHS`, `PAGE_CONTENT_PLACEHOLDERS`. |

### Zod-схемы (расширенные)

| Файл | Что изменилось |
|------|-----------|
| `features/admin/schemas/site-settings.ts` | +4 схемы: `organizationSettingSchema`, `navigationHeaderSettingSchema`, `navigationFooterSettingSchema`, `homepageTrustBarSettingSchema`. `SITE_SETTING_SCHEMAS` пополнен. |

## 3. Ключевые решения

### 3.1 НЕ переименовывал `homepage_sections` в `page_sections`

**Решение:** создал новую таблицу `page_sections` с composite unique
`(page_path, section_key)` — рядом с существующей `homepage_sections`.

**Почему:**
- `homepage_sections` уже в проде (seed + боевые ридеры `getSection(key)`,
  `upsertSection(key)`, кэш-теги `cms:<key>`). Переименование = breaking
  change для 8+ компонентов и кэш-ключей.
- У `homepage_sections` PK = `key TEXT` (одноуровневый namespace), добавлять
  `page_path` без смены PK нельзя — пришлось бы менять ВСЕ server actions
  и data-layer функции. Риск регрессий на главной.
- Новая таблица чистая: composite UNIQUE, явный `display_order` для
  сортировки секций внутри страницы, `content_type` для Zod-switch.
- В будущем можно смержить две таблицы миграцией 01X — но это
  отдельная задача, не текущий этап.

### 3.2 SEO-мета вынес в НОВУЮ `page_metadata`, а не расширил `seo_meta`

**Решение:** `page_metadata` с `keywords TEXT[]` и явным `canonical`,
`noindex`.

**Почему:** существующая `seo_meta` (из 002_schema.sql) имеет поля
`keywords TEXT` (csv-строка), `og_title`, `og_description`, `schema_jsonld`
— она ориентирована на fine-tuning SEO-специалистом. Клиенту «2х2»
достаточно 5 простых полей. Новая таблица проще для UI (chip-input для
keywords), но обе могут сосуществовать: `page_metadata` — для
редактирования контент-менеджером, `seo_meta` — для точной SEO-настройки.

### 3.3 `ui_strings` — плоский key/value без i18n

**Решение:** один столбец `value TEXT`, ключ в точечной нотации
(`form.contact.name.label`), namespace как enum.

**Почему:** проект ru-only, добавлять колонку `locale` сейчас — YAGNI.
При необходимости — добавить `locale TEXT NOT NULL DEFAULT 'ru'` и
составной UNIQUE `(key, locale)`.

### 3.4 `page_content` с плейсхолдерами, а не inline-данные

**Решение:** в `content_markdown` хранятся плейсхолдеры вида
`{legal_name}`, `{inn}`, `{phone}`. Рантайм-функция
`renderPageContent(slug)` подставляет их из `site_settings.legal_entity` /
`contacts` / `pd_consent`.

**Почему:**
- Если клиент меняет ИНН в админке (`/admin/content/settings` → legal_entity),
  policy на сайте обновляется автоматически.
- Если хардкодить реквизиты в markdown — придётся при каждом обновлении
  реквизитов заходить и в политику, и в оферту, и в terms.

### 3.5 Whitelist путей/секций

В Zod-схемах добавлены `PAGE_METADATA_ALLOWED_PATHS`,
`PAGE_CONTENT_ALLOWED_PATHS`, `PAGE_SECTIONS_ALLOWED`. Это защита от
ошибок в админке: server action должен проверить, что клиент пытается
создать/редактировать только РАЗРЕШЁННУЮ страницу/секцию. Без этого
контент-менеджер может случайно создать `page_metadata` с path `/hack`
и она зависнет в БД без страницы.

### 3.6 `organization` ключ объединяет SITE + BUSINESS + часть HOURS/ADDRESS

**Решение:** из `lib/seo/site.ts` переносим `SITE.*` + `BUSINESS.*` в
один JSONB `organization`.

**Почему:** `address`/`phones`/`hours` уже в отдельных ключах
(`contacts`, `business_hours`). `area_served`, `founding_year`, `slogan`,
`description`, `theme_color` — логически к Organization. Один ключ =
одна форма в админке = не запутает клиента.

## 4. Проблемы и риски

### 4.1 Миграции НЕ применены

Миграции 009–013 только созданы в репе. На прод и на dev-БД их
накатит `devops-engineer` отдельной цепочкой. **Это сделано намеренно**
— по указанию из brief.

### 4.2 `homepage_sections.faq` vs `page_sections./faq.items`

Возникает дублирование FAQ: на главной (homepage_sections.faq, 10 вопросов)
и на /faq (page_sections./faq.items, 12 вопросов). Это соответствует
текущему коду (`lib/homeFaq.ts` vs `lib/faqPageItems.ts`), но клиенту
нужно редактировать два места. Если хочется единый источник — можно
сделать `page_sections./faq.items` с флагом `show_on_homepage`, а главная
будет брать топ-N. Это задача для будущего рефакторинга, сейчас не
блокирует.

### 4.3 Тексты AboutHero hardcoded в JSX

Сейчас в `AboutHero.tsx` badge/title/description захардкожены в JSX.
После миграции 010 их читать из `page_sections` (`/about/hero`) через
server wrapper. Это задача `backend-developer`'а (добавить чтение) +
`frontend-developer`'а (отрефакторить компонент принимать props).

### 4.4 `content_info` с `binding` требует backend-логики

В seed `/contacts/contact_info` у каждого item есть `binding` вида
`contacts.phone_primary`. Backend должен при рендере резолвить его в
значение из `site_settings` (split по `.`, lookup). Либо frontend
компонент `ContactInfo` сам читает settings. Подход утверждает
`backend-developer`; рекомендация — сделать helper в `lib/cms/` типа
`resolveContactInfoItems(items)` на сервере.

### 4.5 Old `homeFaq.ts` / `faqPageItems.ts` / `featuredPortfolioWorks.ts` пока не удалены

Они остаются как fallback на период миграции витрины на CMS-читающие
server components. Задача `frontend-developer`'а — удалить их, когда
компоненты (`FaqPreviewSection`, `PortfolioPreview`) будут полностью
переведены на CMS.

### 4.6 Миграция 013 зависит от рантайм-подстановки плейсхолдеров

`/privacy` после миграции 013 будет возвращать сырой markdown с
`{legal_name}` и т.п. До тех пор, пока `backend-developer` не напишет
`renderPageContent(slug)` — policy выглядит сломано. Поэтому:

1. Сначала применяется миграция 013.
2. Параллельно — фронт продолжает использовать старый `app/privacy/page.tsx`.
3. Когда `lib/data/page-content.ts` + `renderPageContent` готовы,
   `app/privacy/page.tsx` переводится на CMS и текущие JSX-блоки удаляются.

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

**Блокирующих вопросов нет.** Все hardcoded-тексты взяты напрямую из кода
без домыслов. Если клиент захочет поменять формулировки — будет делать
это уже в админке после подключения CMS-чтения на фронте.

Опционально (не блокирует):

- [ ] Подтвердить, что реквизиты в `site_settings.legal_entity` клиент
      заполнит через админку (не через хардкод).
- [ ] Решить, оставлять ли `seo_meta` для fine-tuning (сейчас оставил)
      или удалить в пользу `page_metadata` (тогда надо мигрировать
      возможно накопленные данные).

## 6. Задачи для следующего агента

### 6.1 Для `devops-engineer` (первый — применить миграции)

1. На dev-БД: прогнать `scripts/apply-migrations.sh` без флагов.
   Миграции 009–013 применятся автоматически (bash for-loop по `*.sql`).
2. Проверить что нет ошибок: `psql $DATABASE_URL -c "SELECT count(*) FROM page_metadata;"`
   → ожидается `9`.
3. `SELECT count(*) FROM page_sections;` → `16`.
4. `SELECT count(*) FROM ui_strings;` → около `100`.
5. `SELECT count(*) FROM page_content;` → `1`.
6. `SELECT key FROM site_settings ORDER BY key;` — должны быть новые
   ключи: `organization`, `navigation_header`, `navigation_footer`,
   `homepage_trust_bar`.
7. На прод применить **после** успешного smoke-теста на dev.
   `pg_dump --schema=public > backup-before-cms-migration.sql` обязательно.

### 6.2 Для `backend-developer`

Создать **data-layer** функции (`lib/data/*`):

1. **`lib/data/page-metadata.ts`:**
   - `getPageMetadata(path: string): Promise<PageMetadata | null>`
     — с `unstable_cache`, тег `page-meta:<path>`.
   - `upsertPageMetadata(data: PageMetadataInput, userId: string | null): Promise<PageMetadata>`
     — с валидацией через `pageMetadataSchema` и инвалидацией тега.
   - `listPageMetadata(): Promise<PageMetadata[]>` — для админки.

2. **`lib/data/page-sections.ts`:**
   - `getPageSections(page_path: string, options?: { enabledOnly?: boolean }): Promise<PageSection[]>`
     — выборка всех секций страницы, упорядоченных по `display_order`,
     тег `page-sections:<page_path>`.
   - `getPageSection(page_path, section_key): Promise<PageSection | null>`
     — одна секция, тег `page-section:<page_path>:<section_key>`.
   - `upsertPageSection(data): Promise<PageSection>` — с Zod-валидацией
     по `content_type` + whitelist `isAllowedPageSection()`.
   - `readPageSectionContent<T>(page_path, section_key, schema): Promise<T | null>`
     — безопасный ридер-вал по аналогии с `lib/cms/section-content.ts`.

3. **`lib/data/ui-strings.ts`:**
   - `getUiString(key: string, fallback?: string): Promise<string>`
     — с длинным кэшем (300с), тег `ui-strings` (глобальный).
   - `getUiStrings(keys: string[]): Promise<Record<string, string>>`
     — batch для SSR-компонентов с множеством строк.
   - `listUiStringsByNamespace(ns: UiStringNamespace): Promise<UiString[]>`
     — для админки.
   - `updateUiStringsBulk(updates: UiStringUpdateInput[], userId): Promise<void>`
     — bulk update с одним `revalidateTag('ui-strings')`.

4. **`lib/data/page-content.ts`:**
   - `getPageContent(path): Promise<PageContentRendered | null>`
     — вернуть с уже подставленными плейсхолдерами. Плейсхолдер-resolver:
     - `{legal_name}`, `{inn}`, `{ogrn}`, `{legal_address}`, `{actual_address}`
       → `site_settings.legal_entity.*`
     - `{phone}`, `{email}` → `site_settings.contacts.phone_primary`, `contacts.email`
     - `{policy_version}` → `site_settings.pd_consent.current_version`
     - `{policy_date}` → ru-форматированная дата из `policy_version`.
   - `upsertPageContent(data, userId)` — инкремент `version`.

5. **`lib/data/site-settings.ts` (расширение):**
   - Уже есть `getSetting`, `getSettingValue` — ничего не менять.
   - В `upsertSetting` использовать расширенный `SITE_SETTING_SCHEMAS`
     (уже готов).

6. **Server Actions (`features/admin/actions/*`):**
   - `features/admin/actions/page-metadata.ts` — CRUD с `requireRole(['owner','manager','content'])`.
   - `features/admin/actions/page-sections.ts` — CRUD с `requireRole(['owner','manager','content'])`.
   - `features/admin/actions/ui-strings.ts` — bulk update, `requireRole(['owner','manager','content'])`.
   - `features/admin/actions/page-content.ts` — upsert, `requireRole(['owner','manager','content'])`.
   - Для `organization` / `navigation_*` / `homepage_trust_bar` —
     использовать существующий `updateSiteSettingAction`, но добавить
     role-check: `organization` + `legal_entity` → только owner/manager,
     остальное — content тоже.

### 6.3 Для `frontend-developer`

1. **Админ-страницы (`app/admin/content/`):**
   - `/admin/content/seo` — список 9 страниц с formами per-page
     (title, description, keywords chip-input, og_image, noindex).
   - `/admin/content/sections/[page]` — редактор секций страницы
     (список секций, перетаскивание порядка, form по `content_type`).
   - `/admin/content/ui-strings` — таблица с фильтром по namespace,
     inline-редактирование value, bulk save.
   - `/admin/content/settings/organization` — форма для `organization`.
   - `/admin/content/settings/navigation` — редакторы header и footer меню.
   - `/admin/content/settings/homepage-trust-bar` — редактор
     text + список клиентов с file-uploader для logo.
   - `/admin/content/pages/[path]` — TipTap-редактор для `/privacy`,
     `/terms`, `/offer`. Показать подсказку с доступными плейсхолдерами.

2. **Подключение к витрине:**
   - `app/*/page.tsx` — заменить `export const metadata = buildMetadata({...})` на
     `export async function generateMetadata() { const meta = await getPageMetadata(...); return buildMetadata({ ...defaults, ...meta }); }`.
   - `components/sections/about/AboutHero.tsx` — принимать `data: HeroPageSection`
     в props, сервер-обёртка читает через `readPageSectionContent('/about', 'hero', heroPageSectionSchema)`.
   - `components/sections/about/AboutStory.tsx` — аналогично, type = `text_block`.
   - `components/sections/about/AboutValues.tsx` — из CMS.
   - `app/contacts/page.tsx` + `ContactInfo.tsx` — читать из
     `page_sections./contacts/contact_info` + `binding`-resolver.
   - `app/calculator/page.tsx` — CALC_LINKS и FAQ брать из CMS.
   - `app/faq/page.tsx` — `faqPageItems` заменить на CMS-чтение.
   - `app/portfolio/page.tsx` — featured работы с `portfolio_items`
     (уже в БД, плюс `is_featured` — миграции 006). TS-константа
     `featuredPortfolioWorks` используется как fallback, можно
     удалить когда фронт подключит CMS.
   - `app/privacy/page.tsx` — вместо hardcoded JSX — `getPageContent('/privacy')`
     → markdown-to-html render через TipTap или remark.
   - `CookieBanner.tsx`, `ContactForm.tsx`, `QuoteModal.tsx`, `OneClickModal.tsx`
     — тексты из `getUiStrings(['cookie.*', 'modal.quote.*', ...])`.
   - `HeaderClient.tsx` — nav items из `site_settings.navigation_header`
     (передать через props из server `Header.tsx`).
   - `Footer.tsx` — колонки из `site_settings.navigation_footer`.

## 7. Контекст для следующего агента

Что прочитать перед стартом:

- `CLAUDE.md` — общий брифинг
- `MEMORY.md` (auto-memory) — история проекта
- Этот файл (`agents/handoffs/full-cms-migration-2026-04-24-from-database-architect.md`)
- `db/README.md` — как устроены миграции и авторизация (без RLS,
  через Server Actions)
- `db/migrations/006_cms_and_security.sql` — как работает текущая CMS
  (`homepage_sections`, `site_settings`)
- `lib/cms/section-content.ts` — паттерн безопасного чтения с Zod
- `lib/data/cms.ts` + `lib/data/settings.ts` — паттерн кеширования
  (`unstable_cache` + теги)
- `features/admin/schemas/cms.ts` — как уже валидируется `homepage_sections`
- Созданные в этой цепочке схемы: `features/admin/schemas/page-metadata.ts`,
  `page-sections.ts`, `ui-strings.ts`, `page-content.ts`

## 8. Как продолжить (инструкция для пользователя)

> Вариант 1 — сразу применить миграции на dev и начать backend/frontend:
> «Прочитай `agents/handoffs/full-cms-migration-2026-04-24-from-database-architect.md`.
> Запусти `devops-engineer` — пусть применит миграции 009–013 на dev-БД.
> Затем `backend-developer` пишет data-layer и server actions, параллельно
> `frontend-developer` делает админ-страницы и подключает витрину к CMS.»
>
> Вариант 2 — сначала валидировать миграции:
> «Запусти `scripts/apply-migrations.sh` на dev-БД и покажи вывод
> `psql` по таблицам `page_metadata`, `page_sections`, `ui_strings`,
> `page_content`. Если всё ок — продолжай цепочку backend + frontend.»

---

## Приложение A — Seed-данные (кратко)

### page_metadata (9 строк)

Пути: `/`, `/about`, `/services`, `/portfolio`, `/contacts`,
`/calculator`, `/faq`, `/blog`, `/privacy`. Все title/description/keywords
взяты 1:1 из `buildMetadata()` в `app/*/page.tsx`.

### page_sections (16 строк)

| page_path | section_key | content_type | откуда |
|-----------|-------------|--------------|--------|
| /about | hero | hero | AboutHero.tsx |
| /about | story | text_block | AboutStory.tsx (3 параграфа + мissia + 3 статистики) |
| /about | values | values | AboutValues.tsx (4 карточки Star/Clock/Heart/Users) |
| /about | cta | cta | app/about/page.tsx override |
| /contacts | hero | hero | app/contacts/page.tsx:ServicesHero |
| /contacts | contact_info | contact_info | ContactInfo.tsx (6 строк с `binding` на settings) |
| /calculator | hero | hero | app/calculator/page.tsx |
| /calculator | categories | cards_grid | CALC_LINKS (6 позиций) |
| /calculator | faq | faq | app/calculator/page.tsx:FAQ (4 вопроса) |
| /calculator | cta | cta | кастомный CTA страницы |
| /portfolio | hero | hero | ServicesHero override |
| /faq | hero | hero | app/faq/page.tsx |
| /faq | items | faq | homeFaqItems (6) + faqStage91Extra (6) = 12 вопросов |
| /faq | cta | cta | override с "Остались вопросы?" |
| /blog | hero | hero | app/blog/page.tsx |
| /services | hero | hero | app/services/page.tsx |

### ui_strings (~100 строк)

Неймспейсы: navigation (10), cookie (6), empty_states (15), success (10),
errors (22), validation (6), placeholders (9), agreements (1), buttons (22),
forms (20), modals (20).

### site_settings (+4 ключа)

- `organization` — 11 полей бренда (из `lib/seo/site.ts:SITE + BUSINESS`)
- `navigation_header` — `items[]` × 6
- `navigation_footer` — `columns[]` × 2 (Навигация + Услуги)
- `homepage_trust_bar` — text + `clients[]` × 6

### page_content (1 строка)

`/privacy` — полный текст 13 разделов с плейсхолдерами {legal_name},
{inn}, {ogrn}, {legal_address}, {actual_address}, {phone}, {email},
{policy_version}, {policy_date}. Version = 1.

## Приложение B — Чек-лист DDL

| Таблица | PK | Уникальные ключи | Индексы | FK | Триггеры |
|---------|-----|------------------|---------|-----|----------|
| page_metadata | id UUID | UNIQUE(path) | idx_page_metadata_noindex (partial) | — | tr_page_metadata_updated |
| page_sections | id UUID | UNIQUE(page_path, section_key) | idx_page_sections_path_order (partial enabled), idx_page_sections_path_all | — | tr_page_sections_updated |
| ui_strings | id UUID | UNIQUE(key) | idx_ui_strings_namespace | — | tr_ui_strings_updated |
| page_content | id UUID | UNIQUE(path) | idx_page_content_published (partial) | — | tr_page_content_updated |

Все использует `gen_random_uuid()` (pgcrypto, уже в 001).
`updated_by TEXT NULL` без FK — чтобы удаление юзера не каскадилось.

## Приложение C — Запреты на будущее

- **НЕ** менять PK на `homepage_sections` (PK = `key TEXT`, уже в проде).
- **НЕ** трогать уже существующие ключи `site_settings`: `contacts`,
  `business_hours`, `socials`, `stats`, `seo_defaults`, `pd_consent`,
  `legal_entity`. Новые 4 ключа (organization + navigation_* + trust_bar)
  не конфликтуют с ними.
- **НЕ** удалять `seo_meta` без миграции данных — там могут быть
  `schema_jsonld` override'ы.
- **НЕ** удалять `pages` (старая CMS-таблица для /delivery, /warranty).
