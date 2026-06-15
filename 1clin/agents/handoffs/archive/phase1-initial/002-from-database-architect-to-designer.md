# Отчёт о передаче работ

**От агента:** `database-architect`
**Кому:** `designer`
**Дата:** 2026-04-13
**Этап проекта:** `02-database-schema` (выполнен) → `01-design-system` (следующий)

---

## 1. Что сделано

1. **Инициализирован Next.js 15 скаффолд** в `c:/Users/megos/OneDrive/Desktop/2x2-shop/` (папка была пустой): `package.json`, `tsconfig.json` (strict, `@/*`), `next.config.ts`, `.gitignore`, `next-env.d.ts`, `README.md`. `node_modules` не ставились (это делает frontend-developer).
2. **Создан Feature-Sliced скаффолд папок** `src/app`, `src/core`, `src/features`, `src/shared`, `src/store` с `.gitkeep`.
3. **Написана полная SQL-схема** `supabase/schema.sql`: 26 таблиц (включая специфичные для РК «2х2»), 11 ENUM-типов, ~60 индексов, 10 триггеров, 3 RLS-хелпера, RLS-политики на все таблицы (public read / public insert / user-own / admin / content-manager), 7 Storage buckets с политиками, RPC `search_products()`, тригер на `auth.users` для автосоздания профиля.
4. **Написан реалистичный seed** `supabase/seed.sql`: 27 категорий (полиграфия, наружка, фасады, оформление, реставрация), 11 товаров с галереей и параметрами калькулятора, 8 работ в портфолио (ВТБ, АЗС «АртСевер»/«Нефть», ЮКИОР, Pirelli, «Брусника», Федоровский и др.), 3 поста блога, 14 пунктов меню, 2 баннера, 5 страниц, 2 промокода, 3 отзыва, ~30 записей в settings (телефоны, часы, координаты, акции).
5. **Созданы Supabase-клиенты** в `src/core/lib/supabase/`: `server.ts` (cookies SSR), `client.ts` (singleton для браузера), `admin.ts` (service_role), `middleware.ts` (refresh session + защита `/admin`). Плюс корневой `src/middleware.ts`.
6. **Написаны рукописные TypeScript-типы** `src/core/types/database.ts` (полный `Database` интерфейс — совместим с `@supabase/supabase-js`) и `src/core/types/index.ts` (Row/Insert shorthand + расширенные join-типы + DTO форм + константы).
7. **Созданы `.env.local` и `.env.example`** с заглушками Supabase и рабочими тестовыми ключами СДЭК. Добавлены siteConfig и navigation fallback.
8. **Написана документация** `README.md` и `supabase/README.md` с ER-диаграммой, инструкцией по применению, описанием решений.

## 2. Артефакты

Все пути — абсолютные.

### Корень проекта (`c:/Users/megos/OneDrive/Desktop/2x2-shop/`)

| Файл | Что в нём |
|------|-----------|
| `package.json` | Зависимости: next@15, react@19, @supabase/ssr, @supabase/supabase-js, zod |
| `tsconfig.json` | TS strict, paths `@/*`, noUncheckedIndexedAccess |
| `next.config.ts` | remotePatterns для Unsplash + Supabase Storage |
| `next-env.d.ts` | Next.js type reference |
| `.gitignore` | Стандартный Next.js gitignore |
| `.env.example` | Полный список ENV с комментариями |
| `.env.local` | Заглушки Supabase + рабочие тестовые ключи CDEK |
| `README.md` | Инструкция запуска и структуры проекта |

### SQL и БД

| Файл | Что в нём |
|------|-----------|
| `supabase/schema.sql` | 26 таблиц, ENUM, индексы, триггеры, RLS, RPC, Storage buckets |
| `supabase/seed.sql` | Реалистичные демо-данные для РК «2х2» |
| `supabase/README.md` | ER-диаграмма, порядок применения, создание админа |

### src/app

