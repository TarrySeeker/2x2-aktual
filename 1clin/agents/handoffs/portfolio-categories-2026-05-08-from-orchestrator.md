# Handoff: CRUD категорий портфолио + проверка категорий услуг

**От агента:** `orchestrator`
**Кому:** `backend-developer`
**Дата:** 2026-05-08
**Этап проекта:** admin-content / portfolio-categories

---

## 1. Контекст

Проект «2х2» (Ханты-Мансийск, реклама/полиграфия). Только индивидуальные расчёты, без фикс-цен и онлайн-оплаты. Прод: https://erfgv.website (UI работает — НЕ ЛОМАТЬ).

В прошлой итерации (коммиты `ec13cdd` + `f214cf5`) сделан CRUD категорий услуг по адресу `/admin/content/services-categories`:
- миграция `029_service_categories.sql` с 5 сидовыми категориями
- `features/admin/api/service-categories.ts`
- `features/admin/schemas/service-category.ts`
- `features/admin/actions/service-categories.ts`
- `app/admin/content/services-categories/page.tsx`
- `features/admin/components/ServiceCategoriesPageClient.tsx`
- кнопка-ссылка «Категории услуг» в шапке `/admin/content/services`
- Select в форме услуги тянет данные из БД через пропс `serviceCategories`

Сейчас нужно:
1. Проверить что категории услуг работают на проде
2. Сделать CRUD категорий портфолио по точно такой же архитектуре

## 2. Папки / окружение

- Код проекта: `c:/Users/pup/Desktop/2x2/2x2-shop`
- CLAUDE.md: `c:/Users/pup/Desktop/WORK/1clin/CLAUDE.md`
- LESSONS_LEARNED.md: `c:/Users/pup/Desktop/Claude-Shop-Starter/LESSONS_LEARNED.md` — **читать ОБЯЗАТЕЛЬНО**, особенно категории 1, 2, 3, 5, 18.

## 3. Часть 1: Проверка категорий услуг на проде

1. Прочитай `app/admin/content/services-categories/page.tsx` и связанные файлы — убедись что в коде всё на месте.
2. Через psql проверь что 5 категорий действительно в БД:
   ```bash
   ssh deploy@130.49.129.65 'docker compose -f ~/2x2-shop/docker-compose.yml exec -T -e PGPASSWORD=63e21e769b340bdfc3bf1da18edf5b94d473443e5d47fdae postgres psql -U postgres -d shop2x2 -c "SELECT id, slug, label, sort_order, is_published FROM service_categories ORDER BY sort_order;"'
   ```
3. Через curl проверь что HTTP 307 (редирект на login) — НЕ 500:
   ```bash
   curl -sI -o /dev/null -w "%{http_code}\n" https://erfgv.website/admin/content/services-categories
   ```
4. Если что-то сломано — починить. Если ок — переходи к части 2.

## 4. Часть 2: CRUD категорий портфолио

### 4.1. Исследование текущего состояния
- Как сейчас хранится категория в портфолио? Скорее всего колонка `portfolio_items.category` (свободный текст или enum).
- Где захардкожен список категорий портфолио? Поиск по `portfolio` + `categories`/`CATEGORY` в `lib/portfolio/`, `features/admin/components/Portfolio*`, `features/admin/schemas/portfolio*`.
- Какие компоненты используют этот список? (форма редактирования портфолио в админке + фильтр на витрине `/portfolio`).
- Список реальных категорий портфолио в проекте (для сидов).

### 4.2. Миграция `db/migrations/031_portfolio_categories.sql`
По образцу `029_service_categories.sql`:
- Таблица `portfolio_categories`: `id BIGSERIAL PK`, `slug TEXT UNIQUE NOT NULL` (CHECK regex), `label TEXT NOT NULL`, `description TEXT`, `sort_order INT NOT NULL DEFAULT 0`, `is_published BOOLEAN DEFAULT TRUE`, `created_at`, `updated_at`.
- Index на `(is_published, sort_order)`.
- CHECK constraint на slug формат + label не пустой.
- Триггер на `updated_at`.
- Сид: реальные категории из текущего захардкоженного списка, идемпотентно через `ON CONFLICT (slug) DO NOTHING`.
- **БЕЗ FK** на `portfolio_items.category` — слабая связь чтобы legacy-значения не падали (как в service_categories).
- При смене slug — UPDATE `portfolio_items.category` в транзакции (как в action для service-categories).

