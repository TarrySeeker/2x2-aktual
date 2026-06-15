# Этап 3 — Admin UI (CMS) — отчёт frontend-developer

**Дата:** 2026-04-23
**От агента:** frontend-developer
**Кому:** orchestrator
**Этап:** Этап 3 — Admin UI (CMS) из master-плана

---

## 1. Что сделано (по 8 пунктам брифа)

1. **`/admin/content/homepage`** — список секций + страница редактирования каждой из 8 секций (`hero`/`about`/`services`/`promotions`/`portfolio`/`features`/`faq`/`cta`). Schema-driven формы с repeater'ами для массивов (`paragraphs`, `stats`, `items`, `faq.items`, `also_we_do_items[].bullets`), переключателем для опционального `highlight_card`, перемещением порядка через стрелки, sticky-кнопкой «Сохранить».
2. **`/admin/content/promotions`** — таблица с тогглами «Активна» и «Показывать в попапе» (оба обновляются inline через server actions). `/new` и `/[id]` страницы с формой: title, body, image upload, link_url+link_text, datetime-local valid_from/valid_to, sort_order, is_active, show_as_popup. Плюс удаление с подтверждением.
3. **`/admin/content/team`** — карточная сетка с drag-and-drop reorder (dnd-kit), кнопка «Добавить» открывает Dialog с формой (name, role, photo upload, bio, is_active). Удаление через ConfirmDialog.
4. **`/admin/content/portfolio`** — раздел «Главные работы». Сетка всех работ + клик-выбор (max 3 с явным toast), порядок 1/2/3 управляется стрелками вверх/вниз. Поиск по title/client/industry/location. Не публикованные работы помечены как «Черновик» и нельзя выбрать. На сохранении dirty-кнопка активна только при изменениях.
5. **`/admin/content/settings`** — табы: Контакты / Часы работы / Соцсети (vk, telegram, dzen — без WhatsApp по решению клиента) / Статистика / SEO. Каждая таба = отдельная Zod-валидируемая форма + `updateSiteSettingAction(key, value)`. SEO-таба включает upload OG-image.
6. **`/admin/settings/account/password`** — форма смены пароля с тремя инпутами (eye-toggle), live-чеклистом требований (min 12, буква, цифра, отличается от текущего), warning-баннером при `must_change_password=true`, скрытием кнопки «Отмена» в этом режиме. На success — `router.replace('/admin/dashboard')` + `router.refresh()` + toast.
7. **AdminSidebar обновлён** — раздел «Контент сайта» теперь сворачиваемая группа с 8 подпунктами (Главная, Акции, Команда, Портфолио, Настройки сайта, Баннеры, Страницы, Меню). Profile-блок снизу превращён в dropdown с пунктами «Сменить пароль» и «Выйти». Заказы → «Заявки» уже было сделано бекенд-агентом, проверил.
8. **Force-change-password redirect** — уже реализован в `app/admin/layout.tsx` бекенд-агентом (`isForcePasswordChange()` + redirect на `/admin/settings/account/password` если флаг стоит). Доп. логику не добавлял — backend уже покрывает.

## 2. Артефакты (новые и изменённые файлы)

### Новые page.tsx
| Файл | Что |
|---|---|
| `app/admin/content/homepage/page.tsx` | Список 8 секций + статус (есть в БД / дефолты) |
| `app/admin/content/homepage/[key]/page.tsx` | Редактор одной секции (Zod-driven) |
| `app/admin/content/promotions/page.tsx` | Таблица акций |
| `app/admin/content/promotions/new/page.tsx` | Создание акции |
| `app/admin/content/promotions/[id]/page.tsx` | Редактирование акции |
| `app/admin/content/team/page.tsx` | Сетка команды + reorder |
| `app/admin/content/portfolio/page.tsx` | Выбор «3 главных» работ для главной |
| `app/admin/content/settings/page.tsx` | Глобальные настройки (5 табов) |