| Файл | Что в нём |
|------|-----------|
| `src/app/layout.tsx` | Корневой layout с metadata, viewport, темой |
| `src/app/page.tsx` | Заглушка главной («В разработке») |
| `src/app/globals.css` | Минимальный reset (Tailwind подключит designer) |
| `src/app/(shop)/.gitkeep` | Каталог витрины |
| `src/app/admin/.gitkeep` | Каталог админки |
| `src/app/api/.gitkeep` | Каталог API-роутов |
| `src/middleware.ts` | Обёртка над updateSession — refresh + защита `/admin` |

### src/core

| Файл | Что в нём |
|------|-----------|
| `src/core/lib/supabase/server.ts` | SSR-клиент для Server Components / Server Actions |
| `src/core/lib/supabase/client.ts` | Singleton-клиент для Client Components |
| `src/core/lib/supabase/admin.ts` | Service-role клиент (webhook, миграции) |
| `src/core/lib/supabase/middleware.ts` | Рефреш сессии + редирект на /admin/login |
| `src/core/types/database.ts` | Рукописный `Database` интерфейс (соответствует schema.sql) |
| `src/core/types/index.ts` | Shorthand-типы, фильтры, DTO форм, константы |
| `src/core/config/site.ts` | siteConfig: контакты, гео, соцсети, brand-цвета, CDEK |
| `src/core/config/navigation.ts` | Fallback-пункты меню header/footer |

### src/features, src/shared, src/store

| Файл | Что в нём |
|------|-----------|
| `src/features/.gitkeep` | Placeholder под feature-модули |
| `src/shared/ui/.gitkeep` | Placeholder под shadcn/ui |
| `src/shared/layout/.gitkeep` | Placeholder под Header/Footer |
| `src/shared/providers/.gitkeep` | Placeholder под ThemeProvider и др. |
| `src/store/.gitkeep` | Placeholder под Zustand |

## 3. Ключевые решения

- **Решение:** Ввёл enum `product_pricing_mode` (`fixed | calculator | quote`) в `products`.
  **Почему:** Ниша «2х2» гибридная — часть позиций с фикс-ценой (визитки → «купить в 1 клик»), часть — с калькулятором (баннеры, световые буквы), часть — только заявка на расчёт (стелы, фасады). Это поле единым образом управляет тем, какой CTA показывать на карточке.

- **Решение:** `calculator_configs.formula` как JSONB с дискриминатором `type` (`per_unit`, `per_area`, `per_length`, `per_tiraj_tier`).
  **Почему:** Один тип формулы не покрывает все товары (визитки → тиражи, баннер → площадь, буквы → длина в см). JSONB + строгая union-типизация в TypeScript позволяет расширять формулы без DDL-миграций.

- **Решение:** Отдельная таблица `product_parameters` вместо только `products.attributes` JSONB.
  **Почему:** Нужны не только отображаемые характеристики, но и управляемые поля формы калькулятора (label, type, options с модификаторами цены, required). Плюс используются для фасетных фильтров в каталоге.

- **Решение:** Раздельные таблицы `leads`, `calculation_requests`, `contact_requests`.
  **Почему:** Принципиально разные сценарии и разная структура: лид — короткая форма «позвонить», calc_request — сложная заявка с параметрами и вложениями, contact_request — свободное сообщение. Объединение через один «inquiries» усложнило бы админку.

- **Решение:** `orders.installation_required/_address/_date/_notes` в основную таблицу, а не в JSONB.
  **Почему:** Для наружной рекламы монтаж — критичная часть заказа, нужна фильтрация и отчётность в админке. Хранить в отдельных колонках проще для SQL-запросов.

- **Решение:** `portfolio_items` — отдельная сущность, а не расширение products.
  **Почему:** Портфолио не продаётся, у него своя структура (клиент, отрасль, год, локация). Связь с каталогом — через `related_product_id`, позволяет показывать «примеры работ» на карточке услуги.

- **Решение:** RLS везде, включая `settings` (public read при `is_public = true`, admin write).
  **Почему:** anon-клиент витрины должен читать часть настроек (телефоны, часы, баннеры), но не должен видеть закрытые поля (ИНН, ключи). Флаг `is_public` решает это без отдельных таблиц.

- **Решение:** Полнотекстовый поиск через tsvector `russian` + GIN-индексы + RPC `search_products()`.
  **Почему:** Быстрее и точнее, чем `ILIKE`. Функция с `SECURITY DEFINER` позволяет использовать её из anon-клиента с корректным ранжированием и категорийной фильтрацией.

