# План работы по этапам — проект «2х2»

**Принцип:** макет Yna — база (визуал утверждён клиентом). В него интегрируем функционал из 2x2-My.
**Папка кода:** `/c/Users/pup/Desktop/2x2/2x2-shop` (клон Yna, в неё пишут все агенты).
**Папка референса My:** `/c/Users/pup/Desktop/2x2/2x2-My` (read-only, берём оттуда миграции/API/логику).
**Папка референса Yna:** `/c/Users/pup/Desktop/2x2/2x2-Yna` (read-only, эталон визуала).

---

## Этап 1 — Фундамент (ТЕКУЩИЙ)

**Цель:** полностью подготовленная платформа поверх Yna без ломки визуала. Ни одной новой публичной страницы, только инфраструктура.

**Что делается:**
- БД: полная схема Supabase (27 таблиц из My), миграции в `2x2-shop/supabase/migrations/`, RLS, триггеры, seed-скелет
- Интеграция: перенос `lib/supabase`, `store/*` (Zustand), `middleware.ts` (auth), провайдеров, типов
- Yna-макет остаётся визуально неизменным: главная, Header, Footer, HeroYna, секции — все работают как были
- Конфиги: `next.config.ts` (remotePatterns для Unsplash), `.env.example`, `package.json` с нужными зависимостями из My
- Sanity удаляется (схема portfolio переезжает в Supabase-таблицу `portfolio_items`)
- Подготовлены типы и server-side helpers для будущих страниц каталога/корзины/админки

**Агенты:** database-architect → designer (только токены/мост) → frontend-developer → backend-developer → content-manager (seed-данные) → seo-specialist → marketer (review) → tester → code-reviewer → devops-engineer

**Выход этапа:** `pnpm dev` в 2x2-shop открывает Yna 1:1, но с подключённым Supabase-клиентом, готовыми store и middleware. В БД — пустая, но корректная схема.

---

## Этап 2 — Каталог и карточка товара

**Цель:** рабочий каталог с фильтрами, калькулятором и карточкой товара в стиле Yna.

**Что делается:**
- `/catalog` — страница каталога с фасетными фильтрами, калькулятором в карточке товара-превью
- `/product/[slug]` — карточка товара с 3-режимным CTA (fixed / calculator / quote) согласно D-010
- Калькулятор стоимости как форма с параметрами
- Seed-данные: ~50 позиций по категориям (визитки, листовки, вывески, световые буквы, баннеры, стелы)
- Интеграция с Unsplash для фото товаров

**Агенты:** database-architect (seed) → designer (адаптация каталожных компонентов Yna-стилю) → frontend-developer → backend-developer (API calculate, API products) → content-manager → seo-specialist → tester → code-reviewer

---

## Этап 3 — Корзина, чекаут, СДЭК

**Цель:** рабочая e-commerce цепочка от «в корзину» до создания заказа.

**Что делается:**
- `/cart` — slide-over и полноэкранная корзина
- `/checkout` — 4-шаговый stepper (Данные → Доставка → Оплата → Подтверждение) согласно D-011
- Zustand cart store + persist
- Интеграция СДЭК API v2: расчёт доставки, widget для выбора ПВЗ, создание заказа (**реально**, тестовая среда)
- CDEK Pay: интерфейс и server actions с моками (пользователь позже подключит ключи)
- Формы «купить в 1 клик» и «заказать расчёт» как модалки с записью в `leads`/`calculation_requests`

**Агенты:** backend-developer → frontend-developer → content-manager → tester → code-reviewer

---

## Этап 4 — Админка: ядро и каталог

**Цель:** полнофункциональная админка с auth, dashboard и CRUD товаров/категорий.

**Что делается:**
- `/admin/login` — Supabase Auth
- `/admin/dashboard` — метрики через `get_dashboard_stats()`
- `/admin/products`, `/admin/categories` — полный CRUD (создание, редактирование, удаление, загрузка изображений в Supabase Storage)
- Роли: owner / manager / content (из CLAUDE.md)
- Middleware-защита `/admin/*`

**Агенты:** database-architect (проверка RLS) → designer (админ-компоненты) → frontend-developer → backend-developer (REST `/api/admin/*`) → tester → code-reviewer

---

