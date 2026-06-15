# Админ-страницы для нового CMS-стека (миграции 009–013)

**От:** frontend-developer
**Кому:** orchestrator → tester / code-reviewer
**Дата:** 2026-04-24
**Репозиторий:** `c:/Users/pup/Desktop/2x2/2x2-shop`
**Основание:**
- `agents/handoffs/full-cms-migration-2026-04-24-from-database-architect.md`
- `agents/handoffs/full-cms-backend-2026-04-24-from-backend-developer.md`

## Что сделано

Построено 5 админ-страниц поверх готового CMS-backend'а и расширена существующая страница настроек сайта. Все страницы используют общий UI-kit проекта (shadcn + RHF + Zod + Sonner), единый `AdminPageHeader`, и респектят роли `owner / manager / content` через server-side гарды `requireAdmin` в уже существующих actions.

### 1. `/admin/content/metadata` — SEO-мета страниц

**Файлы:**
- `c:/Users/pup/Desktop/2x2/2x2-shop/app/admin/content/metadata/page.tsx`
- `c:/Users/pup/Desktop/2x2/2x2-shop/features/admin/components/PageMetadataClient.tsx`

**UX:**
- Таблица whitelisted путей (`/`, `/about`, `/services`, `/portfolio`, `/contacts`, `/calculator`, `/faq`, `/blog`, `/privacy`, `/terms`, `/offer`) с колонками: путь, title, description, robots (index/noindex), обновлено.
- Клик по строке открывает drawer-редактор справа. Поля: title (счётчик ≤ 60), description (счётчик ≤ 160), keywords (TagsInput), og_image (URL), canonical (URL), noindex (checkbox с warning-подсказкой).
- Встроен живой SERP-предпросмотр (`SerpPreview`).
- Кнопка «+ Добавить» — только если есть пути без записи, открывает список доступных.

**Action:** `updatePageMetadataAction(path, data)` (уже есть в backend).

### 2. `/admin/content/sections` — универсальные блоки страниц (page_sections)

**Файлы:**
- `c:/Users/pup/Desktop/2x2/2x2-shop/app/admin/content/sections/page.tsx`
- `c:/Users/pup/Desktop/2x2/2x2-shop/features/admin/components/PageSectionsClient.tsx`
- `c:/Users/pup/Desktop/2x2/2x2-shop/features/admin/components/PageSectionEditor.tsx`

**Почему `/sections`, а не `/pages`:** старая админ-страница `/admin/content/pages` работает на legacy-таблице `pages` (статические страницы). Кроме того, `upsertPageSectionAction` делает `revalidatePath("/admin/content/sections")` — backend уже ожидает именно этот путь.

**UX:**
- Левая колонка — список 7 страниц из `PAGE_SECTIONS_ALLOWED` (/about, /contacts, /calculator, /portfolio, /faq, /blog, /services), с badge «N / M» (включённых / всего).
- Правая — карточки секций. Каждая карточка: номер (stepper со стрелками ↑↓), иконка, `section_key` + badge content_type (цвет-кодированный), метка «не заполнена / обновлено, дата», кнопки Eye/EyeOff (toggle), Copy (скопировать JSON в буфер), «Редактировать/Заполнить».
- Редактор — drawer справа с формой под каждый `content_type`:
  - **hero** (badge, title, description)
  - **text_block** (headline, paragraphs[], mission {title, text}?, stats[], image, image_alt)
  - **values** (headline, subheadline, items[icon/title/description])
  - **cards_grid** (headline, subheadline, cta_text_on_card, items[icon/title/description/href/badge])
  - **faq** (headline, subheadline, items[question/answer/emoji])
  - **cta** (headline, subheadline, button_text, button_url)
  - **contact_info** (form_title, info_title, map_embed_url, map_iframe_title, items[icon/label/binding/value/link/external])
  - **stats_grid** (items[value/label/icon])
- Fallback — generic JSON-редактор с live parse check (для новых типов, которых не покрыли).
- Кнопки «Сохранить» и «Сохранить и включить» (если секция выключена) — разом атомарно через `upsertPageSectionAction`.

**Reorder:** вместо drag-n-drop использован простой up/down — см. ниже «TODO».

**Action:** `upsertPageSectionAction`, `togglePageSectionAction`, `reorderPageSectionsAction`.

### 3. `/admin/content/ui-strings` — микротексты UI

**Файлы:**
- `c:/Users/pup/Desktop/2x2/2x2-shop/app/admin/content/ui-strings/page.tsx`
- `c:/Users/pup/Desktop/2x2/2x2-shop/features/admin/components/UiStringsClient.tsx`

