# ЭТАП 1 — ФУНДАМЕНТ. Стартовый брифинг для всех агентов

**Дата:** 2026-04-15
**Прогон:** run-agents.sh (10 агентов)
**Режим:** headless, acceptEdits
**Этап:** 1 из 7 (см. `agents/handoffs/PHASES.md`)

---

## 🎯 Главная задача этого прогона

**Интегрировать в макет Yna весь необходимый backend-фундамент, не трогая визуал главной страницы.**

На выходе:
- Yna-макет (главная, Header, Footer, HeroYna, секции) работает **визуально 1:1** как был
- Под капотом: подключён Supabase, middleware auth, Zustand-сторы, провайдеры, типы, SEO-метаданные
- В `supabase/migrations/` лежат готовые миграции полной схемы БД (27 таблиц)
- `.env.example` содержит все нужные переменные
- `package.json` обновлён: добавлены зависимости из My (Zustand, Radix, Supabase client, Framer/Lenis уже есть и т.д.)
- Sanity удалён целиком; `/studio` роут удалён; схемы из `sanity/schemas/` мигрируют в Supabase-таблицу `portfolio_items`
- `pnpm build` и `pnpm tsc --noEmit` в 2x2-shop проходят без ошибок
- Новых публичных страниц **не добавляем** (каталог/корзина/чекаут/админка — Этап 2-5)

---

## 📂 Три папки и их роли

| Папка | Роль | Что с ней делать |
|-------|------|-------------------|
| `/c/Users/pup/Desktop/2x2/2x2-shop` | **Рабочая папка (SHOP_DIR)** | Сюда пишем ВЕСЬ новый код. Клон Yna. Git-инициализирован. |
| `/c/Users/pup/Desktop/2x2/2x2-Yna` | Эталон визуала | **Read-only.** Сверяемся, чтобы визуал главной остался как был. |
| `/c/Users/pup/Desktop/2x2/2x2-My` | Донор функционала | **Read-only.** Берём миграции, API, store, lib, middleware, типы. |
| `/c/Users/pup/Desktop/WORK/1clin` | Документация | Только md-файлы: инструкции, handoffs, decisions. Код СЮДА НЕ ПИШЕМ. |

---

## 🛡 Неприкосновенные части Yna

Следующее **НЕЛЬЗЯ** менять в этом этапе:
- `src/app/page.tsx` (главная Yna) — визуал, компоновка, анимации
- `src/components/hero/HeroYna.tsx` — typewriter, blobs, parallax
- Все секции на главной (портфолио, услуги, отзывы, CTA)
- Шрифты (Manrope + Rubik через next/font)
- Цветовой токен `#FF6B00` и связанные оттенки
- SVG fractal noise, blob-анимации, useInView
- `src/components/Header.tsx` и `src/components/Footer.tsx` — можно только ДОПОЛНЯТЬ (добавить иконку корзины/темы, если Yna без неё), но не перерисовывать

---

## ✅ Разрешённые изменения

- Добавить файлы в `src/lib/supabase/*`, `src/store/*`, `src/providers/*`, `src/types/*`
- Добавить `src/middleware.ts`
- Обновить `src/app/layout.tsx` — добавить `<SupabaseProvider>`, `<ThemeProvider>`, `<Toaster>`
- Обновить `next.config.ts` — `remotePatterns` для `images.unsplash.com`, `standalone` output
- Обновить `package.json` — добавить зависимости
- Создать `supabase/migrations/*.sql`, `supabase/seed.sql`
- Создать `.env.example`, `.env.local` (с мок-значениями)
- Удалить `sanity/`, `src/app/studio/`, зависимости `next-sanity`, `@sanity/vision`, `sanity`, `@sanity/image-url`
- Добавить SEO: `src/app/robots.ts`, `src/app/sitemap.ts`, `src/lib/seo/*`

---

## 🛠 Стек и зависимости

Оставляем из Yna:
- Next.js 16, React 19, Tailwind 4, Framer Motion, Lucide, next/font (Manrope + Rubik)
- EmailJS (пока; позже заменим на /api/contact)
- React Hook Form

