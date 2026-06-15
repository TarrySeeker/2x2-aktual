# Задача: Этап 10+11 — Промокоды/Отзывы + Подготовка к деплою

_Создано 2026-04-16 после закрытия Этапа 08+09 (🟢 GREEN → commit `cee07db`)._

## Общий контекст

Проект: интернет-магазин «2х2» (рекламная компания, Ханты-Мансийск).
Код: `c:/Users/pup/Desktop/2x2/2x2-shop` (Next.js 15, React 19, TypeScript strict, Tailwind v4, shadcn/ui).
Документация: `c:/Users/pup/Desktop/WORK/1clin/` (CLAUDE.md, 10-admin-promos-reviews.md, 11-deployment.md).

**Это ФИНАЛЬНАЯ цепочка проекта.** Все предыдущие этапы (1–2, 3.1–3.4, 06+07, 08+09) завершены и запушены.

---

## Baseline (commit `cee07db`)

```
pnpm typecheck → 0 errors ✅
pnpm test → 236 passed ✅
pnpm build → green ✅
pnpm lint → 0 errors ✅
```

---

## Scope

### Часть A: P2 фиксы из 08+09

**P2-001:** `features/admin/components/AdminSidebar.tsx` — Settings скрыт от менеджеров.
Fix: заменить `roles: ["owner"]` на `roles: ["owner", "manager"]` для пункта "Настройки".

**P2-002:** `VALID_TRANSITIONS` дублирован в 3 местах (`features/admin/api/orders.ts`, `features/admin/components/OrderDetailClient.tsx`, `tests/unit/order-workflow.test.ts`).
Fix: вынести в `features/admin/constants/order-workflow.ts` (без `import "server-only"`) и импортировать.

**P2-003:** Race condition в `updateOrderStatus` (`features/admin/api/orders.ts`).
Fix: добавить `.eq("status", currentStatus)` в UPDATE-запрос (оптимистичная блокировка). Если 0 строк обновлено → вернуть ошибку "Статус изменён другим пользователем".

### Часть B: Этап 10 — Промокоды и Отзывы

#### B1. Промокоды (`app/admin/promos/page.tsx`)

**Серверная часть:**
- `features/admin/api/promos.ts` (server-only): getPromoCodes, createPromoCode, updatePromoCode, deletePromoCode, checkCodeUniqueness
- `features/admin/actions/promos.ts` ("use server"): обёртки с `requireAdmin()` + Zod
- `features/admin/schemas/promo.ts`: promoSchema, promoFilterSchema

**UI:**
- Таблица (TanStack Table): код (моноширинный, копирование по клику), тип (фиксированная/процент), значение, мин. сумма, использований (used/max), период, статус, действия
- Фильтр по статусу: все / активные / неактивные / истёкшие
- Dialog создания/редактирования:
  - Код + кнопка "Сгенерировать случайный" (без похожих символов: `ABCDEFGHJKLMNPQRSTUVWXYZ23456789`)
  - Тип: фиксированная сумма / процент (radio)
  - Значение, макс. скидка (для %), мин. сумма заказа
  - Макс. использований (0 = безлимит)
  - Период: дата начала — дата окончания
  - Активен (switch)
  - Валидация: процент 1-100, уникальность кода (debounced проверка при вводе), дата окончания > начала

#### B2. Отзывы (`app/admin/reviews/page.tsx`)

**Серверная часть:**
- `features/admin/api/reviews.ts` (server-only): getAdminReviews (JOIN products для name/image), approveReview, rejectReview, bulkApprove, replyToReview, deleteReview, getReviewsStats, getPendingReviewsCount
- `features/admin/actions/reviews.ts` ("use server"): обёртки с `requireAdmin()` + Zod
- `features/admin/schemas/review.ts`: reviewReplySchema, bulkApproveSchema

**UI:**
- Статистика сверху: общее кол-во, средний рейтинг, распределение по звёздам (мини бар-чарт Recharts), на модерации (число)
- Табы: На модерации (badge) / Одобренные / Отклонённые
- Таблица: рейтинг (звёзды), автор, товар (название+фото), текст (обрезанный), дата, действия (одобрить/отклонить/ответить/удалить)
- Быстрая модерация: кнопки одобрить/отклонить прямо в строке таблицы
- Массовое одобрение: чекбоксы + кнопка
- DetailDialog: полный текст, фото, плюсы/минусы, товар, ответ админа (textarea), кнопки модерации

#### B3. Sidebar
- Добавить "Промокоды" (icon: Ticket) и "Отзывы" (icon: MessageSquare) в AdminSidebar
- Отзывы: badge с pending count

### Часть C: Этап 11 — Подготовка к деплою

> **ВАЖНО:** Реальный деплой невозможен — нет домена, prod-ключей, VPS. Создаём ТОЛЬКО файлы конфигурации.

**Файлы для создания:**
- `Dockerfile` — multi-stage (deps → builder → runner), node:20-alpine, standalone mode, user nextjs (не root)
- `.dockerignore` — node_modules, .next, .git, *.md, .env*
- `docker-compose.yml` — service shop, restart always, port 3000, env_file .env.production, healthcheck
- `.env.example` — шаблон ВСЕХ env-переменных из кода с комментариями (без реальных ключей!)
- `nginx/shop.conf` — reverse proxy localhost:3000, SSL placeholder, /_next/static cache, client_max_body_size 10M
- `.github/workflows/deploy.yml` — GitHub Actions: checkout → SSH deploy → docker compose up

**next.config.ts:**
- Добавить `output: "standalone"` если ещё нет
- Проверить `images.remotePatterns` для `*.supabase.co`

---