- **Решение:** Типы `database.ts` написаны вручную, а не сгенерены CLI.
  **Почему:** Реальный Supabase-проект ещё не поднят (P0 в USER-ACTIONS). Когда клиент поднимет проект, можно перегенерить одной командой — структура совместима с Supabase CLI output.

- **Решение:** Скаффолд без `npm install`.
  **Почему:** Оркестратор явно попросил не ставить пакеты. Frontend-developer сделает `npm install` на своём этапе и получит актуальные версии.

## 4. Проблемы и риски

- ⚠️ **Схема не применена на реальной БД** (её нет). Файлы готовы, но возможны мелкие баги, которые выплывут только при первом прогоне в Supabase SQL Editor. Рекомендую backend-developer'у перед этапом 06 прогнать `schema.sql` на чистом проекте и исправить, если что.
- ⚠️ **Код города СДЭК `1104` для Ханты-Мансийска** — предположение (в USER-ACTIONS P0). Надо подтвердить через СДЭК API `GET /location/cities?city=Ханты-Мансийск`.
- ⚠️ **Тестовые СДЭК-ключи** (из `cdek-reference.md`) вписаны в `.env.local` — работают, но только для edu-окружения. Для прода потребуются ключи клиента.
- ⚠️ **Storage buckets публичные** — для портфолио/каталога это нормально, но `attachments` (вложения к заявкам на расчёт) сделан приватным. Нужно убедиться, что загрузка файлов из формы будет идти через Storage с пользовательскими (anon) правами или через signed URL.
- ⚠️ **`reviews.status = 'pending'` на публичную вставку** — защита от CAPTCHA пока только на уровне DB. Нужно добавить rate-limit / hCaptcha на уровне API, чтобы не было спама.
- ⚠️ **Рукописные TS-типы** могут дрейфовать от SQL при ручных правках schema.sql. Как только поднимется реальный Supabase — надо сразу перегенерить через CLI и закоммитить.
- ⚠️ `pg_trgm` и `unaccent` расширения подключены, но пока не используются. Можно оставить для будущего «похожего» поиска.

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

(все пункты P0 уже есть в `USER-ACTIONS.md` — дублирую только новое/уточнения)

- [ ] **Supabase проект**: URL + anon key + service_role key → `.env.local`. **БЕЗ ЭТОГО БД НЕ ПОДНЯТЬ.**
- [ ] **Подтвердить код города СДЭК** для Ханты-Мансийска (сейчас стоит `1104`).
- [ ] **Проверить email** `sj_alex86@mail.ru` — его можно использовать для формы обратной связи или нужен корпоративный?
- [ ] **Подтвердить слоган** «2×2, потому что с нами просто!» (взят из брифа, используется в seed).
- [ ] **Логотип SVG/PNG** — пока заглушка `/logo-placeholder.svg` (не создан). Designer создаст временный SVG на этапе 01, но желательно получить оригинал.

## 6. Задачи для следующего агента (designer — этап 01)

1. **Прочитать контекст** (см. раздел 7).
2. **Подключить Tailwind CSS v4** в проект:
   - Установить `tailwindcss@next`, `@tailwindcss/postcss`, `postcss` в `package.json` (без запуска `npm install`).
   - Создать `postcss.config.mjs`, `tailwind.config.ts` (или `app.css` с `@theme` для Tailwind v4).
   - Подключить в `src/app/globals.css` через `@import "tailwindcss";` и `@theme` директиву.
3. **Описать дизайн-токены** (CSS vars + Tailwind theme):
   - Brand accent `#FF6600` (фирменный оранжевый «2х2»)
   - Dark bg `#09090B`, light fg `#FAFAFA`, secondary `#27272A`
   - Границы, тени, радиусы (12–16px карточки, 8–12px кнопки)
   - Glassmorphism-утилиты (backdrop-blur, bg rgba)
   - Brand glow (box-shadow с `#FF6600`)
4. **Подключить шрифты**:
   - Inter (текст) через `next/font/google`
   - Playfair Display (заголовки) через `next/font/google`
   - Создать fluid type scale (clamp) для H1–H6