Добавляем из My:
- `@supabase/supabase-js`, `@supabase/ssr`
- `zustand` (корзина, wishlist, UI-store)
- `zod` (валидация форм и API)
- `sonner` (тосты)
- `next-themes` (тёмная/светлая тема)
- `lenis` (если ещё нет) для smooth scroll на новых страницах
- Полный набор `@radix-ui/react-*` пакетов из `2x2-My/package.json` (для будущих shadcn-компонентов)
- `class-variance-authority`, `clsx`, `tailwind-merge` (уже могут быть, проверить)
- `lucide-react` (уже есть)
- `dompurify` (для блога в Этапе 6)

Удаляем:
- `next-sanity`, `sanity`, `@sanity/vision`, `@sanity/image-url`, `styled-components` (если от Sanity)

---

## 📋 Задачи по агентам

Каждый агент читает ТОЛЬКО эту свою секцию + общие (выше/ниже) + `CLAUDE.md`, `PHASES.md`, `DECISIONS.md`, свою инструкцию в `.claude/agents/*.md`.

### 1. database-architect

1. Прочитай `2x2-My/supabase/migrations/*.sql` — там 27 таблиц + RLS + триггеры + RPC-функции
2. Скопируй ВСЕ миграции в `2x2-shop/supabase/migrations/` **как есть**, сохраняя нумерацию
3. Добавь миграцию `2026xxxx_portfolio_from_sanity.sql`:
   - Убедись, что таблица `portfolio_items` существует со всеми полями, нужными для переезда с Sanity (title, slug, description, images jsonb, client, industry, year, category_id, related_product_id, published_at)
   - Если в My-миграции она уже есть (D-004), только дополни недостающими полями из `2x2-Yna/sanity/schemas/portfolio.ts`
4. Создай `2x2-shop/supabase/seed.sql` — **скелет** (пустой, но валидный), позже content-manager его наполнит
5. Создай `2x2-shop/supabase/README.md` — инструкция применения миграций через Supabase CLI и через dashboard UI
6. Все решения фиксируй в `agents/handoffs/DECISIONS.md` с префиксом D-051+
7. Отчёт: `agents/handoffs/NNN-from-database-architect-to-orchestrator.md` по шаблону `TEMPLATE.md`

**Важно:** решения D-001…D-007 (pricing_mode, calculator_configs, leads split, portfolio_items, RPC calculate_product_price, get_product_facets, get_dashboard_stats, orders.installation_*) — остаются валидными. Не пересоздавай, используй как есть.

### 2. designer

**В этом этапе ты НЕ рисуешь новый дизайн.** Твоя задача — мост между Yna-визуалом и будущими e-commerce компонентами.

1. Прочитай `2x2-Yna/` — визуальный язык макета: токены, шрифты, анимации, spacing, цвет
2. Создай `2x2-shop/src/styles/tokens.ts` — типизированные TS-токены бренда (цвета, радиусы, тени, spacing), которые используют **те же значения**, что в Yna `globals.css`
3. Создай `2x2-shop/docs/design-system.md` в папке проекта — описание, как строить НОВЫЕ e-commerce компоненты (карточка товара, корзина, чекаут, админка) в визуальном языке Yna: Manrope/Rubik, #FF6B00, fractal noise, framer-motion входы, fluid clamp-типографика, те же тени/радиусы
4. НЕ трогай `src/app/globals.css` кроме добавления переменных, которых не хватает (`--color-brand-dark`, `--color-muted`, `--color-border`, варианты для тёмной темы)
5. Готовые `shadcn/ui` компоненты в Этапе 2-5 будут строиться на этих токенах, не на дефолтных shadcn-переменных

Отчёт: `NNN-from-designer-to-orchestrator.md`. Все решения с D-051+.

### 3. frontend-developer

1. Прочитай отчёт designer'а (последний *from-designer*.md)
2. Скопируй из `2x2-My/src/`:
   - `core/lib/supabase/*` → `2x2-shop/src/lib/supabase/` (client, server, admin-client, types)
   - `store/*.ts` → `2x2-shop/src/store/` (cart, wishlist, ui)
   - `middleware.ts` → `2x2-shop/src/middleware.ts` (auth-проверка `/admin/*`)
   - `shared/providers/*` → `2x2-shop/src/providers/` (SupabaseProvider, ThemeProvider, QueryProvider если есть)
   - `core/types/*.ts` → `2x2-shop/src/types/` (Database, product, order, user)
3. Обнови `2x2-shop/src/app/layout.tsx`:
   - Оберни `<html>` в `<ThemeProvider>` (next-themes)
   - Добавь `<SupabaseProvider>` выше children
   - Добавь `<Toaster />` от sonner
   - Сохрани next/font/google подключение Manrope + Rubik **как в Yna**