## Этап 5 — Админка: операции

**Цель:** заказы, клиенты, заявки, отзывы, промокоды.

**Что делается:**
- `/admin/orders` — список/деталь/смена статусов, привязка СДЭК-трека
- `/admin/customers` — база клиентов
- `/admin/leads`, `/admin/calculation-requests` — заявки на расчёт и «1 клик»
- `/admin/reviews`, `/admin/promos`
- Аудит-лог действий

**Агенты:** frontend-developer → backend-developer → tester → code-reviewer

---

## Этап 6 — Контент, SEO, маркетинг

**Цель:** блог, портфолио, статические страницы, SEO-инфраструктура, маркетинговые фишки.

**Что делается:**
- `/blog` и `/blog/[slug]` — статьи с TipTap-рендером
- `/portfolio` — страница портфолио с фильтрацией, Lightbox-просмотр (D-012)
- Статические страницы: `/about`, `/delivery`, `/contacts`, `/privacy`, `/terms`
- SEO: `sitemap.ts`, `robots.ts`, JSON-LD компоненты (D-025), Open Graph, мета-теги
- Маркетинг: Trust-bar с логотипами (D-031), sticky mobile bar (D-032), промокод FIRST5 (D-033), analytics-обёртка (D-034)
- Admin CRUD для блога и портфолио

**Агенты:** database-architect (seed blog/portfolio) → designer → frontend-developer → backend-developer → content-manager → seo-specialist → marketer → tester → code-reviewer

---

## Этап 7 — QA, производительность, деплой

**Цель:** полный прогон тестов, Lighthouse, security review, готовые инструкции для деплоя на VPS и подключения Supabase.

**Что делается:**
- E2E тесты Playwright для критических флоу (главная → каталог → карточка → корзина → чекаут)
- Unit-тесты Vitest для калькулятора и server actions
- Lighthouse прогон: LCP ≤ 2.5s, INP ≤ 200ms, CLS ≤ 0.1, Perf ≥ 90
- Security audit: RLS, валидация, rate limiting, CSP headers
- **DEPLOY-GUIDE.md** — пошаговая инструкция пользователю:
  - Как создать проект в Supabase (шаги в UI)
  - Какие миграции применить (скрипт `supabase db push` или ручной импорт)
  - Как заполнить `.env.production`
  - Как развернуть на Timeweb VPS (Docker / PM2)
  - Как настроить Nginx, SSL, домен
  - Как подключить CDEK Pay и СДЭК prod-ключи

**Агенты:** tester → code-reviewer → devops-engineer

---

## Как запускать этапы

Каждый этап = отдельный прогон `./run-agents.sh` с собственным фрешем контекста и собственным `000-initial-brief.md`.

Перед запуском следующего этапа:
1. Клод в VS Code переписывает `agents/handoffs/000-initial-brief.md` под новый этап
2. Архивирует handoffs предыдущего этапа в `agents/handoffs/archive/phase-N/`
3. Пользователь запускает `./run-agents.sh`

---

## Решения, переносимые из старого прогона (My)

Следующие решения из `DECISIONS.md` остаются валидными и должны применяться:
- **БД:** D-001…D-007 (pricing_mode, calculator_configs, leads split, portfolio_items, RPC-функции)
- **Backend:** D-016…D-020 (audit log, CDEK tarifflist, CDEK Pay signature, demo fallback, REST admin)
- **Контент:** D-021, D-023, D-024 (TS-модули до переезда в БД, DOMPurify, региональный тон)
- **SEO:** D-025…D-028 (JSON-LD компоненты, canonical, FAQJsonLd)
- **Маркетинг:** D-029…D-034 (УТП, 3 CTA, trust-bar, sticky bar, FIRST5, trackEvent)
- **Тесты:** D-035…D-037
- **DevOps:** D-040…D-044
- **Безопасность:** D-047…D-049

Решения **D-008, D-009, D-013, D-014, D-022, D-045, D-046, D-050** — УСТАРЕЛИ (относились к My-визуалу или Tailwind v4 beta). В 2x2-shop используется Yna-стек: Tailwind 4 stable, Manrope + Rubik, #FF6B00, Framer Motion. Новые решения добавлять с префиксом D-051+ и пометкой «(phase N)».