5. **Подключить shadcn/ui**:
   - `npx shadcn@latest init` (конфиг без установки)
   - Сгенерировать базовые компоненты: `button`, `card`, `input`, `label`, `badge`, `dialog`, `sheet`, `dropdown-menu`, `tabs`, `select`, `textarea`, `form`, `skeleton`, `toast/sonner`.
   - Адаптировать под brand accent `#FF6600` через CSS-переменные.
6. **Темы light/dark** через `next-themes` + `ThemeProvider` в `src/shared/providers/theme-provider.tsx`. По умолчанию — тёмная (как в MaketRewiew2).
7. **Создать базовые layout-компоненты** (заглушки без бизнес-логики):
   - `src/shared/layout/Header.tsx` — логотип, навигация из `menu_items`/fallback, кнопки «Позвонить», «Избранное», «Корзина»
   - `src/shared/layout/Footer.tsx` — контакты, соцсети, меню footer, реквизиты, копирайт, логотип СДЭК
   - `src/shared/layout/PromoBar.tsx` — верхняя акционная плашка из settings
   - `src/shared/layout/MobileMenu.tsx` — slide-over на мобилке
   - `src/shared/ui/Logo.tsx` — SVG-заглушка «2×2» (оранжевый X + текст)
8. **Создать preview-страницу дизайн-системы** `src/app/design-system/page.tsx`:
   - Палитра цветов (брендовые + нейтральные)
   - Типографика (H1–H6, body, caption)
   - Кнопки (primary, secondary, outline, ghost, destructive, sizes)
   - Формы (input, select, textarea, checkbox, radio)
   - Карточки (product card preview, portfolio card preview)
   - Badge / Tag / Pill
   - Разделители, иконки (Lucide)
9. **Плейсхолдеры Header/Footer + новая главная** (полусервная — пока без БД):
   - Заменить текущую `src/app/page.tsx` на более содержательную заглушку с Header, Hero, Footer
   - Данные брать из `siteConfig` (не из БД — БД ещё не поднята)
10. **Обновить `package.json`** — добавить depencies для дизайна:
    - `tailwindcss`, `@tailwindcss/postcss`, `postcss`
    - `tailwindcss-animate`, `tailwind-merge`, `clsx`, `class-variance-authority`
    - `next-themes`
    - `lucide-react`
    - `framer-motion`
    - `sonner`
    - `@radix-ui/react-*` (через shadcn)
11. **Создать handoff** `agents/handoffs/003-from-designer-to-frontend-developer.md`.

## 7. Контекст для следующего агента

Обязательно прочитать в этом порядке:

- `c:/Users/megos/OneDrive/Desktop/1clin/CLAUDE.md` — общий брифинг «2х2»
- `c:/Users/megos/OneDrive/Desktop/1clin/01-design-system.md` — спека твоего этапа
- `c:/Users/megos/OneDrive/Desktop/1clin/agents/designer.md` — твоя роль и DoD
- `c:/Users/megos/OneDrive/Desktop/1clin/agents/handoffs/002-from-database-architect-to-designer.md` — этот файл
- `c:/Users/megos/OneDrive/Desktop/1clin/agents/handoffs/USER-ACTIONS.md` — что замокано

Полезное:
- `c:/Users/megos/OneDrive/Desktop/2x2-shop/src/core/config/site.ts` — все контакты, гео, соцсети, brand-цвета
- `c:/Users/megos/OneDrive/Desktop/2x2-shop/supabase/seed.sql` — как выглядят реальные товары/категории/портфолио, чтобы дизайнить под реальный контент
- Референсы: `MaketRewiew2` (основной), `MaketRewiew3` (TiltCard, Lenis, SEO) — упомянуты в CLAUDE.md

## 8. Как продолжить (инструкция для пользователя)

> Оркестратор уже знает что дальше. Если нужно вручную:
> «Прочитай `agents/designer.md` и `agents/handoffs/002-from-database-architect-to-designer.md`, выполняй этап 01 (дизайн-система) автономно. Все файлы пиши в `c:/Users/megos/OneDrive/Desktop/2x2-shop/`.»
