# Отчёт о передаче работ

**От агента:** `orchestrator`
**Кому:** `backend-developer`
**Дата:** 2026-04-16
**Этап проекта:** `10-admin-promos-reviews` + `11-deployment` + P2 fixes

---

## 1. Что сделано

- Orchestrator составил план, см. `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/CHAIN-PLAN.md`
- Проанализирован CHAIN-INPUT: 3 части (P2 fixes + Этап 10 Промокоды/Отзывы + Этап 11 Деплой-файлы)
- Определена цепочка: backend-developer → frontend-developer → tester → code-reviewer
- Baseline: commit `cee07db` (typecheck 0, tests 236, build green, lint 0)

---

## 2. Артефакты (созданные/изменённые файлы)

| Файл | Что в нём |
|------|-----------|
| `agents/handoffs/CHAIN-PLAN.md` | План цепочки с декомпозицией |
| `agents/handoffs/chain-20260416-163917-order.txt` | Порядок агентов |
| `agents/handoffs/chain-20260416-163917-from-orchestrator.md` | Этот файл |

---

## 3. Ключевые решения

- **Решение:** Backend-developer создаёт И серверный код (API/actions/schemas), И файлы деплоя (Dockerfile и т.д.), И P2 фиксы.
  **Почему:** Все эти задачи — серверные/инфраструктурные, не требуют UI. Frontend-developer нужен только для UI промокодов и отзывов.

- **Решение:** next.config.ts уже имеет `output: "standalone"` — НЕ менять, только проверить.
  **Почему:** Проверено grep'ом — строка 21 уже содержит `output: "standalone"`.

- **Решение:** VALID_TRANSITIONS выносится в `features/admin/constants/order-workflow.ts` БЕЗ `import "server-only"`.
  **Почему:** Файл импортируется клиентским компонентом `OrderDetailClient.tsx` и тестами. `server-only` сломает их.

---

## 4. Проблемы и риски

- ⚠️ Sandbox может не позволить `cd` в `c:/Users/pup/Desktop/2x2/2x2-shop`. Используй абсолютные пути.
- ⚠️ Таблицы `promo_codes` и `reviews` уже существуют в БД. Миграции НЕ нужны.
- ⚠️ Пакеты @tanstack/react-table, recharts, zod, react-hook-form уже установлены. Ничего не устанавливай.

---

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

Нет блокеров. Все данные для работы есть.

---

## 6. Задачи для следующего агента

### ЧАСТЬ A: P2 фиксы из этапа 08+09

**A1. P2-001: Settings доступен менеджерам**
- **Файл:** `features/admin/components/AdminSidebar.tsx`, строка 49
- **Что сделать:** Заменить `roles: ["owner"]` на `roles: ["owner", "manager"]` для пункта "Настройки"
- **Почему:** CLAUDE.md говорит "Менеджер — полный доступ ко всему". Backend `requireAdmin()` уже пропускает manager. UI должен соответствовать.

**A2. P2-002: VALID_TRANSITIONS в одном месте**
- **Создать файл:** `features/admin/constants/order-workflow.ts`
- **Содержимое:** Экспортировать `VALID_TRANSITIONS: Record<OrderStatus, OrderStatus[]>` — скопировать из `features/admin/api/orders.ts:15-25`
- **НЕ добавлять** `import "server-only"` (файл используется клиентом и тестами)
- **Обновить 3 файла:**
  1. `features/admin/api/orders.ts:15-27` — удалить локальное определение, добавить `import { VALID_TRANSITIONS } from "../constants/order-workflow"`
  2. `features/admin/components/OrderDetailClient.tsx:31-41` — удалить локальное определение, добавить `import { VALID_TRANSITIONS } from "../constants/order-workflow"`
  3. `tests/unit/order-workflow.test.ts:6-17` — удалить локальное определение, добавить `import { VALID_TRANSITIONS } from "../../features/admin/constants/order-workflow"`
- **Критерий:** grep `VALID_TRANSITIONS` показывает определение только в одном файле (`constants/order-workflow.ts`)