4. Обнови `next.config.ts`:
   - `output: "standalone"` (D-044)
   - `images.remotePatterns`: добавь `images.unsplash.com`, `*.supabase.co`
   - Убери Sanity-конфиги если есть
5. Обнови `package.json`:
   - Добавь зависимости (см. раздел «Стек» выше)
   - Удали Sanity-зависимости
   - НЕ запускай `pnpm install` — это сделает tester; просто обнови package.json и package-lock.json будет перегенерирован
6. Удали `sanity/`, `src/app/studio/`, `sanity.config.ts`, `sanity.cli.ts` из 2x2-shop. Портфолио в Yna сейчас рендерится из Sanity-данных — замени источник на заглушку (массив-константа в `src/data/portfolio-stub.ts`), которая имитирует будущую БД. Секцию портфолио на главной НЕ переписывай, только источник данных.
7. Создай `src/lib/data/*.ts` — серверные data-fetchers с паттерном `trySupabase()` (D-013): при ошибке возвращают demo-данные. Это нужно для Этапа 2, но заготовь функции-болванки: `getProducts()`, `getCategories()`, `getPortfolio()`, `getHomeHero()` — все возвращают типизированные пустые массивы.
8. **Главная страница должна выглядеть ИДЕНТИЧНО Yna.** Запусти `pnpm build` в конце (после tester прогонит). Если HeroYna/typewriter/blobs не работают — откатись, значит сломал провайдерами.

Отчёт: `NNN-from-frontend-developer-to-orchestrator.md`. Опиши все скопированные файлы + отклонения.

### 4. backend-developer

1. Скопируй из `2x2-My/src/app/api/`:
   - `/api/health` (D-043) — `/api/health/route.ts`
   - `/api/cdek/*` — клиент + calculate + tariff (понадобится в Этапе 3, но кладём сейчас)
   - `/api/contact/route.ts` — POST для формы обратной связи (заменит EmailJS в будущем)
2. Скопируй `2x2-My/src/core/lib/cdek/*` → `2x2-shop/src/lib/cdek/` — full CDEK client с OAuth, tarifflist, tariff, widget
3. Скопируй `2x2-My/src/core/lib/rate-limit.ts` → `2x2-shop/src/lib/rate-limit.ts` (D-047: in-memory LRU)
4. Скопируй helpers `2x2-My/src/core/lib/auth/*` → `2x2-shop/src/lib/auth/` (getCurrentUser, getUserRole, isAdmin)
5. Создай `.env.example` в корне 2x2-shop с ВСЕМИ переменными:
   ```
   NEXT_PUBLIC_SUPABASE_URL=
   NEXT_PUBLIC_SUPABASE_ANON_KEY=
   SUPABASE_SERVICE_ROLE_KEY=
   NEXT_PUBLIC_SITE_URL=https://2x2hmao.ru
   CDEK_API_URL=https://api.edu.cdek.ru/v2
   CDEK_CLIENT_ID=
   CDEK_CLIENT_SECRET=
   CDEK_FROM_LOCATION_CODE=
   CDEK_PAY_SHOP_LOGIN=
   CDEK_PAY_SECRET_KEY=
   CDEK_PAY_API_URL=
   CDEK_WEBHOOK_ALLOWED_IPS=
   EMAIL_JS_SERVICE_ID=
   EMAIL_JS_TEMPLATE_ID=
   EMAIL_JS_PUBLIC_KEY=
   ```
6. Создай `.env.local` с **моками**: SUPABASE_URL=`http://localhost:54321`, ANON_KEY/service_role = dummy JWT, CDEK — тестовые значения из `cdek-reference.md`
7. НЕ создавай продакшн-эндпоинты товаров/заказов/корзины — это Этап 2-5. Только инфраструктура и health/contact/cdek.

Отчёт: `NNN-from-backend-developer-to-orchestrator.md`.

### 5. content-manager

1. Прочитай `CLAUDE.md` (ниша, услуги, цены, клиенты)
2. Заполни `2x2-shop/supabase/seed.sql`:
   - 5-7 категорий услуг (Визитки / Листовки / Вывески / Световые буквы / Стелы / Баннеры / Оформление)
   - ~30-50 товаров-заглушек с реалистичными ценами из CLAUDE.md
   - 5-8 работ в `portfolio_items` на основе описаний портфолио из CLAUDE.md (ВТБ, ЮКИОР, Брусника, АЗС АртСевер, Pirelli, Автобусы НГ, Я ДОМА Фёдоровский)
   - 3-5 тестовых промокодов (FIRST5 — обязателен, D-033)
