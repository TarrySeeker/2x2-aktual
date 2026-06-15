# Handoff 001: orchestrator → database-architect

**От:** `orchestrator`
**Кому:** `database-architect`
**Дата:** 2026-04-13
**Этап проекта:** 02 — Схема БД Supabase
**Статус:** 🔵 в работе

---

## 1. Что сделано до тебя

- Orchestrator изучил полный контекст проекта (`CLAUDE.md`, `instruction.md`, этапные файлы 01–11, `cdek-reference.md`).
- Составлен master-plan (`agents/decisions/master-plan.md`).
- Создан `USER-ACTIONS.md` со всеми блокерами (Supabase проект пока в P0).
- Создана папка для кода магазина: **`c:/Users/megos/OneDrive/Desktop/2x2-shop/`** (пустая — ты первый, кто в ней работает).
- Мы в автономном режиме: **НЕ жди уточнений, принимай решения сам и логируй в отчёте**.

## 2. Контекст

Мы делаем интернет-магазин для рекламной компании «2х2» (Ханты-Мансийск):
- ~200 позиций каталога (полиграфия + наружная реклама)
- Часть позиций с фиксированной ценой → «Купить в 1 клик»
- Часть — индивидуальный расчёт → заявки
- Главная фича каталога — онлайн-калькулятор с параметрами (тираж, размер, материал)
- Есть раздел «Портфолио» — специфика агентства
- Роли админки: `owner` / `manager` / `content`

Стек зафиксирован: **Next.js 15 App Router + React 19 + TS strict + Supabase + Tailwind v4**.

## 3. Твои задачи

### 3.1 Инициализация Next.js проекта в `c:/Users/megos/OneDrive/Desktop/2x2-shop/`

Поскольку папка пустая, ты — первый кто в ней работает. Создай минимальный Next.js-скаффолд через файлы (не `create-next-app`, чтобы не тянуть лишний interactive CLI):

- `package.json` с зависимостями: `next@^15`, `react@^19`, `react-dom@^19`, `typescript@^5`, `@supabase/supabase-js`, `@supabase/ssr`, `zod`, `@types/node`, `@types/react`, `@types/react-dom`
- `tsconfig.json` (strict, paths `@/*` → `./src/*`)
- `next.config.ts` (минимум)
- `.gitignore` (стандартный next)
- `.env.local` и `.env.example` с переменными из `02-database-schema.md`
- `src/app/layout.tsx` + `src/app/page.tsx` — заглушки («2х2 shop — в разработке»)
- `src/app/globals.css` — минимум (Tailwind подключит designer)
- `README.md` в корне — как поднять проект

Структура папок (Feature-Sliced), создай только пустые каталоги с `.gitkeep`, где нужно:
```
src/
  app/
    (shop)/
    admin/
    api/
  core/
    types/
    lib/supabase/
    config/
  features/
  shared/ui/
  shared/layout/
  shared/providers/
  store/
```

### 3.2 Схема БД (основная работа)

Расширь базовую схему из `02-database-schema.md` под специфику «2х2» — это **рекламная компания, а не типовой e-commerce**. Обязательные дополнения:

- **Таблица `portfolio_items`** — работы для портфолио:
  - `id`, `title`, `slug`, `description`, `category_id` (ссылка на categories — тип услуги), `industry` (отрасль клиента), `client_name`, `location` (Сургут/Ханты-Мансийск/…), `year`, `cover_url`, `images` (TEXT[]), `related_product_id`, `is_featured`, `sort_order`, `created_at`, `updated_at`
- **Таблица `calculator_configs`** — конфигурация онлайн-калькулятора для товара:
  - `id`, `product_id`, `formula` (JSONB — описание формулы/параметров), `fields` (JSONB — список полей формы с типами), `min_price`, `max_price`
- **Таблица `calculation_requests`** — заявки «заказать расчёт» (для сложных услуг):
  - `id`, `product_id` (nullable), `customer_name`, `customer_phone`, `customer_email`, `params` (JSONB — введённые параметры), `attachments` (TEXT[]), `comment`, `status` ENUM(`new`, `in_progress`, `quoted`, `approved`, `rejected`), `manager_comment`, `quoted_amount`, `assigned_to`, `created_at`, `updated_at`
- **Таблица `product_parameters`** — параметры для калькулятора/фильтров (тираж, размер, материал):
  - `id`, `product_id`, `key`, `label`, `type` (number/select/range), `options` (JSONB), `unit`, `required`, `sort_order`
- **Таблица `services_sections`** (опционально, можно через categories) — крупные разделы: «Полиграфия», «Наружная реклама», «Оформление», «Реставрация», «Фасады»

Дополни также:
- В `orders` добавить поля для монтажа: `installation_required` BOOL, `installation_address` TEXT, `installation_date` DATE
- В `settings` добавить специфичные ключи «2х2»: `company_slogan`, `working_hours`, `map_coords`, `portfolio_enabled`, `calculator_enabled`
- Таблица `leads` — универсальные лиды с формы «купить в 1 клик» / «заказать звонок» (имя, телефон, контекст страницы, UTM, статус)
- Таблица `contact_requests` — обратная связь из формы контактов (тема, сообщение, ответ админа)