**A3. P2-003: Race condition в updateOrderStatus**
- **Файл:** `features/admin/api/orders.ts`, функция `updateOrderStatus` (строки 156-207)
- **Текущая проблема:** Строка 185-188 — UPDATE без проверки текущего статуса. Между чтением (строка 165-169) и записью другой админ может изменить статус.
- **Что сделать:** Добавить `.eq("status", currentStatus)` в UPDATE-запрос:
  ```typescript
  const { data: updated, error: updateError } = await supabase
    .from("orders")
    .update({ status: newStatus, updated_at: new Date().toISOString() })
    .eq("id", orderId)
    .eq("status", currentStatus)  // Оптимистичная блокировка
    .select("id")
    .single();
  
  if (updateError || !updated) {
    throw new Error("Статус заказа был изменён другим пользователем. Обновите страницу.");
  }
  ```

### ЧАСТЬ B: Этап 10 — Промокоды и Отзывы (серверная часть)

**B1. Schemas**

Создать `features/admin/schemas/promo.ts`:
- `promoSchema` — Zod-схема для создания/редактирования промокода:
  - `code`: string, min(3), max(20), uppercase
  - `description`: string optional
  - `type`: enum("fixed", "percent")
  - `value`: number, positive
  - `min_order_amount`: number optional, nullable
  - `max_discount_amount`: number optional, nullable (для type=percent)
  - `max_uses`: number optional, nullable (0 = безлимит)
  - `is_active`: boolean
  - `valid_from`: string (ISO date) optional, nullable
  - `valid_to`: string (ISO date) optional, nullable
  - Refine: если type=percent → value 1-100
  - Refine: если valid_from и valid_to → valid_to > valid_from
- `promoFilterSchema` — фильтры: status (all/active/inactive/expired), page, per_page
- `promoCodeCheckSchema` — для проверки уникальности: code string

Создать `features/admin/schemas/review.ts`:
- `reviewReplySchema` — id: number, reply: string min(1) max(2000)
- `reviewFilterSchema` — status (pending/approved/rejected), page, per_page
- `bulkApproveSchema` — ids: array of numbers, min(1)

**B2. API промокодов**

Создать `features/admin/api/promos.ts`:
- Начать с `import "server-only";`
- Использовать `createAdminClient()` из `lib/supabase/admin`
- Таблица: `promo_codes` (схема: id, code, description, type, value, min_order_amount, max_discount_amount, max_uses, max_uses_per_user, used_count, applies_to_category_ids, applies_to_product_ids, is_active, valid_from, valid_to, created_at, updated_at)
- Функции:
  - `getPromoCodes(filters)` — SELECT с фильтрами по статусу (active: is_active=true AND (valid_to IS NULL OR valid_to>now()), inactive: is_active=false, expired: valid_to<now()), пагинация, order by created_at DESC
  - `createPromoCode(data)` — INSERT, вернуть созданный промокод
  - `updatePromoCode(id, data)` — UPDATE, вернуть обновлённый
  - `deletePromoCode(id)` — DELETE
  - `checkCodeUniqueness(code)` — SELECT count where code=upper(code), вернуть boolean

**B3. API отзывов**

Создать `features/admin/api/reviews.ts`:
- Начать с `import "server-only";`
- Таблица: `reviews` (схема: id, product_id, order_id, portfolio_id, author_name, author_email, author_company, author_position, rating, title, text, pros, cons, images text[], status review_status, is_featured, admin_reply, admin_reply_at, created_at, updated_at)
- Функции:
  - `getAdminReviews(filters)` — SELECT с JOIN на products (для name, slug) + первый product_image (для thumbnail). Фильтр по status. Пагинация. Order by created_at DESC.
  - `approveReview(id)` — UPDATE status='approved'
  - `rejectReview(id)` — UPDATE status='rejected'
  - `bulkApprove(ids)` — UPDATE status='approved' WHERE id IN (ids). Использовать `.in("id", ids)` (Supabase параметризует — SQL injection невозможен)
  - `replyToReview(id, reply)` — UPDATE admin_reply=reply, admin_reply_at=now()
  - `deleteReview(id)` — DELETE
  - `getReviewsStats()` — вернуть: total, avgRating, byRating ({1: N, 2: N, 3: N, 4: N, 5: N}), pending count. Можно сделать 2 запроса: один для counts по status, один для распределения по rating.
  - `getPendingReviewsCount()` — SELECT count WHERE status='pending'. Для badge в sidebar.

**B4. Server Actions промокодов**

Создать `features/admin/actions/promos.ts`:
- `"use server";`
- Каждый action начинается с `await requireAdmin();`
- Каждый action валидирует входные данные через Zod-схему `.parse(data)`
- Actions: createPromoCodeAction, updatePromoCodeAction, deletePromoCodeAction, checkCodeUniquenessAction
- Каждый action оборачивает результат в `{ success, data?, error? }` (паттерн из существующих actions)

