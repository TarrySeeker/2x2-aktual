# План выполнения цепочки

**Timestamp:** 20260416-163917

## Задача пользователя

ФИНАЛЬНАЯ цепочка проекта «2х2»: Этап 10 (Промокоды + Отзывы в админке) + Этап 11 (Подготовка к деплою) + P2 фиксы из этапа 08+09.

Baseline: commit `cee07db` (typecheck 0 errors, 236 tests passed, build green, lint 0 errors).

## Декомпозиция

### Часть A: P2 фиксы из 08+09
1. **P2-001** — Settings доступен менеджерам в AdminSidebar (`roles: ["owner"]` → `["owner", "manager"]`)
2. **P2-002** — VALID_TRANSITIONS вынести в `features/admin/constants/order-workflow.ts` (из 3 файлов в 1, без `import "server-only"`)
3. **P2-003** — Race condition в updateOrderStatus: оптимистичная блокировка `.eq("status", currentStatus)` + ошибка при 0 обновлённых строк

### Часть B: Этап 10 — Промокоды и Отзывы

#### B1. Промокоды (backend)
4. API `features/admin/api/promos.ts` (server-only): getPromoCodes, createPromoCode, updatePromoCode, deletePromoCode, checkCodeUniqueness
5. Actions `features/admin/actions/promos.ts` ("use server"): обёртки с requireAdmin() + Zod
6. Schemas `features/admin/schemas/promo.ts`: promoSchema, promoFilterSchema

#### B2. Отзывы (backend)
7. API `features/admin/api/reviews.ts` (server-only): getAdminReviews (JOIN products для name/image), approveReview, rejectReview, bulkApprove, replyToReview, deleteReview, getReviewsStats, getPendingReviewsCount
8. Actions `features/admin/actions/reviews.ts` ("use server"): обёртки с requireAdmin() + Zod
9. Schemas `features/admin/schemas/review.ts`: reviewReplySchema, bulkApproveSchema

#### B3. Промокоды (UI)
10. Страница `app/admin/promos/page.tsx` — TanStack Table: код (моноширинный, copy-click), тип, значение, мин. сумма, использований, период, статус, действия
11. PromoDialog: создание/редактирование, кнопка генерации кода, radio тип, DatePicker период, debounced проверка уникальности
12. Фильтр по статусу (все / активные / неактивные / истёкшие)

#### B4. Отзывы (UI)
13. Страница `app/admin/reviews/page.tsx` с табами (pending/approved/rejected)
14. Статистика сверху: общее кол-во, средний рейтинг, распределение по звёздам (Recharts мини бар-чарт), pending count
15. ReviewDetailDialog: полный текст, фото, плюсы/минусы, товар, textarea ответа админа, кнопки модерации
16. Быстрая модерация: кнопки в строке таблицы + массовое одобрение (чекбоксы + кнопка)

#### B5. Sidebar
17. Добавить "Промокоды" (icon: Ticket) и "Отзывы" (icon: MessageSquare) в AdminSidebar + badge pending count

### Часть C: Этап 11 — Подготовка к деплою
18. `Dockerfile` — multi-stage (deps → builder → runner), node:20-alpine, standalone, user nextjs (не root)
19. `.dockerignore` — node_modules, .next, .git, *.md, .env*
20. `docker-compose.yml` — service shop, restart always, port 3000, env_file .env.production, healthcheck
21. `.env.example` — шаблон ВСЕХ env-переменных из кода с комментариями (без реальных ключей!)
22. `nginx/shop.conf` — reverse proxy localhost:3000, SSL placeholder, /_next/static cache, client_max_body_size 10M
23. `.github/workflows/deploy.yml` — GitHub Actions: checkout → SSH deploy → docker compose up
24. `next.config.ts` — `output: "standalone"`, проверить `images.remotePatterns` для `*.supabase.co`

### Часть D: Тестирование и ревью
25. typecheck/test/build/lint — все green
26. Новые тесты: promo-schema, review-schema, promo-code-generator
27. Проверить P2 фиксы: VALID_TRANSITIONS в одном файле, Settings доступен manager
28. Проверить .env.example содержит ВСЕ env-переменные, Dockerfile user nextjs
29. Code review: auth 100%, Zod 100%, server-only, bulk SQL injection, promo uniqueness race-safe, XSS admin_reply, Dockerfile not root, .env.example 0 secrets, type safety 0 `as any`

## Цепочка агентов

| # | Агент | Подзадача | Ожидаемый результат |
|---|-------|-----------|---------------------|
| 1 | **backend-developer** | Часть A (P2 fixes) + B1-B2 (API/actions/schemas промокодов и отзывов) + Часть C (deployment files) + next.config.ts | 3 P2 fix, 6 новых файлов features/admin/{api,actions,schemas}, 6 deployment-файлов, next.config.ts |
| 2 | **frontend-developer** | Часть B3-B5: UI промокодов + UI отзывов (с Recharts) + Sidebar обновление | 2 страницы admin (promos, reviews), ~8 UI-компонентов, sidebar badge |
| 3 | **tester** | Часть D (25-28): все проверки + новые тесты + валидация deployment files | 0 errors, >=250 tests, build green, .env.example полный, Dockerfile корректный |
| 4 | **code-reviewer** | Часть D (29): финальное security + quality review всего этапа 10+11 | Вердикт GREEN/YELLOW/RED + P2/P3 backlog |

## Риски / зависимости

- **Зависимость UI от API:** Frontend-developer не может импортировать API-функции и schemas, пока backend-developer их не создаст. Backend идёт строго первым.
- **Пакеты уже установлены:** @tanstack/react-table, recharts, lucide-react, react-hook-form, zod, sonner — всё в package.json. Новых зависимостей не требуется.
- **Таблицы БД существуют:** `promo_codes` и `reviews` уже созданы в миграциях. Новых миграций не нужно.
- **Реальный деплой невозможен:** Нет домена, VPS, prod-ключей. Создаём ТОЛЬКО конфигурационные файлы.
- **Sandbox ограничения:** Агенты могут не иметь доступа к `cd c:/Users/pup/Desktop/2x2/2x2-shop`. Все пути файлов должны быть абсолютными.
- **VALID_TRANSITIONS shared:** Файл `features/admin/constants/order-workflow.ts` должен быть БЕЗ `import "server-only"`, т.к. импортируется и клиентским компонентом (OrderDetailClient), и тестами.
