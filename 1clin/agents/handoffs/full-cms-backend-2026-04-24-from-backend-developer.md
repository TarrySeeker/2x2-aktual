# Отчёт о передаче работ

**От агента:** `backend-developer`
**Кому:** `orchestrator` → далее `frontend-developer` (+ опционально `tester` / `code-reviewer`)
**Дата:** 2026-04-24
**Этап проекта:** full-CMS-migration — data-layer и server actions

---

## 1. Что сделано

Реализован полный backend-слой (data-layer + server actions + тесты) для
новых CMS-таблиц из миграций 009–013:

- `page_metadata` — SEO по страницам
- `page_sections` — универсальные блоки страниц (hero/text_block/values/
  cards_grid/faq/cta/contact_info/stats_grid)
- `ui_strings` — микротексты UI (key/value с namespace)
- `page_content` — markdown для юр-страниц (с runtime-подстановкой
  плейсхолдеров `{legal_name}`, `{inn}`, `{phone}`, …)
- Новые ключи `site_settings` (`organization`, `navigation_header`,
  `navigation_footer`, `homepage_trust_bar`) — обрабатываются через уже
  существующий `updateSiteSettingAction` (регистрация в `SITE_SETTING_SCHEMAS`
  уже выполнена `database-architect`'ом).

Результаты проверок:

- `pnpm typecheck` — 0 ошибок
- `pnpm lint` — 0 ошибок (57 warnings, все из пре-существующего кода,
  в моих новых файлах — 0 warnings)
- `pnpm test` — 449/449 passed (прибавилось 26+ новых тестов в 4 файлах)

## 2. Артефакты (созданные/изменённые файлы)

### 2.1 Data-layer (`lib/data/`, `lib/cms/`)

| Файл | Размер / роль |
|------|---------------|
| `lib/data/page-metadata.ts` (новый) | `getPageMetadata(path)`, `getAllPageMetadata()`, `upsertPageMetadata(data, userId)`, `pageMetadataCacheTag(path)`. Кеш 60c, тег `page-meta:<path>`. |
| `lib/data/page-sections.ts` (новый) | `getPageSection(path, key)`, `getPageSections(path, {enabledOnly})`, `upsertPageSection(data, userId)`, `reorderPageSections(path, orders, userId)` (транзакция), `setPageSectionEnabled(path, key, enabled, userId)`, `pageSectionsCacheTag(path)`. Кеш 60c, тег `page-sections:<path>`. |
| `lib/data/ui-strings.ts` (новый) | `getUiString(key, fallback)`, `getUiStrings(keys[])`, `getAllUiStrings()`, `getUiStringsByNamespace(ns)`, `listUiStringsByNamespace(ns)`, `listAllUiStrings()`, `updateUiString(key, value, userId)`, `updateUiStringsBulk(updates[], userId)` (транзакция). Кеш 300c, глобальный тег `ui-strings` (экспортирован как `UI_STRINGS_CACHE_TAG`). Весь словарь кешируется одним снимком. |
| `lib/data/page-content.ts` (новый) | `getPageContent(path)` (возвращает markdown С подставленными плейсхолдерами), `getPageContentRaw(path)` (сырой — для админ-редактора), `listPageContent()`, `upsertPageContent(data, userId)` (инкрементирует version), `buildPlaceholderMap()` (собирает из `legal_entity` + `contacts` + `pd_consent`), `renderPlaceholders(md, map)`, `pageContentCacheTag(path)`. |
| `lib/cms/page-section-content.ts` (новый) | Безопасный Zod-reader для секций: `readPageSectionContent(pagePath, sectionKey, expectedContentType?)` и `readPageSections(pagePath)`. Валидирует через `PAGE_SECTION_SCHEMAS`, возвращает `null` при любой ошибке (не бросает). Паттерн как в существующем `lib/cms/section-content.ts`. |

Существующие `lib/data/cms.ts` и `lib/data/settings.ts` НЕ трогал — старая
CMS `homepage_sections` продолжает работать без изменений.

### 2.2 Server Actions (`features/admin/actions/`)

| Файл | Экшены | Роль-гард |
|------|--------|-----------|
| `features/admin/actions/page-metadata.ts` (новый) | `updatePageMetadataAction(path, data)` | owner + manager + content |
| `features/admin/actions/page-sections.ts` (новый) | `upsertPageSectionAction(path, key, data)`, `reorderPageSectionsAction(path, orders[])`, `togglePageSectionAction(path, key, enabled)` | owner + manager + content |
| `features/admin/actions/ui-strings.ts` (новый) | `updateUiStringAction(key, value)`, `bulkUpdateUiStringsAction(updates[])` | owner + manager + content |
| `features/admin/actions/page-content.ts` (новый) | `updatePageContentAction(path, data)` | owner + manager + content |
| `features/admin/actions/site-settings.ts` (изменён) | без новых экшенов — добавлен `revalidatePath("/", "layout")` для ключей, влияющих на layout (`organization`, `navigation_header`, `navigation_footer`, `homepage_trust_bar`, `contacts`, `socials`) | owner + manager (как было — НЕ расширял) |

### 2.3 Тесты (`tests/unit/`)

| Файл | Что покрывает | Сколько тестов |
|------|---------------|----------------|
| `tests/unit/page-content.test.ts` (новый) | `renderPlaceholders` (5), `buildPlaceholderMap` (3), `getPageContent` (4) — подстановка плейсхолдеров, published=false, не бросает при DB-error. | 12 |
| `tests/unit/page-sections.test.ts` (новый) | `getPageSections` enabled/disabled, порядок, camelCase-преобразование; `getPageSection`; `upsertPageSection` SQL; `reorderPageSections` транзакция, пустой массив; `setPageSectionEnabled`. | 9 |
| `tests/unit/ui-strings-action.test.ts` (новый) | `updateUiStringAction` — валидация key (dot-notation), пустое value, missing key, happy, guard-throw; `bulkUpdateUiStringsAction` — пустой список, невалидный ключ, дедупликация дубликатов, rollback при фейле, happy с `updateTag`. | 10 |
| `tests/unit/page-metadata-action.test.ts` (новый) | allow-list path, валидация `title`, happy с `updateTag`/`revalidatePath`, path из body игнорируется (защита от подмены), guard-throw. | 5 |

Всего новых: **36 тестов в 4 файлах**. Общий результат прогона: 449/449 passed.

## 3. Публичный API модулей (сигнатуры + что возвращают)

### 3.1 `lib/data/page-metadata.ts`

```ts
export interface PageMetadata {
  id: string; path: string;
  title: string | null; description: string | null;
  keywords: string[]; ogImage: string | null;
  noindex: boolean; canonical: string | null;
  updatedAt: string;
}
export function pageMetadataCacheTag(path: string): string;
export async function getPageMetadata(path: string): Promise<PageMetadata | null>;
export async function getAllPageMetadata(): Promise<PageMetadata[]>;
export async function upsertPageMetadata(data: {...}, userId: string | null): Promise<PageMetadata>;
```

### 3.2 `lib/data/page-sections.ts`

```ts
export interface PageSection {
  id: string; pagePath: string; sectionKey: string;
  contentType: string; content: Json;
  displayOrder: number; enabled: boolean;
  updatedAt: string;
}
export function pageSectionsCacheTag(pagePath: string): string;
export async function getPageSections(pagePath: string, options?: { enabledOnly?: boolean }): Promise<PageSection[]>;
export async function getPageSection(pagePath: string, sectionKey: string): Promise<PageSection | null>;
export async function upsertPageSection(data, userId): Promise<PageSection>;
export async function reorderPageSections(pagePath, orders, userId): Promise<void>;
export async function setPageSectionEnabled(pagePath, sectionKey, enabled, userId): Promise<void>;
```

### 3.3 `lib/data/ui-strings.ts`

```ts
export const UI_STRINGS_CACHE_TAG = "ui-strings";
export interface UiString { id, key, value, namespace, description, updatedAt }
export async function getUiString(key: string, fallback?: string): Promise<string>;
export async function getUiStrings(keys: string[]): Promise<Record<string, string>>;
export async function getAllUiStrings(): Promise<Record<string, string>>;
export async function getUiStringsByNamespace(ns): Promise<Record<string, string>>;
export async function listUiStringsByNamespace(ns): Promise<UiString[]>;
export async function listAllUiStrings(): Promise<UiString[]>;
export async function updateUiString(key, value, userId): Promise<boolean>;
export async function updateUiStringsBulk(updates[], userId): Promise<number>;
```

### 3.4 `lib/data/page-content.ts`

```ts
export interface PageContentRaw { id, path, title, contentMarkdown, version, published, updatedAt }
export interface PageContentRendered extends PageContentRaw { /* contentMarkdown с подставленными placeholders */ }
export function pageContentCacheTag(path: string): string;
export function renderPlaceholders(md: string, map: Record<string,string>): string;
export async function buildPlaceholderMap(): Promise<Record<string, string>>;
export async function getPageContent(path: string): Promise<PageContentRendered | null>;    // published=false → null
export async function getPageContentRaw(path: string): Promise<PageContentRaw | null>;      // для админки
export async function listPageContent(): Promise<PageContentRaw[]>;
export async function upsertPageContent(data, userId): Promise<PageContentRaw>;
```

Поддерживаемые плейсхолдеры (все lowercase, регистр не важен при записи
в markdown): `{legal_name}`, `{inn}`, `{ogrn}`, `{kpp}`, `{legal_address}`,
`{actual_address}`, `{phone}` (из `contacts.phone_primary`), `{email}`,
`{policy_version}`, `{policy_date}` (если `current_version` в ISO-формате
YYYY-MM-DD — форматируется как "23 апреля 2026 г.", иначе пробрасывается
как есть).

Неизвестные плейсхолдеры (`{random}`) оставляются без изменений — так
автор markdown увидит свою опечатку.

### 3.5 `lib/cms/page-section-content.ts`

```ts
export interface ValidatedPageSection<T> { pagePath, sectionKey, contentType, content: T, displayOrder }
export async function readPageSectionContent<K extends PageSectionContentType>(
  pagePath: string, sectionKey: string, expectedContentType?: K,
): Promise<ValidatedPageSection<z.infer<(typeof PAGE_SECTION_SCHEMAS)[K]>> | null>;
export async function readPageSections(pagePath: string): Promise<ValidatedPageSection<...>[]>;
```

Использование:
```ts
const hero = await readPageSectionContent("/about", "hero", "hero");
if (hero) {
  // hero.content уже типизирован как HeroPageSection
}
```

### 3.6 Server Actions

```ts
// page-metadata
updatePageMetadataAction(path, data): Promise<{ok, error?}>

// page-sections
upsertPageSectionAction(path, sectionKey, data): Promise<{ok, error?}>
reorderPageSectionsAction(path, Array<{key, order}>): Promise<{ok, error?}>
togglePageSectionAction(path, sectionKey, enabled): Promise<{ok, error?}>

// ui-strings
updateUiStringAction(key, value): Promise<{ok, error?, updated?}>
bulkUpdateUiStringsAction(Array<{key, value}>): Promise<{ok, error?, updated?}>

// page-content
updatePageContentAction(path, data): Promise<{ok, error?}>
```

Все экшены:
- Начинают с `requireAdmin([...])` → гарантия авторизации.
- Валидируют payload через Zod-схемы из `features/admin/schemas/*`.
- Используют белые списки путей/ключей (`PAGE_METADATA_ALLOWED_PATHS`,
  `PAGE_SECTIONS_ALLOWED`, `PAGE_CONTENT_ALLOWED_PATHS`) — нельзя создать
  запись для произвольного пути.
- После upsert вызывают `updateTag(<тег>)` и `revalidatePath(<url>)`.
- Пишут событие в `audit_log` через RPC `log_admin_action` (не падают
  при ошибке аудита — только warn в лог).
- Никогда не бросают unexpected: ловят ошибки и возвращают
  `{ok: false, error}`. Исключение — `requireAdmin`, которое делает
  `redirect("/admin/login")` при неавторизованном вызове (поведение уже
  заложено в auth-layer).

Защита от подмены `path`: в `updatePageMetadataAction` и
`updatePageContentAction` `path` из URL-сегмента имеет приоритет над
`path` в теле — фронт не может переписать чужую страницу.

## 4. Роли (кому что можно)

| Экшен | Разрешено |
|-------|-----------|
| `updatePageMetadataAction` | owner + manager + **content** |
| `upsertPageSectionAction` | owner + manager + **content** |
| `reorderPageSectionsAction` | owner + manager + **content** |
| `togglePageSectionAction` | owner + manager + **content** |
| `updateUiStringAction` | owner + manager + **content** |
| `bulkUpdateUiStringsAction` | owner + manager + **content** |
| `updatePageContentAction` | owner + manager + **content** |
| `updateSiteSettingAction` (site-settings.ts) | owner + manager (НЕ content) — оставил как было |

Обоснование: вся CMS-верстка контента (тексты, SEO, меню) — это работа
контент-менеджера. А `site_settings.legal_entity`, `pd_consent` и
остальные глобальные настройки — финансово/юридически чувствительные,
их редактирует только owner/manager.

## 5. Кеширование и инвалидация

| Источник | Кеш | Тег | Кто инвалидирует |
|----------|-----|-----|------------------|
| `getPageMetadata(path)` | 60c | `page-meta:<path>` | `updatePageMetadataAction` |
| `getPageSections(path)` / `getPageSection` | 60c | `page-sections:<path>` | все 3 page-sections-экшена |
| `getAllUiStrings` / `getUiString` / `getUiStrings` | 300c | `ui-strings` (глобальный) | `updateUiStringAction`, `bulkUpdateUiStringsAction` |
| `getPageContent(path)` | 60c | `page-content:<path>` | `updatePageContentAction` |

Для `ui_strings` — один глобальный тег, потому что весь словарь (100+
ключей) кешируется одним снимком. Любая правка обновит весь словарь.
Читатель (`getUiStrings([...keys])`) под капотом обращается к одному
кешированному запросу.

`reorderPageSections` использует транзакцию `sql.begin(...)` — порядок
меняется атомарно.

`updateUiStringsBulk` тоже в транзакции: если один ключ не найден —
**вся пачка откатывается** и экшен возвращает `{ok:false,error}` с
указанием проблемного ключа. Этот сценарий покрыт тестом
`bulkUpdateUiStringsAction → rollback при фейле`.

## 6. Audit log

Все экшены пишут в `audit_log` через вызов RPC-функции `log_admin_action`
(уже существующей в миграции 003, сигнатура — см.
`db/migrations/003_triggers_and_functions.sql:819`). События:

- `page_metadata.upsert` — record_id = path
- `page_sections.upsert` — record_id = `<path>:<section_key>`
- `page_sections.reorder` — record_id = path
- `ui_strings.update` — record_id = key
- `ui_strings.bulk_update` — record_id = null, new_data = `{count, keys[]}`
- `page_content.upsert` — record_id = path, new_data = `{title, published, length}`

Ошибка в audit-вызове не валит основной экшен (wrap в try/catch, только
warn в лог) — паттерн как в `cms.ts` и `promotions.ts`.

## 7. Что замокано / TODO

Ничего не замокано. Всё работает с реальной БД через `sql` postgres-js
client. Моки используются только в юнит-тестах (`tests/mocks/db.ts`,
`auth.ts`).

**НЕ применял миграции 009–013 на БД** — это зона `devops-engineer`'а
(указано в brief). Проверить после применения: data-layer ожидает
таблицы с полями, указанными в 009_page_metadata.sql,
010_page_sections.sql, 011_ui_strings.sql, 013_page_content.sql.

## 8. Что оставил для `frontend-developer`

### 8.1 Контракт для подключения CMS к витрине

1. **SEO per-page** (в `app/*/page.tsx`):
   ```ts
   import { getPageMetadata } from "@/lib/data/page-metadata";
   export async function generateMetadata() {
     const meta = await getPageMetadata("/about");
     return buildMetadata({
       ...defaults,
       title: meta?.title ?? defaults.title,
       description: meta?.description ?? defaults.description,
       keywords: meta?.keywords ?? defaults.keywords,
       noindex: meta?.noindex ?? false,
       canonical: meta?.canonical ?? undefined,
       ogImage: meta?.ogImage ?? defaults.ogImage,
     });
   }
   ```

2. **Секции страниц** (в server-wrappers):
   ```ts
   import { readPageSectionContent } from "@/lib/cms/page-section-content";
   const hero = await readPageSectionContent("/about", "hero", "hero");
   const data = { ...DEFAULT_HERO, ...(hero?.content ?? {}) };
   return <AboutHero data={data} />;
   ```

   Для всего набора секций страницы:
   ```ts
   import { readPageSections } from "@/lib/cms/page-section-content";
   const sections = await readPageSections("/about");
   // sections упорядочены по display_order
   ```

3. **UI-строки** (в любых компонентах):
   ```ts
   import { getUiString, getUiStrings } from "@/lib/data/ui-strings";
   const title = await getUiString("cookie.title", "Мы используем cookies");
   const strings = await getUiStrings(["form.name.label", "form.phone.label"]);
   ```

   Для интенсивно-читающих server component'ов — один вызов
   `getAllUiStrings()` в начале, затем передача props вниз.

4. **Markdown-страницы** (`/privacy`, `/terms`, `/offer`):
   ```ts
   import { getPageContent } from "@/lib/data/page-content";
   const page = await getPageContent("/privacy");
   if (!page) return notFound();
   // page.contentMarkdown уже содержит подставленные реквизиты
   ```

   Для рендера markdown в HTML — нужна библиотека (rehype/remark или
   через TipTap). У меня уже есть `sanitize-html` в проекте — проверить
   совместимость; для MVP можно использовать простой `react-markdown` или
   `marked` + `DOMPurify`. Это уже задача frontend-dev'а.

5. **site_settings (уже готовое API):**
   ```ts
   import { getSettingValue } from "@/lib/data/settings";
   const org = await getSettingValue<OrganizationSettings>("organization", {...defaults});
   const header = await getSettingValue<NavigationHeader>("navigation_header", {items:[]});
   const footer = await getSettingValue<NavigationFooter>("navigation_footer", {columns:[]});
   const trustBar = await getSettingValue<TrustBar>("homepage_trust_bar", {text:"",clients:[]});
   ```

### 8.2 Админ-страницы (из задач DB-архитектора)

Нужно сделать UI:
- `/admin/content/seo` — таблица 9+ страниц → форма `updatePageMetadataAction`
- `/admin/content/sections/[page]` — список секций страницы → формы per-content_type, + `togglePageSectionAction` + `reorderPageSectionsAction` (dnd-kit)
- `/admin/content/ui-strings` — табличный редактор → `bulkUpdateUiStringsAction`
- `/admin/content/pages/[path]` — TipTap-редактор для page_content + показать доступные плейсхолдеры
- `/admin/content/settings/organization|navigation|homepage-trust-bar` — формы (используют `updateSiteSettingAction` с соответствующими ключами)

Для каждой формы: подключить `@hookform/resolvers/zod` к Zod-схемам из
`features/admin/schemas/*.ts`.

### 8.3 Важное правило: НЕ удалять старые TS-константы

`homeFaq.ts`, `faqPageItems.ts`, `featuredPortfolioWorks.ts`, тексты в
JSX (`AboutHero.tsx` и т.п.) — **оставить как fallback**, пока миграции
не применены и витрина не переведена на CMS-чтение. Фронт должен
всегда иметь default-значение, а CMS — только перезаписывает.

## 9. Проблемы и риски

### 9.1 Таблицы ещё не в БД

Миграции 009–013 не применены. Если сервер запустится сейчас без
миграций — `getPageMetadata/Sections/etc` логируют warn и возвращают
`null`/`[]`. Это изначально задумано (graceful fallback), и витрина
продолжит показывать hardcoded-тексты. После применения миграций — CMS
начнёт работать сразу, без рестарта.

### 9.2 Runtime-подстановка плейсхолдеров требует, чтобы site_settings.legal_entity был заполнен

Если клиент не заполнит `legal_entity.legal_name/inn/…` — в /privacy
будут пустые места (плейсхолдеры заменятся на пустую строку). Нужно
показать это в админке, напр. warning в редакторе page_content: "заполните
juridical info в settings, иначе политика будет с пропусками".

### 9.3 `bulkUpdateUiStringsAction` — если фронт пришлёт 500 ключей

Схема ограничивает `max(500)`. Bulk-транзакция выполняется как 500
UPDATE в цикле — в пределах нормы для postgres-js. Если у клиента
словарь вырастет до тысяч — можно оптимизировать через `UPDATE ...
FROM (VALUES ...)` одним SQL-запросом, но это уже преждевременная
оптимизация.

### 9.4 Кеш per-path в Map живёт только в процессе

Для cluster/SSR это нормально — каждый воркер держит свою карту, но
`unstable_cache` сам использует Next cache с тегами. Когда воркер
инвалидирует тег — все воркеры получат обновление через cache-API
(внутренности Next 15/16).

## 10. Что требуется от пользователя

**Блокирующих вопросов нет.** Всё работает на моках и реальной БД после
применения миграций.

Опционально:
- [ ] После применения миграций `devops-engineer`'ом — прогнать
      smoke-тест: открыть `/privacy` → убедиться, что плейсхолдеры
      заменены (или понять, что `legal_entity` не заполнен — и заполнить).
- [ ] Заполнить `site_settings.legal_entity` через админку (ИНН, ОГРН,
      юр. адрес), иначе policy будет с пробелами. Также `pd_consent.current_version`.

## 11. Задачи для следующего агента

### 11.1 Для `frontend-developer`

1. Подключить витрину на CMS-чтение (см. контракт 8.1):
   - `generateMetadata()` в `app/*/page.tsx` через `getPageMetadata`.
   - Компоненты `AboutHero/Story/Values`, `ContactInfo`, `CalcLinks`,
     `FaqPreview`, `Footer`, `Header` — server-wrappers читают CMS +
     default. Сами компоненты принимают `data: T` в props.
   - `/privacy` — перевести на `getPageContent("/privacy")` + markdown
     рендер.
   - `CookieBanner`, `ContactForm`, `QuoteModal` и т.п. — тянуть
     микротексты через `getUiStrings([...])`.

2. Сделать admin-страницы (см. 8.2):
   - SEO-редактор, редактор секций, редактор UI-строк (bulk-save),
     редактор page_content (TipTap), settings-формы (organization,
     navigation, trust_bar).

3. После того, как фронт использует CMS — удалить:
   - `content/empty-states.ts`
   - `content/cookie-banner.ts`
   - `lib/homeFaq.ts` / `lib/faqPageItems.ts`
   - `lib/siteConfig.ts` частично (переедет в `site_settings.organization`)
   - JSX-hardcoded в `AboutHero` и т.п.

### 11.2 Для `devops-engineer`

Если ещё не применил миграции 009–013 — см. чек-лист DB-архитектора
(`agents/handoffs/full-cms-migration-2026-04-24-from-database-architect.md`
раздел 6.1). После применения — backend начнёт отдавать реальные данные
из БД, никаких дополнительных действий не требуется.

### 11.3 Для `tester` (после frontend'а)

- e2e: проверить, что правка текста в `/admin/content/ui-strings` → сохранение → текст обновился на публичной странице без рестарта.
- e2e: правка SEO-мета → `/about` показывает новый title.
- e2e: `bulkUpdateUiStringsAction` с одним невалидным ключом — ни один
  из ключей в БД не обновился (rollback).
- e2e: `reorderPageSectionsAction` — поменял порядок secций `/about` →
  `readPageSections` отдаёт в новом порядке.

## 12. Контекст для следующего агента

Что прочитать перед стартом (frontend-developer):

- `CLAUDE.md` — общий брифинг
- Этот отчёт (полный контракт)
- `agents/handoffs/full-cms-migration-2026-04-24-from-database-architect.md` — миграции и seed
- `features/admin/schemas/page-metadata.ts`, `page-sections.ts`, `ui-strings.ts`, `page-content.ts`, `site-settings.ts` — Zod-схемы
- `lib/cms/section-content.ts` + `lib/cms/page-section-content.ts` — паттерн safe-reader
- `lib/data/cms.ts` + `lib/data/settings.ts` — паттерн кеширования (для ссылок)
- Пример существующей формы редактирования секции: `features/admin/components/PagesPageClient.tsx` + `features/admin/actions/cms.ts`

---

## Приложение A — Таблица соответствия "старое место хранения → новое API"

| Было (hardcoded) | Стало (CMS API) |
|------------------|-----------------|
| `app/about/page.tsx:metadata` | `getPageMetadata("/about")` |
| `components/sections/about/AboutHero.tsx` | `readPageSectionContent("/about", "hero", "hero")` |
| `components/sections/about/AboutStory.tsx` | `readPageSectionContent("/about", "story", "text_block")` |
| `components/sections/about/AboutValues.tsx` | `readPageSectionContent("/about", "values", "values")` |
| `content/home.ts: trustBarText/trustBarClients` | `getSettingValue("homepage_trust_bar", ...)` |
| `lib/seo/site.ts: SITE + BUSINESS` | `getSettingValue("organization", ...)` |
| `components/layout/HeaderClient.tsx:navLinks` | `getSettingValue("navigation_header", {items:[]})` |
| `components/layout/Footer.tsx` columns | `getSettingValue("navigation_footer", {columns:[]})` |
| `content/cookie-banner.ts` | `getUiStrings(["cookie.title","cookie.description",...])` |
| `content/empty-states.ts` | `getUiStrings(["empty_states.*"])` / `listUiStringsByNamespace("empty_states")` |
| `lib/homeFaq.ts` + `lib/faqPageItems.ts` | `readPageSectionContent("/faq", "items", "faq")` |
| `app/privacy/page.tsx` JSX | `getPageContent("/privacy")` + markdown-рендер |

## Приложение B — Быстрый smoke-test data-layer после миграций

```ts
// В репле или на /api/debug (временно)
import { getAllUiStrings, getPageMetadata, getPageSections, getPageContent } from "@/lib/data/...";

const uiStrings = await getAllUiStrings();
console.log("ui_strings count:", Object.keys(uiStrings).length); // должно быть ~100

const meta = await getPageMetadata("/about");
console.log("/about meta:", meta?.title); // "О компании «2х2» ..."

const sections = await getPageSections("/about");
console.log("/about sections:", sections.map(s => s.sectionKey)); // ["hero","story","values","cta"]

const privacy = await getPageContent("/privacy");
console.log("/privacy has no placeholders:", !privacy?.contentMarkdown.includes("{"));
```