### 3.3 RLS и функции

- Публичное чтение для `portfolio_items`, `calculator_configs`, `product_parameters` (через `is_active` где уместно)
- Публичная вставка для `calculation_requests`, `leads`, `contact_requests`
- Админский доступ через функцию `is_admin()` / `is_content_manager()`
- Триггер `update_updated_at` для всех новых таблиц
- Триггер автогенерации номера заявки для `calculation_requests` (`CR-000001`)

### 3.4 Клиенты Supabase

- `src/core/lib/supabase/server.ts` — серверный (cookies-based)
- `src/core/lib/supabase/client.ts` — браузерный
- `src/core/lib/supabase/admin.ts` — service_role (для API-роутов и миграций)
- `src/core/lib/supabase/middleware.ts` — хелпер для refresh сессии

### 3.5 Типы

- `src/core/types/database.ts` — рукописные типы (раз Supabase не поднят, нельзя генерить через CLI). Опиши все таблицы как `Database["public"]["Tables"]["x"]["Row"/"Insert"/"Update"]`.
- `src/core/types/index.ts` — удобные shorthand-типы и ProductFilters, PortfolioFilters, CalculationRequest и т.д.

### 3.6 Seed-данные (реалистичные для «2х2»)

Заполни seed:
- Категории: «Визитки», «Листовки», «Буклеты», «Баннеры», «Вывески», «Световые буквы», «Стелы», «Входные группы», «Архитектурная подсветка», «Фасады», «Оформление», «Новогоднее оформление», «Реставрация»
- Settings: `company_name='Рекламная компания 2х2'`, телефон `+7-932-424-77-40`, адрес `ул. Парковая 92 Б, Ханты-Мансийск`, часы работы, `cdek_from_city_code=1104`
- 5–10 тестовых товаров (визитки, листовки, баннер 1м², вывеска, световая буква, стела АЗС, входная группа)
- 5–8 портфолио (ВТБ, Брусника, ЮКИОР, АЗС «АртСевер», Pirelli) — с моковыми фото из Unsplash
- 3 тестовых блог-поста («Как выбрать вывеску», «Стоимость наружной рекламы в Ханты-Мансийске», «Требования к рекламным конструкциям в ХМАО»)
- Меню навигации (header + footer)
- 2 баннера (hero + promo)
- 1 тестовый промокод `WELCOME10` (percent, 10%, min_order=1000)

### 3.7 ENV файлы

`.env.local` (с тестовыми заглушками) + `.env.example` (без секретов, для коммита).

Использовать тестовые СДЭК-ключи из `cdek-reference.md`:
```
CDEK_API_URL=https://api.edu.cdek.ru/v2
CDEK_CLIENT_ID=wqGwiQx0gg8mLtiEKsUinjVSICCjtTEP
CDEK_CLIENT_SECRET=RmAmgvSgSl1yirlz9QupbzOJVqhCxcP5
```

`NEXT_PUBLIC_SUPABASE_URL` / `ANON_KEY` — заглушка `https://placeholder.supabase.co` / `placeholder-anon-key`. Отметь в handoff, что реальный проект нужно поднять (это в USER-ACTIONS P0).

## 4. Куда писать файлы

**ВСЕ файлы проекта — в `c:/Users/megos/OneDrive/Desktop/2x2-shop/`**, а НЕ в `1clin`. Папка `1clin` — только для md-доков и handoff'ов.

## 5. Критерии готовности (DoD)

- [ ] Next.js 15 скаффолд создан и запускается (`next dev` должен работать после `npm install`, но ставить пакеты не обязательно — это сделает frontend-developer)
- [ ] `schema.sql` содержит ВСЕ таблицы (базовые + специфичные «2х2»)
- [ ] RLS описан для всех таблиц
- [ ] Триггеры описаны
- [ ] `seed.sql` с реалистичными данными (не lorem ipsum)
- [ ] Supabase клиенты созданы (server / client / admin / middleware)
- [ ] TypeScript типы описаны вручную (Database + shorthand)
- [ ] `.env.local` и `.env.example` созданы
- [ ] README с инструкцией (как применить schema, как запустить)
- [ ] Всё в папке `c:/Users/megos/OneDrive/Desktop/2x2-shop/`

## 6. Что мокать / Что требует пользователя

- Supabase URL и ключи — заглушки, пункт P0 в USER-ACTIONS
- SQL не выполняется в реальной БД (её ещё нет) — просто файлы готовы к применению
- Service role — заглушка

## 7. Твой отчёт

После выполнения — создай файл `agents/handoffs/002-from-database-architect-to-designer.md` по шаблону `TEMPLATE.md`, где:
- перечислишь все созданные файлы с путями
- зафиксируешь архитектурные решения с обоснованием
- опишешь задачи для designer (этап 01: дизайн-система, токены, ui-kit — основа для frontend)
- укажешь где брать контекст

## 8. Как продолжить

После завершения вернись с кратким резюме (не более 300 слов) — orchestrator прочитает его и запустит designer'а.