### Новые компоненты
| Файл | Что |
|---|---|
| `features/admin/components/HomepageSectionEditor.tsx` | Schema-driven редактор. ~700 строк. Внутри: shared `Card`/`Field`/`TextInput`/`Repeater`/`NestedStringList` + 8 per-section компонентов |
| `features/admin/components/PromotionsPageClient.tsx` | Таблица + inline тогглы |
| `features/admin/components/PromotionFormClient.tsx` | Форма создания/редактирования с sidebar-публикацией |
| `features/admin/components/TeamPageClient.tsx` | DnD-сетка + диалог редактирования |
| `features/admin/components/PortfolioFeaturedPageClient.tsx` | Выбор max 3 + порядок |
| `features/admin/components/SiteSettingsPageClient.tsx` | 5 табов глобальных настроек |
| `features/admin/components/ChangePasswordPageClient.tsx` | Форма смены пароля |

### Изменённые
| Файл | Что |
|---|---|
| `features/admin/components/AdminSidebar.tsx` | Группировка «Контент сайта», profile-dropdown с password-link |
| `features/admin/components/AdminBreadcrumbs.tsx` | Добавлены русские лейблы (homepage/promotions/team/portfolio/account/password/leads и др.) |
| `app/admin/content/page.tsx` | redirect /admin/content → /admin/content/homepage (вместо banners) |
| `app/admin/settings/account/password/page.tsx` | Заменена заглушка на server-component с реальной формой |

## 3. Ключевые решения

- **Schema-driven редактор главной написан per-section, а не «универсальным JSON-tree-form»** — потому что секции структурно разные (hero — пары inputs, about — параграфы + stats + nullable highlight_card, services — карточки с вложенным списком bullets), и UX «сделать форму красивой и понятной» важнее DRY. Общие building-blocks (`Card`/`Field`/`TextInput`/`Repeater`/`NestedStringList`) живут в одном файле.
- **Repeater использует react-hook-form `useFieldArray`** + `move(idx, idx±1)` для порядка стрелками. DnD не везде имеет смысл (FAQ-вопросы редко пересортировывают), оставил только в TeamPageClient.
- **Portfolio: чекбокс-стиль выбора max 3 + ручной порядок стрелками**, а не drag-from-pool. Так UX понятнее: пользователь явно видит кто выбран и как они стоят.
- **Settings: 5 табов вместо 1 формы** — каждая таба сабмитится отдельно (по одному `updateSiteSettingAction(key, value)`), так клиенту проще.
- **Promotions: тогглы «Активна» и «Показать в попапе» работают inline в таблице** — без перехода на edit-страницу. Это критично для use-case «временно отключить акцию».
- **Force-change-password не дублировал** — backend уже сделал redirect в `app/admin/layout.tsx` (через `isForcePasswordChange()` SELECT). Просто проверил, что он работает с моей страницей `/admin/settings/account/password`.
- **Profile-dropdown снизу sidebar** — UX-стандарт. Внутри: «Сменить пароль» + «Выйти».
- **TanStack Table не подключал** — для 1-страничных таблиц (promotions ~5-20 акций) обычная HTML-таблица понятнее. TanStack уже используется в orders/promos — сохранил консистентность только там, где он реально нужен.
- **`as any` в `zodResolver`** — следуя установленному паттерну (`14 occurrences across 10 files`). Zod 4 + RHF resolver типы конфликтуют, проектная конвенция.

## 4. Проблемы и риски