**B5. Server Actions отзывов**

Создать `features/admin/actions/reviews.ts`:
- `"use server";`
- `await requireAdmin();` в каждом action
- Zod-валидация в каждой мутации
- Actions: approveReviewAction, rejectReviewAction, bulkApproveAction, replyToReviewAction, deleteReviewAction

### ЧАСТЬ C: Этап 11 — Файлы деплоя

**C1. Dockerfile** (в корне проекта `c:/Users/pup/Desktop/2x2/2x2-shop/Dockerfile`)
```
FROM node:20-alpine AS base

FROM base AS deps
WORKDIR /app
COPY package.json pnpm-lock.yaml ./
RUN corepack enable pnpm && pnpm install --frozen-lockfile --prod

FROM base AS builder
WORKDIR /app
COPY package.json pnpm-lock.yaml ./
RUN corepack enable pnpm && pnpm install --frozen-lockfile
COPY . .
ENV NEXT_TELEMETRY_DISABLED=1
RUN pnpm build

FROM base AS runner
WORKDIR /app
ENV NODE_ENV=production
ENV NEXT_TELEMETRY_DISABLED=1
RUN addgroup --system --gid 1001 nodejs
RUN adduser --system --uid 1001 nextjs
COPY --from=builder /app/public ./public
COPY --from=builder --chown=nextjs:nodejs /app/.next/standalone ./
COPY --from=builder --chown=nextjs:nodejs /app/.next/static ./.next/static
USER nextjs
EXPOSE 3000
ENV PORT=3000
ENV HOSTNAME="0.0.0.0"
CMD ["node", "server.js"]
```
ВАЖНО: проект использует pnpm, НЕ npm. Все команды должны быть pnpm.

**C2. .dockerignore** (в корне проекта)
```
node_modules
.next
.git
*.md
.env*
.vscode
tests
playwright-report
test-results
supabase
```

**C3. docker-compose.yml** (в корне проекта)
```yaml
services:
  shop:
    build: .
    restart: always
    ports:
      - "3000:3000"
    env_file:
      - .env.production
    healthcheck:
      test: ["CMD", "wget", "--no-verbose", "--tries=1", "--spider", "http://localhost:3000/api/health"]
      interval: 30s
      timeout: 10s
      retries: 3
      start_period: 40s
```
ВАЖНО: НЕ использовать `version: "3.8"` (deprecated в новых docker compose). Использовать `wget` для healthcheck, не `curl` (alpine не имеет curl по умолчанию).

**C4. .env.example** (в корне проекта)
Шаблон ВСЕХ env-переменных, найденных в коде. Без реальных значений!
```env
# === Supabase ===
NEXT_PUBLIC_SUPABASE_URL=https://your-project.supabase.co
NEXT_PUBLIC_SUPABASE_ANON_KEY=your-anon-key
SUPABASE_SERVICE_ROLE_KEY=your-service-role-key

# === CDEK API v2 ===
CDEK_API_URL=https://api.edu.cdek.ru/v2
CDEK_CLIENT_ID=
CDEK_CLIENT_SECRET=
CDEK_FROM_LOCATION_CODE=1104
CDEK_FROM_ADDRESS=ул. Парковая 92 Б
CDEK_WEBHOOK_ALLOWED_IPS=

# === CDEK Pay ===
CDEK_PAY_BASE_URL=https://secure.cdekfin.ru
CDEK_PAY_MODE=test
CDEK_PAY_SHOP_LOGIN=
CDEK_PAY_SECRET_KEY=

# === Site ===
NEXT_PUBLIC_SITE_URL=https://your-domain.ru
NEXT_PUBLIC_BASE_PATH=

# === Analytics (optional) ===
NEXT_PUBLIC_YM_ID=
NEXT_PUBLIC_GA4_ID=

# === Yandex Maps (optional) ===
NEXT_PUBLIC_YANDEX_MAPS_API_KEY=

# === CDEK Widget ===
NEXT_PUBLIC_CDEK_FROM_CODE=1104

# === Notifications (optional) ===
TELEGRAM_BOT_TOKEN=
TELEGRAM_CHAT_ID=

# === EmailJS (optional) ===
NEXT_PUBLIC_EMAILJS_SERVICE_ID=
NEXT_PUBLIC_EMAILJS_TEMPLATE_ID=
NEXT_PUBLIC_EMAILJS_PUBLIC_KEY=

# === Node ===
NODE_ENV=production
NEXT_TELEMETRY_DISABLED=1
```

