# Отчёт о передаче работ

**От агента:** `orchestrator`
**Кому:** `database-architect`
**Дата:** 2026-04-15
**Этап проекта:** Фаза 1 — Фундамент (шаг 1 из 4): перенос схемы БД и типов из `2x2-My` в `2x2-shop`

---

## 1. Что сделано

- Orchestrator составил план цепочки, см. `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/CHAIN-PLAN.md`.
- Определён порядок агентов: **database-architect → backend-developer → frontend-developer → tester** (см. `chain-20260415-203359-order.txt`).
- Зафиксированы рабочая папка `/c/Users/pup/Desktop/2x2/2x2-shop` (клон Yna, без `src/`, с `app/` в корне), источник `/c/Users/pup/Desktop/2x2/2x2-My` (только для чтения) и эталон визуала `/c/Users/pup/Desktop/2x2/2x2-Yna` (только для чтения).
- Общая цель Фазы 1 — фундамент, при котором визуал Yna не меняется, а функциональные слои из My переносятся поверх.

## 2. Артефакты (созданные/изменённые файлы)

| Файл | Что в нём |
|------|-----------|
| `agents/handoffs/CHAIN-PLAN.md` | Полный план цепочки с декомпозицией, таблицей агентов и рисками |
| `agents/handoffs/chain-20260415-203359-order.txt` | Порядок агентов построчно (для run-agents.sh) |
| `agents/handoffs/chain-20260415-203359-from-orchestrator.md` | Этот handoff |

## 3. Ключевые решения

- **Решение:** не звать `designer` в Фазе 1.
  **Почему:** Yna — утверждённый эталон визуала. В Фазе 1 визуал не меняется (кроме одной кнопки ThemeToggle, которую ставит frontend-developer).
- **Решение:** не звать `code-reviewer` и `devops-engineer` в этой цепочке.
  **Почему:** CHAIN-INPUT.md явно просит 3–4 шага (database → backend → frontend → tester). Ревью и деплой откладываются до Фазы 5.
- **Решение:** path alias `@/*` → `./*` (а не `./src/*`).
  **Почему:** в `2x2-shop` плоская структура без `src/` (унаследована от Yna), менять её = ломать существующие импорты в Yna-компонентах.
- **Решение:** Sanity и Supabase сосуществуют на Фазе 1.
  **Почему:** Yna использует Sanity для портфолио и FAQ, эти страницы должны продолжать работать. Supabase добавляется рядом, не вместо. Унификация отложена на Фазу 2+.

## 4. Проблемы и риски

- ⚠️ **Версии Next 16.2.3 / React 19.2.4 в Yna.** Radix UI и shadcn/ui из My могут дать peer-dep warnings на install. Решение — overrides в `package.json`, но не откатывать версии Next/React.
- ⚠️ **Middleware matcher.** В My он покрывает все маршруты кроме статики, в Yna есть `/studio/[[...index]]` (Sanity Studio). Middleware не должен ломать Studio — проверит backend-developer.
- ⚠️ **Header Yna может быть server component.** Если так — кнопку `ThemeToggle` нельзя вставить напрямую, нужен client-wrapper или `dynamic({ ssr: false })`. Решит frontend-developer.
- ⚠️ **`pnpm dev` запрещён** — виснет в headless-режиме. Вся валидация только через `pnpm build`.

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