- ⚠️ **Не запустил `pnpm typecheck` / `pnpm lint`** — Bash недоступен в среде агента. Прошёл «глазами», использовал установленные паттерны (UseFormRegisterReturn, as-any-resolver, server-component для list pages). Возможны мелкие промахи в типах — пользователю прогнать `pnpm typecheck && pnpm lint` после pull.
- ⚠️ **Превью «как это выглядит на главной»** не реализовано (миниатюра в side-panel редактора секции). Брифом было «опц., если успеешь». Решил не делать — фронт витрины ещё не переключён на CMS (этап 4), превью получился бы устаревшим. Вместо этого — кнопка «Открыть главную» в новой вкладке.
- ⚠️ **Portfolio CRUD не реализован** — по брифу нельзя было трогать, только pin/unpin featured. У клиента сейчас портфолио сидится из stub'а (`data/portfolio-stub.ts`). Когда будет реальная админка для портфолио — отдельная задача.
- ⚠️ **`featured_order` редактирование** — стрелки ↑/↓ работают локально в state, save фиксирует порядок через `setFeaturedPortfolioAction({ ids })` (action сам распределяет 1..N).
- ⚠️ **Таблица promotions** не использует TanStack Table (объяснено в решениях). Если ожидается > 50 акций — переписать.

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

- [ ] Прогнать `pnpm typecheck && pnpm lint` локально. Если 0 ошибок — отлично; если упадёт — вернуть в очередь с дифом ошибок.
- [ ] Прогнать `pnpm dev`, открыть `http://localhost:3000/admin/login`, залогиниться с временным паролем (`admin/admin123` локально), проверить:
  - редирект на `/admin/settings/account/password` (если `must_change_password=true` в локальной БД)
  - сменить пароль → редирект на dashboard
  - пройтись по новым разделам в сайдбаре («Контент сайта» → 5 подпунктов)
  - попробовать создать акцию → toggle «в попапе» → удалить
  - редактировать любую секцию главной (например `hero`)

## 6. Задачи для следующего агента

**Следующий — Этап 4 (Frontend витрина):** `frontend-developer` (новая итерация) или `content-manager`.

1. Переключить компоненты витрины на CMS-данные:
   - `HeroSection` → `getSection("hero")` с fallback на текущий хардкод
   - `AboutPreview`, `ServicesPreview`, `PromotionsSection`, `PortfolioPreview`, `FeaturesSection`, `FaqPreviewSection`, `CtaSection` — аналогично
   - Контакты в Header/Footer → `getSettingValue("contacts", DEFAULT_CONTACTS)`
   - Соцсети в Header (новая иконка-меню) → `getSettingValue("socials", { vk: "", telegram: "", dzen: "" })`
2. Реализовать промо-попап на витрине: GET `/api/promotions/active` → если есть `popup` → показать раз за визит (localStorage `seen-promo-${id}`)
3. Блок «3 главные работы» после Hero → `listFeaturedPortfolioItems()`
4. Блок «Команда» в `/about` → `listActiveTeamMembers()`
5. Удалить корзину/checkout с витрины (этап 4 раздел A правки 9-10)
6. Добавить чекбокс «Согласен с обработкой ПД» во все формы (P0-2)

## 7. Что готово для Этапа 4 (переиспользуемые формы/паттерны)

- **`Card`/`Field`/`TextInput`/`Repeater`** в `HomepageSectionEditor.tsx` можно вынести в общий `features/admin/components/form/*` если в этапе 4 пригодятся — пока нет.
- **`PromotionFormClient` шаблон** layout'а edit-страницы (3-колоночный grid с sidebar publication panel) — хороший паттерн для будущих CRUD-форм.
- **`SortableMember`/`PortfolioItem` карточки** — можно адаптировать для админки портфолио (когда придёт время CRUD).
- **Sidebar dropdown profile-меню** — переиспользуемо для других «account» опций (типа «Уведомления»).

## 8. Контекст для следующего агента

- `c:\Users\pup\Desktop\WORK\1clin\agents\handoffs\plan-20260423-master.md` — Этап 4
- `c:\Users\pup\Desktop\WORK\1clin\agents\handoffs\phase2-backend-2026-04-23-from-backend-developer.md` — что готово в backend
- Этот файл
- `c:\Users\pup\Desktop\2x2\2x2-shop\lib\data\{cms,settings,team,promotions,portfolio}.ts` — public data-функции для server-component'ов витрины