**C5. nginx/shop.conf** (создать папку `nginx/` в корне проекта)
Reverse proxy для Next.js на localhost:3000. Включить:
- listen 80 + server_name placeholder
- SSL placeholder (комментарий "uncomment after certbot")
- proxy_pass http://localhost:3000 со всеми proxy_set_header
- `/_next/static` — Cache-Control: public, max-age=31536000, immutable
- `client_max_body_size 10M`

**C6. .github/workflows/deploy.yml**
GitHub Actions: on push to main:
- checkout
- SSH deploy через `appleboy/ssh-action@v1`
- script: cd /opt/shop && git pull && docker compose up -d --build
- Secrets: DEPLOY_HOST, DEPLOY_USER, DEPLOY_SSH_KEY

**C7. next.config.ts**
- `output: "standalone"` — уже есть (строка 21), НЕ менять
- Проверить `images.remotePatterns` — должен включать `*.supabase.co` и `images.unsplash.com`
- Если чего-то не хватает — добавить

### Паттерны кода (ОБЯЗАТЕЛЬНО следовать)

Изучи существующие файлы для консистентности:
- **API файл:** `features/admin/api/orders.ts` — паттерн server-only + createAdminClient
- **Actions файл:** `features/admin/actions/orders.ts` — паттерн "use server" + requireAdmin + Zod + try/catch
- **Schema файл:** `features/admin/schemas/order.ts` — паттерн Zod schemas с z.object
- **Типы:** Импортируй `OrderStatus` и подобные из `types/database.ts`

### Критерии приёмки

- [ ] P2-001: Settings виден менеджерам в sidebar
- [ ] P2-002: VALID_TRANSITIONS определён в одном файле, импортируется в 3 места
- [ ] P2-003: updateOrderStatus использует `.eq("status", currentStatus)`
- [ ] `import "server-only"` в promos.ts и reviews.ts API
- [ ] `requireAdmin()` в 100% новых server actions
- [ ] Zod-валидация в 100% мутаций
- [ ] Промокоды: CRUD + checkCodeUniqueness + фильтры
- [ ] Отзывы: approve/reject/bulk/reply/delete + stats + pending count
- [ ] Dockerfile: multi-stage, pnpm, user nextjs (не root), standalone
- [ ] .dockerignore: исключает node_modules, .next, .git, .env*
- [ ] docker-compose.yml: healthcheck, restart always, env_file
- [ ] .env.example: ВСЕ env-переменные из кода, 0 реальных ключей
- [ ] nginx/shop.conf: reverse proxy, static cache, client_max_body_size
- [ ] .github/workflows/deploy.yml: SSH deploy

---

## 7. Контекст для следующего агента

Что обязательно прочитать перед стартом:

- `/c/Users/pup/Desktop/WORK/1clin/CLAUDE.md` — общий брифинг
- `/c/Users/pup/Desktop/WORK/1clin/10-admin-promos-reviews.md` — спецификация этапа 10
- `/c/Users/pup/Desktop/WORK/1clin/11-deployment.md` — спецификация этапа 11
- `/c/Users/pup/Desktop/WORK/1clin/.claude/agents/backend-developer.md` — твоя роль
- `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/chain-20260416-151753-4-from-code-reviewer.md` — P2 из 08+09
- `/c/Users/pup/Desktop/WORK/1clin/agents/tasks/CHAIN-INPUT.md` — полный scope
- Этот файл (`agents/handoffs/chain-20260416-163917-from-orchestrator.md`)

**Существующие паттерны (изучить перед написанием кода):**
- `features/admin/api/orders.ts` — пример API файла
- `features/admin/actions/orders.ts` — пример actions файла
- `features/admin/schemas/order.ts` — пример schema файла
- `features/admin/components/AdminSidebar.tsx` — sidebar для P2-001

**Папка с кодом:** `c:/Users/pup/Desktop/2x2/2x2-shop`

---

## 8. Как продолжить (инструкция для пользователя)

> Открой новый диалог Claude Code и напиши:
> «Ты — субагент 'backend-developer' проекта «2х2». Прочитай `/c/Users/pup/Desktop/WORK/1clin/.claude/agents/backend-developer.md` и `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/chain-20260416-163917-from-orchestrator.md`, выполни все задачи из handoff'а. В конце сохрани отчёт в `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/chain-20260416-163917-1-from-backend-developer.md`.»