На этой фазе ничего дополнительно не требуется — все отсутствующие данные (реальный Supabase-проект, СДЭК-ключи, CDEK Pay, домен) замокаются в `.env.local.example` плейсхолдерами. Существующий список блокеров см. `agents/handoffs/USER-ACTIONS.md` (P0 #1–#8).

## 6. Задачи для следующего агента (database-architect)

**Цель:** перенести схему БД и типы из `2x2-My` в `2x2-shop`, не внося изменений в SQL. Подготовить карту БД, которую backend-developer использует для подключения Supabase-клиентов.

### Подзадачи

1. **Прочитать исходную схему.**
   - Открыть `/c/Users/pup/Desktop/2x2/2x2-My/supabase/schema.sql` — 27 таблиц с RLS.
   - Открыть `/c/Users/pup/Desktop/2x2/2x2-My/supabase/seed.sql` — seed-данные.
   - Пробежаться по `/c/Users/pup/Desktop/2x2/2x2-My/supabase/migrations/` — отдельные миграции.
   - Открыть `/c/Users/pup/Desktop/2x2/2x2-My/src/core/types/database.ts` — TypeScript-типы таблиц.
   - Открыть `/c/Users/pup/Desktop/2x2/2x2-My/src/core/types/index.ts` — DTO (Product, Order, Category, Review, Lead и т.д.).

2. **Скопировать SQL без изменений.**
   - `2x2-My/supabase/schema.sql` → `2x2-shop/supabase/schema.sql`
   - `2x2-My/supabase/seed.sql` → `2x2-shop/supabase/seed.sql`
   - `2x2-My/supabase/migrations/*` → `2x2-shop/supabase/migrations/*` (вся папка, все файлы)
   - Если в `2x2-My/supabase/` есть `config.toml`, `.gitignore`, `README.md` — скопировать тоже.

3. **Перенести типы БД.**
   - `2x2-My/src/core/types/database.ts` → `2x2-shop/lib/types/database.ts`.
   - `2x2-My/src/core/types/index.ts` → `2x2-shop/lib/types/index.ts`.
   - Если есть другие файлы в `2x2-My/src/core/types/` — перенести и их (кроме очевидно не-БД-шных).
   - **Импорты внутри этих файлов:** если встречается `@/core/types/...` или `@/core/lib/...` — заменить на относительные пути (`./database`, `./index`) или оставить `@/lib/types/...` в расчёте на то, что backend-developer настроит path alias `@/*` → `./*` в следующем шаге. Выбрать второй вариант (meaning использовать `@/lib/types/*`) — он стабильнее при расширении.
   - Если в `database.ts` есть импорты из `@supabase/supabase-js` (тип `Database` как generic) — оставить как есть.

4. **Проверить, что в `lib/types/` сложились два файла без ошибок в изоляции.**
   - Не запускать `pnpm tsc` целиком на этом шаге (tsconfig пока не настроен под path alias — это сделает backend-developer).
   - Достаточно визуально убедиться: все экспорты, которые были в оригинале (`Database`, `Json`, `Tables<T>`, DTO-типы), присутствуют в скопированных файлах.

5. **НЕ создавать** новых миграций, НЕ модифицировать SQL, НЕ трогать RLS-политики — это готовая продакшн-схема, любое изменение требует отдельной задачи.

6. **НЕ запускать** `supabase db push`, `supabase start`, `psql` — Supabase-проекта пока нет.

### Критерии приёмки шага 1

- [ ] `2x2-shop/supabase/schema.sql` существует и идентичен `2x2-My/supabase/schema.sql` (побайтно или без diff).
- [ ] `2x2-shop/supabase/seed.sql` существует и идентичен `2x2-My/supabase/seed.sql`.
- [ ] `2x2-shop/supabase/migrations/` — все файлы из `2x2-My/supabase/migrations/` скопированы.
- [ ] `2x2-shop/lib/types/database.ts` существует, содержит тип `Database` и все табличные типы из оригинала.
- [ ] `2x2-shop/lib/types/index.ts` существует, содержит DTO-типы.
- [ ] Ни один файл в `2x2-My/supabase/` и `2x2-My/src/core/types/` не изменён (read-only источник).
- [ ] Handoff-отчёт для backend-developer создан по шаблону `TEMPLATE.md`.

### Что должно быть в handoff-отчёте для backend-developer

- Список ключевых таблиц БД (минимум: `products`, `categories`, `orders`, `order_items`, `customers`, `leads`, `calculator_requests`, `reviews`, `promo_codes`, `portfolio_items`, `blog_posts`, `settings`, + auth/admin-связанные).
- Ключевые ENUM'ы (`order_status`, `lead_status`, `role`, `pricing_mode` и т.п.) — списком.
- Ключевые RLS-политики (какие роли что читают/пишут) — кратко.
- Какие таблицы понадобятся в Фазе 2 (каталог), Фазе 3 (чекаут/СДЭК/CDEK Pay), Фазе 4 (админка), Фазе 5 (деплой).
- Имена DTO-типов из `lib/types/index.ts` (Product, Category, Order, OrderItem, Customer, Lead, CalculatorRequest, Review, PromoCode, PortfolioItem, BlogPost, Settings — сверить с реальным содержимым).
- Любые странности, которые стоит учесть backend-developer'у (например, если в `database.ts` есть импорт, который не резолвится без backend-developer'ского tsconfig).

### Формат имени handoff-файла

`agents/handoffs/chain-20260415-203359-from-database-architect.md`

## 7. Контекст для следующего агента (database-architect)

Обязательно прочитать перед стартом:

- `/c/Users/pup/Desktop/WORK/1clin/CLAUDE.md` — общий брифинг проекта «2х2»
- `/c/Users/pup/Desktop/WORK/1clin/agents/tasks/CHAIN-INPUT.md` — полное ТЗ Фазы 1 (там же подробные требования Шагов 1–4)
- `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/CHAIN-PLAN.md` — план цепочки
- `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/TEMPLATE.md` — шаблон handoff'а
- `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/USER-ACTIONS.md` — известные блокеры (чтобы не создавать дубликаты)
- `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/DECISIONS.md` — ранее принятые решения
- `/c/Users/pup/Desktop/WORK/1clin/.claude/agents/database-architect.md` — твоя роль

Исходники, которые нужно прочитать (только чтение!):

- `/c/Users/pup/Desktop/2x2/2x2-My/supabase/schema.sql`
- `/c/Users/pup/Desktop/2x2/2x2-My/supabase/seed.sql`
- `/c/Users/pup/Desktop/2x2/2x2-My/supabase/migrations/*`
- `/c/Users/pup/Desktop/2x2/2x2-My/src/core/types/database.ts`
- `/c/Users/pup/Desktop/2x2/2x2-My/src/core/types/index.ts`

Цель записи — `/c/Users/pup/Desktop/2x2/2x2-shop/`.

## 8. Как продолжить (инструкция для пользователя)

> Запусти `./run-agents.sh` из `/c/Users/pup/Desktop/WORK/1clin` — скрипт сам прочитает `chain-20260415-203359-order.txt` и вызовет агентов по цепочке. Первым запустится `database-architect` с этим handoff'ом.