## Существующая инфраструктура (ИСПОЛЬЗОВАТЬ, НЕ МЕНЯТЬ)

- `middleware.ts` + `lib/supabase/middleware.ts` — auth + role check
- `store/cart.ts` — Zustand store
- `lib/cdek/*`, `lib/cdek-pay/*` — СДЭК/CDEK Pay
- `app/api/orders/route.ts` — POST создания заказа (витрина)
- Все компоненты в `components/shop/` — витрина
- `features/auth/api.ts` — `requireAdmin`, `requireContentAccess`
- `features/admin/api/*` — существующие server-only API (dashboard, products, categories, orders, customers, blog, banners, pages, menu, seo, settings)
- `features/admin/actions/*` — существующие server actions
- `features/admin/components/*` — AdminTable, AdminSearch, AdminPageHeader, ConfirmDialog, StatusBadge, StatCard, RichTextEditor, ImageUploader, SerpPreview, AdminSidebar

### Таблицы БД (уже существуют)
- `promo_codes` — type, value, min_order_amount, max_uses, used_count, valid_from, valid_to, is_active, applies_to_*
- `reviews` — product_id, rating, text, pros, cons, photos (text[]), status (pending/approved/rejected), admin_reply, admin_reply_at, customer_name, customer_email

### Установленные пакеты
@tanstack/react-table, recharts, @tiptap/*, @dnd-kit/*, react-dropzone, react-hook-form, @hookform/resolvers, zod, framer-motion, lucide-react, sonner

---

## Цепочка агентов

```
orchestrator → backend-developer → frontend-developer → tester → code-reviewer
```

### backend-developer
1. P2 фиксы (A: P2-001, P2-002, P2-003)
2. API + actions + schemas для промокодов (`features/admin/api/promos.ts`, `features/admin/actions/promos.ts`, `features/admin/schemas/promo.ts`)
3. API + actions + schemas для отзывов (`features/admin/api/reviews.ts`, `features/admin/actions/reviews.ts`, `features/admin/schemas/review.ts`)
4. Файлы деплоя: Dockerfile, .dockerignore, docker-compose.yml, .env.example, nginx/shop.conf, .github/workflows/deploy.yml
5. next.config.ts: `output: "standalone"`, `images.remotePatterns`

### frontend-developer
1. UI промокодов: страница + PromoDialog + PromoCodeGenerator
2. UI отзывов: страница + ReviewDetailDialog + статистика (Recharts)
3. Sidebar: добавить Promos + Reviews пункты с badge

### tester
1. `pnpm typecheck` → 0 errors
2. `pnpm test` → ≥250 (baseline 236 + новые)
3. `pnpm build` → green
4. `pnpm lint` → 0 errors
5. Новые тесты: promo-schema.test.ts, review-schema.test.ts, promo-code-generator.test.ts
6. Проверить P2 фиксы: VALID_TRANSITIONS в одном файле, Settings доступен manager
7. Проверить .env.example содержит ВСЕ env-переменные из кода
8. Проверить Dockerfile: user nextjs (не root), standalone mode

### code-reviewer
1. P2 фиксы из 08+09: все 3 закрыты?
2. Auth: `requireAdmin()` в 100% новых actions
3. Zod: валидация в 100% мутаций
4. `server-only` в новых API файлах
5. Bulk operations: SQL injection невозможен (параметризация)
6. Promo: уникальность кода — race-safe (UNIQUE constraint в БД)
7. Review moderation: нет XSS через admin_reply (Supabase параметризация)
8. Dockerfile: не root, no secrets в image
9. .env.example: 0 реальных ключей
10. Type safety: 0 `as any`, 0 `as never`

---

## Definition of Done

### Must (блокирующие)
- [ ] typecheck: 0 errors
- [ ] test: ≥250 passed
- [ ] build: green
- [ ] lint: 0 errors
- [ ] `requireAdmin()` в 100% новых server actions
- [ ] Zod в 100% мутаций
- [ ] `import "server-only"` в новых API файлах
- [ ] P2-001 fix: Settings доступен менеджерам
- [ ] P2-002 fix: VALID_TRANSITIONS в одном месте
- [ ] P2-003 fix: оптимистичная блокировка в updateOrderStatus
- [ ] Промокоды: CRUD, фильтры, генерация кода, валидация
- [ ] Отзывы: модерация (одобрить/отклонить), быстрая + массовая, ответ админа
- [ ] Отзывы: статистика и распределение рейтинга
- [ ] Sidebar: Promos + Reviews пункты
- [ ] Dockerfile собирается без ошибок
- [ ] .env.example содержит все переменные, 0 реальных ключей

### Should (желательно)
- [ ] Review detail dialog с фото
- [ ] Копирование промокода по клику
- [ ] docker-compose с healthcheck
- [ ] nginx конфиг с SSL placeholder
- [ ] CI/CD workflow

---

## Scope: что НЕ делаем
- Реальный деплой на VPS (нет credentials)
- Email/SMS уведомления
- Печать накладной СДЭК
- Управление пользователями
- `applies_to_*` фильтрация промокодов по категориям/товарам (отложено, поля в БД есть)

---

## Обязательное чтение для каждого агента

1. `/c/Users/pup/Desktop/WORK/1clin/CLAUDE.md` — клиент, стек, стандарты
2. `/c/Users/pup/Desktop/WORK/1clin/agents/<role>.md` — своя роль
3. `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/CHAIN-PLAN.md` — план от orchestrator
4. Handoff от предыдущего агента в цепочке
5. `/c/Users/pup/Desktop/WORK/1clin/agents/tasks/CHAIN-INPUT.md` — этот файл
6. `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/chain-20260416-151753-4-from-code-reviewer.md` — P2 из 08+09