### 4.3. Data-layer и схемы
- `features/admin/api/portfolio-categories.ts` (по образцу `service-categories.ts`)
- `features/admin/schemas/portfolio-category.ts` (Zod)
- `features/admin/actions/portfolio-categories.ts` (server actions: create/update/delete + audit)

### 4.4. UI
- `app/admin/content/portfolio-categories/page.tsx` — страница CRUD
- `features/admin/components/PortfolioCategoriesPageClient.tsx` — клиентский компонент с диалогами
- Кнопка-ссылка «Категории портфолио» в шапке `/admin/content/portfolio` (как у сервисов)
- Select в форме редактирования портфолио тянет данные из БД через пропс (с legacy-fallback)

### 4.5. Витрина `/portfolio`
- Фильтр должен брать категории из БД, не из захардкоженного списка.
- Если в БД есть legacy значения — отображать их с пометкой (как в service_categories).

## 5. Грабли (LESSONS_LEARNED)

- **Категория 1 (RHF + select):** `defaultValues.category: ""` (НЕ null), без `defaultValue` в JSX `<select>`, `revalidatePath('/', 'layout')` в actions.
- **Категория 2 (BIGINT):** `z.coerce.number().int().positive()` для всех id.
- **Категория 3 (Stub-fallback):** админка возвращает `[]` при ошибке БД, в UI — empty-state.
- **Категория 5 (Свободный текст):** один источник истины — таблица + select из БД, legacy-значения в селекте отдельной option «(не из списка)».
- **Категория 18 (Audit log не блокирует):** try/catch вокруг `log_admin_action`.

## 6. Проверки

- `pnpm typecheck` зелёный
- `pnpm test` зелёный
- `pnpm build` зелёный
- Если есть тесты на portfolio — проверь что они проходят

## 7. Git

- Ветка `feat/portfolio-categories` от `main` (НЕ от remove-products).
- Коммиты по этапам (миграция, data-layer, UI, витрина).
- Push: `git push -u origin feat/portfolio-categories`.
- В `main` НЕ пушить.

## 8. Запреты

- НЕ править категории услуг (они уже работают).
- НЕ деплоить на VPS — только локально + push ветки.
- НЕ запускать миграции на проде — только подготовить файл.
- НЕ удалять существующие категории.
- Опираться на код service-categories как на референс.

## 9. Definition of Done

- [ ] Часть 1: подтверждено что категории услуг работают на проде (или починены).
- [ ] Миграция `031_portfolio_categories.sql` создана, идемпотентна.
- [ ] Data-layer / schemas / actions созданы.
- [ ] UI-страница `/admin/content/portfolio-categories` работает (CRUD).
- [ ] Кнопка «Категории портфолио» в шапке `/admin/content/portfolio`.
- [ ] Форма редактирования портфолио использует select из БД.
- [ ] Витрина `/portfolio` использует фильтр из БД.
- [ ] typecheck / test / build — зелёные.
- [ ] Ветка `feat/portfolio-categories` запушена.
- [ ] Отчёт содержит SHA коммитов, список файлов, список слогов категорий, команды для деплоя.

## 10. Финальный отчёт

Верни структурированно:
1. Часть 1 — статус (категории услуг работают / что починено)
2. Список созданных и изменённых файлов
3. SHA коммитов
4. Имя ветки
5. typecheck / test / build — результаты
6. Команды для пользователя для деплоя:
   - merge feat/portfolio-categories в main
   - архивирование + scp + tar + docker build + up
   - применение миграции 031 через psql/ssh
7. Список реальных слогов категорий портфолио, которые засеются (для проверки клиентом)