**UX:**
- Левая колонка — список 11 namespace'ов + «Все строки», каждый с счётчиком строк и иконкой.
- Правая — поле search (по key/value/description) и список editable-textarea.
- Карточка строки: ключ (моно), badge namespace, description, textarea. Изменённые строки подсвечены (жёлтая полоса слева + фон), показывают кнопку «Откатить».
- В шапке — кнопки «Отменить» (revertAll) и «Сохранить (N)» с счётчиком несохранённых изменений.
- `beforeunload` guard — подтверждение ухода при dirty state.

**Action:** `bulkUpdateUiStringsAction` (атомарная транзакция на бэке).

### 4. `/admin/content/legal-pages` — markdown с плейсхолдерами

**Файлы:**
- `c:/Users/pup/Desktop/2x2/2x2-shop/app/admin/content/legal-pages/page.tsx`
- `c:/Users/pup/Desktop/2x2/2x2-shop/features/admin/components/LegalPagesClient.tsx`

**UX:**
- Левая колонка — список страниц из `PAGE_CONTENT_ALLOWED_PATHS` (сейчас `/privacy`, `/terms`, `/offer` — все три из whitelist'а схемы, не только privacy).
- Правая — редактор: title, checkbox «Публиковать», подсказка с plaintext-чипами плейсхолдеров (клик вставляет `{legal_name}` и т.п. в конец поля), textarea для markdown (200 000 символов макс.) со счётчиком.
- Версия и дата обновления — в шапке редактора.
- Отправка в `updatePageContentAction`, автоматически инкрементирует version на сервере.

**Placeholders:** все 9 (`legal_name`, `inn`, `ogrn`, `kpp`, `legal_address`, `actual_address`, `phone`, `email`, `policy_version`, `policy_date`) из `PAGE_CONTENT_PLACEHOLDERS` доступны к клику.

**⚠️ Важно:** использован plain textarea, а не TipTap. Markdown подстановка плейсхолдеров идёт на сервере (`renderPlaceholders` уже существует), TipTap оперирует HTML и потребовал бы отдельного md↔html-преобразования. Для MVP textarea достаточно и более предсказуема.

### 5. Расширение `/admin/content/settings`

**Файлы:**
- `c:/Users/pup/Desktop/2x2/2x2-shop/app/admin/content/settings/page.tsx` (обновлён)
- `c:/Users/pup/Desktop/2x2/2x2-shop/features/admin/components/SiteSettingsPageClient.tsx` (расширен)

**Добавлено 3 вкладки:**

- **Организация** — `organization` ключ: name, short_name, slogan, legal_name, description, short_description, theme_color (inline color swatch preview), price_range, founding_year, locale, og_image (upload), area_served (TagsInput), keywords_global (TagsInput).
- **Навигация** (header) — `navigation_header`: repeatable items {label, href, visible} + стрелки порядка. Порядок нормализуется при save (order = idx * 10).
- **Футер** — `navigation_footer`: до 6 колонок, каждая с title и вложенным repeatable items {label, href}. Двухуровневый reorder через стрелки.
- **Клиенты** — `homepage_trust_bar`: text + repeatable clients {name, logo}.

Плюс оставлены прежние вкладки: Контакты / Часы / Соцсети / Статистика / SEO / Реквизиты.

**Action:** `updateSiteSettingAction(key, data)` уже умел все 4 ключа — использован существующий.

### Шаблонный компонент `TagsInput.tsx`

**Файл:** `c:/Users/pup/Desktop/2x2/2x2-shop/features/admin/components/TagsInput.tsx`

Общий chip-editor для keywords, area_served, и любых repeatable-строковых полей. Поддерживает Enter / запятая для добавления, Backspace в пустом поле для удаления, paste комма-разделённых списков. Дедупликация и max-length.

### Обновление sidebar

**Файл:** `c:/Users/pup/Desktop/2x2/2x2-shop/features/admin/components/AdminSidebar.tsx`

В группе «Контент сайта» добавлены 4 пункта:
- SEO страниц → `/admin/content/metadata` (owner/manager/content)
- Секции страниц → `/admin/content/sections` (owner/manager/content)
- Микротексты UI → `/admin/content/ui-strings` (owner/manager/content)
- Правовые страницы → `/admin/content/legal-pages` (owner/manager/content)

Старые пункты (Главная, Акции, Команда, Портфолио, Настройки, Баннеры, Страницы, Меню) не тронуты, чтобы не сломать UI параллельных задач.

## Проверки

| Команда | Статус |
|---|---|
| `pnpm typecheck` | ✅ 0 errors |
| `pnpm lint` | ✅ 0 errors, 61 warnings (все — legacy в чужих файлах; в новых только benign `watch` warning от react-hook-form) |
| `pnpm test` | ✅ 449/449 passed |
| `pnpm build` | ✅ Compiled successfully, все 52 страницы сгенерированы, включая новые `/admin/content/{metadata,sections,ui-strings,legal-pages}` |

## Коммиты

В ветке `main` (поверх `bfd874a`):

| # | SHA | Описание |
|---|-----|----------|
| 1 | `2935662` | feat(cms): full CMS backend (migrations 009-013) |
| 2 | `90c998b` | feat(admin): SEO metadata editor for all public pages |
| 3 | `8e5eace` | feat(admin): universal page sections editor |
| 4 | `dc7354d` | feat(admin): UI microcopy editor with bulk save |
| 5 | `19e439c` | feat(admin): legal pages markdown editor |
| 6 | `b0d88c2` | feat(admin): organization, navigation and trust-bar tabs in site settings |

> Коммит #1 (backend) был собран мной, так как migrations/схемы/actions/data-layer от `backend-developer` / `database-architect` ещё не были закоммичены в репо — эти файлы лежали untracked. Без них мои страницы не собираются, поэтому я свёл их в один `feat(cms)` коммит, а дальше — по одной странице на коммит.

## Что работает

- ✅ Navigate в sidebar → все 4 новые страницы открываются
- ✅ SEO-metadata — добавление, редактирование, noindex toggle, SERP-preview
- ✅ Sections — per-page список секций, up/down reorder, toggle, edit, все 8 типов с типизированными формами
- ✅ UI strings — группировка, поиск, bulk edit, revert, beforeunload-guard
- ✅ Legal pages — редактирование markdown, плейсхолдеры, version/published
- ✅ Settings — 10 вкладок, 4 новые работают (organization/navigation/footer/trust_bar)

## Что осталось / TODO

### P1 — стоит сделать после MVP

- **Drag-n-drop для `page_sections`.** Сейчас reorder через стрелки ↑↓. `@dnd-kit` уже подключён в проекте (используется в Team, Portfolio). Замена тривиальная в `PageSectionsClient.tsx` → `SectionList`. Отложил, так как up/down проще и менее error-prone.
- **Rich-text / preview для legal-pages.** Сейчас plain textarea с markdown. Можно добавить split-view с preview через `remark-html`, но это ~50 строк зависимостей. Plaintext markdown работает всем известно — можно оставить.
- **Inline-save для `ui-strings`** — сейчас только bulk. При частых правках (одна-две строки) удобнее было бы single-save по blur. Не критично.

### P2 — на будущее

- **Preview на сайте прямо из редактора секции.** Можно добавить кнопку «Посмотреть на сайте» с открытием нужной страницы. Сейчас — просто `revalidatePath` + f5.
- **Диффы / версионирование `page_sections`.** Сейчас нет — при ошибке клиента нельзя откатиться. Audit-log в БД есть, можно добавить UI-лог в админке отдельной фичей.
- **Generic JSON-редактор для contact_info / stats_grid** — сейчас покрыт структурированной формой, но некоторые поля (binding, external) не слишком user-friendly. Можно улучшить, когда заполнится тестовая страница контактов.

## Что требует клиента

- ⏳ Заполнить **Реквизиты** (ИНН, ОГРН, юр. название, банк) во вкладке «Реквизиты» — это делает placeholders в `/privacy`/`/terms`/`/offer` осмысленными.
- ⏳ Заполнить **Организация** — name/slogan/description/area_served/keywords_global.
- ⏳ Прописать **навигацию** хедера и футера (сейчас пусто, если в БД нет seed'а).
- ⏳ Добавить **клиентов trust-bar** (ВТБ, Брусника, ЮКИОР, сети АЗС) — используется на главной, сейчас текстом без логотипов.
- ⏳ Написать / актуализировать **тексты юридических страниц** (privacy, terms, offer) — в БД могут быть только дефолты, клиент должен выверить.

## Ограничения (что НЕ трогал)

- ❌ Не менял витрину (`app/(shop)/*`, `components/sections/*`).
- ❌ Не применял миграции на прод — это задача `devops-engineer`.
- ❌ Не модифицировал старые `/admin/content/{team,portfolio,promotions,homepage,banners,menu,pages}` — только `settings` (расширение по ТЗ).
- ❌ Sanity sidebar ссылки на `/admin/content/pages` оставлены как есть (старая legacy-страница); новая `/admin/content/sections` — это отдельный пункт sidebar'а.

## Следующий шаг

Рекомендую передать **`tester`** — прогнать E2E/visual смоки по всем пяти страницам (особенно edit-drawer в `/metadata` и `/sections`; bulk-save и beforeunload в `/ui-strings`). После зелёного QA — **`devops-engineer`** для применения миграций 009–013 на прод (они уже в git, но clients БД могут быть ещё на 008).

---

_frontend-developer, 2026-04-24_