3. Создай `2x2-shop/src/data/portfolio-stub.ts` — тот же массив портфолио в виде TS-констант (frontend-developer будет использовать его как источник до подключения Supabase)
4. Создай `2x2-shop/src/content/*.ts` — TS-модули для текстов главной (hero, secondary, services-teasers, trust-text), **НО НЕ МЕНЯЙ** тексты, которые уже в HeroYna — они утверждены клиентом
5. Все тексты — региональный тон «Ханты-Мансийск, ХМАО, Югра» (D-024)

Отчёт: `NNN-from-content-manager-to-orchestrator.md`.

### 6. seo-specialist

1. Создай `2x2-shop/src/app/sitemap.ts` — генерация sitemap.xml (пока только главная и статические)
2. Создай `2x2-shop/src/app/robots.ts` — robots.txt
3. Создай `2x2-shop/src/lib/seo/json-ld.tsx` — компоненты Organization, LocalBusiness, WebSite, BreadcrumbList (D-025). Рендерятся в `<script type="application/ld+json">`
4. Подключи `<OrganizationJsonLd>` и `<WebSiteJsonLd>` в `src/app/layout.tsx` (D-026)
5. Обнови `src/app/layout.tsx` `metadata` object: title, description, openGraph, canonical (через NEXT_PUBLIC_SITE_URL, D-027)
6. Добавь `src/app/manifest.ts` для PWA-манифеста
7. Проверь, что в `<head>` есть все нужные `<meta>` (viewport, theme-color = #FF6B00)

Отчёт: `NNN-from-seo-specialist-to-orchestrator.md`.

### 7. marketer

1. Прочитай `CLAUDE.md` и предыдущие marketer-отчёты из `archive/phase1-initial/`
2. Проверь, что визуал Yna сохранён и не противоречит конверсионным принципам
3. Подготовь `2x2-shop/src/lib/analytics.ts` — пустая `trackEvent(name, props)` функция (D-034), позже подключим Я.Метрику и GA4
4. Опиши в отчёте, какие конверсионные блоки должны появиться в **Этапе 2-6**: trust-bar, sticky mobile bar, CTA-принципы для каталога/карточки, воронка, промокод FIRST5
5. НЕ меняй главную страницу в этом этапе

Отчёт: `NNN-from-marketer-to-orchestrator.md`.

### 8. tester

1. `cd 2x2-shop && pnpm install` — должен пройти
2. `pnpm tsc --noEmit` — **должно быть ноль ошибок** (TypeScript strict)
3. `pnpm lint` — должно пройти
4. `pnpm build` — полный production build должен собраться
5. Открой `pnpm dev` в фоне, проверь `curl http://localhost:3000` — главная отдаётся
6. Smoke-тест: `curl http://localhost:3000/api/health` — 200 или 503 (ожидаемо, Supabase не подключён)
7. Отчёт с точными ошибками, если что-то сломалось. НЕ пиши новые тесты в этом этапе.

Отчёт: `NNN-from-tester-to-orchestrator.md`. Разделы: Build / TS / Lint / Dev / Health / Список P0/P1.

### 9. code-reviewer

1. Проверь код, скопированный из My: ничего не утекло из секретов
2. Проверь `.env.example` — все переменные задокументированы
3. Проверь, что в 2x2-shop нет `any`, `@ts-ignore`, `as any`
4. Проверь, что middleware корректно защищает `/admin/*`
5. Проверь RLS в скопированных миграциях — не отключили ли случайно
6. Если нашёл P0 — зафиксируй в отчёте, **но не чини** (это Этап 1-fix, если будет нужен)

Отчёт: `NNN-from-code-reviewer-to-orchestrator.md` с P0/P1/P2/✅.

### 10. devops-engineer

1. Создай `2x2-shop/Dockerfile` на базе `2x2-My/Dockerfile` (multi-stage, node:22-alpine, standalone, D-040/D-041/D-044)
2. Создай `2x2-shop/docker-compose.yml` для локальной разработки
3. Создай `2x2-shop/nginx.conf` с rate limiting (D-042)
4. Создай `2x2-shop/docs/DEPLOY-GUIDE.md` — **КРИТИЧЕСКИ ВАЖНО ДЛЯ ПОЛЬЗОВАТЕЛЯ**:
   - Как создать проект в Supabase (пошагово, со скриншотами описание)
   - Как применить миграции: вариант A через `supabase db push` (если CLI установлен), вариант B через Supabase Dashboard → SQL Editor (вставить файлы вручную в порядке)
   - Как получить URL, anon key, service_role key из dashboard
   - Как заполнить `.env.production` на VPS
   - Как развернуть через Docker
   - Как получить СДЭК API ключи (prod) — ссылки
   - Как получить CDEK Pay shop_login/secret_key
   - Как настроить домен, SSL через Let's Encrypt, Nginx
5. Создай `2x2-shop/docs/SUPABASE-SETUP.md` — отдельная инструкция именно по Supabase (пользователь просил: «Мне нужен будет код и полные инструкции, что нужно делать в Supabase»)
6. Создай `2x2-shop/.github/workflows/ci.yml` — базовый lint + typecheck + build

Отчёт: `NNN-from-devops-engineer-to-orchestrator.md`. Перечисли все созданные файлы.

---

## 🔒 Общие правила для ВСЕХ агентов

- **НЕ задавай вопросов.** Принимай решения сам, фиксируй в `DECISIONS.md` как D-051+.
- **Папка кода = `/c/Users/pup/Desktop/2x2/2x2-shop`.** Сюда — весь код.
- **Папка документации = `/c/Users/pup/Desktop/WORK/1clin`.** Сюда только md-файлы.
- **Визуал Yna неприкосновенен** (см. раздел выше).
- **Отсутствующие данные мокай реалистичными заглушками.** Без БД — demo fallback (D-013).
- Если баг/блокер — пиши в `USER-ACTIONS.md`, не останавливайся.
- **Headless-режим: всё, что не в файлах, теряется.**

---

## 📤 Что каждый агент должен создать в конце

1. Отчёт по шаблону `agents/handoffs/TEMPLATE.md` в файл:
   `agents/handoffs/NNN-from-<твоё-имя>-to-orchestrator.md`
   где NNN — следующий свободный трёхзначный номер (посмотри в директории)
2. Добавь новые решения в `agents/handoffs/DECISIONS.md` (D-051+)
3. Если нашёл блокеры пользователя → `agents/handoffs/USER-ACTIONS.md`
4. Заверши работу

---

## 🎯 Критерии приёмки Этапа 1

- [ ] `2x2-shop/supabase/migrations/*.sql` — все 27 таблиц + RLS + RPC
- [ ] `2x2-shop/supabase/seed.sql` — категории + ~30-50 товаров + портфолио + промокоды
- [ ] `2x2-shop/src/lib/supabase/*` — client, server, admin
- [ ] `2x2-shop/src/middleware.ts` — auth для `/admin/*`
- [ ] `2x2-shop/src/store/*` — cart, wishlist, ui (Zustand)
- [ ] `2x2-shop/src/providers/*` — SupabaseProvider, ThemeProvider
- [ ] `2x2-shop/src/app/layout.tsx` — подключены провайдеры, Toaster, metadata, JSON-LD
- [ ] `2x2-shop/next.config.ts` — standalone + remotePatterns
- [ ] `2x2-shop/package.json` — обновлён; Sanity удалён
- [ ] `2x2-shop/.env.example` — все переменные
- [ ] `2x2-shop/Dockerfile` + `nginx.conf` + `docker-compose.yml`
- [ ] `2x2-shop/docs/DEPLOY-GUIDE.md` — пошаговая инструкция
- [ ] `2x2-shop/docs/SUPABASE-SETUP.md` — инструкция Supabase для пользователя
- [ ] `pnpm install` — ок
- [ ] `pnpm tsc --noEmit` — 0 ошибок
- [ ] `pnpm lint` — ок
- [ ] `pnpm build` — ок
- [ ] `pnpm dev` — главная Yna открывается ВИЗУАЛЬНО ИДЕНТИЧНО оригиналу
- [ ] `/api/health` — отвечает
- [ ] Sanity-роут `/studio` — удалён
- [ ] В `DECISIONS.md` появились D-051+ для новых решений

---

## ⏭️ Что будет в Этапе 2

Каталог, карточка товара, калькулятор, страницы `/catalog` и `/product/[slug]`. Пользователь запустит `./run-agents.sh` ещё раз после переписывания этого файла под Этап 2.
