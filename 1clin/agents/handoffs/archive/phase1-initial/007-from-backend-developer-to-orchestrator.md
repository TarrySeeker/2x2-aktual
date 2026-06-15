# Отчёт о передаче работ

**От агента:** `backend-developer`
**Кому:** `orchestrator`
**Дата:** 2026-04-13
**Этап проекта:** `04-catalog-product` + `05-cart-checkout` + `06-admin-core` (backend-часть)

---

## 1. Что сделано

Реализована **полная серверная логика** магазина «2х2»: 40 API-роутов, интеграции СДЭК и CDEK Pay, калькулятор, бизнес-логика заказов, админ-API, middleware с RBAC, уведомления.

### Zod-валидация (`src/core/lib/validation.ts`)
- 15+ Zod-схем для всех API-входов: orders, one-click, calc-request, contact, reviews, promo, CDEK calculate, calculator, admin operations
- Хелперы `parseBody()` и `parseSearchParams()` для единообразной валидации
- Телефон: нормализация + regex
- Email: optional с preprocess (null если пусто)

### СДЭК API v2 — полная интеграция
1. **OAuth клиент** (`src/core/lib/cdek/client.ts`) — автоматическое получение и кэширование токена (1 час), retry при 401, типизированный `cdekFetch<T>()`
2. **Типы** (`src/core/lib/cdek/types.ts`) — CdekTariffResult, CdekCity, CdekDeliveryPoint, CdekOrderRequest/Response, CdekWebhookPayload, CDEK_STATUS_MAP, IM_TARIFF_CODES
3. **GET `/api/cdek/cities`** — автокомплит городов СДЭК
4. **POST `/api/cdek/calculate`** — расчёт тарифов (tarifflist → fallback на tariff по каждому коду)
5. **GET `/api/cdek/pvz`** — поиск ПВЗ по city_code
6. **GET/POST `/api/cdek/proxy`** — прокси для СДЭК Widget (offices, calculate, cities)
7. **POST `/api/cdek/create-order`** — создание накладной СДЭК из заказа в БД
8. **POST `/api/cdek/webhook`** — приём вебхуков статусов → обновление orders + order_status_history

### CDEK Pay — полная интеграция
1. **Клиент** (`src/core/lib/cdek-pay.ts`) — createPayment(), verifyWebhookSignature(), getPaymentStatus(), формирование SHA256-подписи
2. **POST `/api/payment/create`** — инициация платежа (order_id → payment_url для редиректа)
3. **POST `/api/payment/webhook`** — приём статусов оплаты (верификация подписи, обновление payment_status, уведомление)
4. **GET `/api/payment/success`** — редирект на /checkout/success
5. **GET `/api/payment/fail`** — редирект на /checkout с ошибкой

### Калькулятор (`POST /api/calculator`)
- Попытка вызова RPC `calculate_product_price` в БД
- Fallback на JS-реализацию: 4 типа формул (per_unit, per_area, per_length, per_tiraj_tier)
- Учёт price_modifier из product_parameters
- Demo-режим с заглушками для 4 типов товаров

### Заказы — полностью переписаны
1. **POST `/api/orders`** — Zod-валидация, серверный пересчёт цен из БД, промокод (проверка + скидка), atomic insert (orders + order_items + order_status_history), audit log, уведомления, demo fallback
2. **POST `/api/orders/one-click`** — Zod, insert в leads, audit, уведомления
3. **POST `/api/orders/calc-request`** — Zod, insert в calculation_requests, audit, уведомления

### Промокоды (`POST /api/promo`)
- Валидация кода: существование, is_active, даты, лимит использований, min_order_amount
- Расчёт скидки: fixed или percent (с max_discount_amount)
- Demo: код `WELCOME10` = 10% скидка

### Отзывы — расширены
- **POST `/api/reviews`** — Zod-валидация (rating 1-5, text, images), audit, уведомления
- **GET `/api/reviews`** — фильтрация по product_id/portfolio_id, пагинация, только approved

### Контакт-форма (`POST /api/contact`)
- Zod-валидация, insert в contact_requests, уведомление

### Загрузка файлов (`POST /api/upload`)
- Multipart FormData, лимит 10MB, whitelist MIME-типов
- Upload в Supabase Storage
- Demo-mode с заглушкой

### Auth API
1. **POST `/api/auth/login`** — email + password → Supabase Auth, проверка роли/is_active
2. **POST `/api/auth/logout`** — signOut
3. **GET `/api/auth/me`** — текущий пользователь + профиль

### Admin API (18 эндпоинтов)
| Эндпоинт | Методы | Описание |
|----------|--------|----------|
| `/api/admin/dashboard` | GET | Метрики: выручка, заказы, средний чек, low stock, pending reviews |
| `/api/admin/orders` | GET | Список заказов с фильтрами, пагинацией, поиском |
| `/api/admin/orders/[id]` | GET, PATCH | Детали заказа с items и history; смена статуса |
| `/api/admin/products` | GET, POST | Список + создание (с images, variants, parameters, calculator) |
| `/api/admin/products/[id]` | GET, PATCH, DELETE | CRUD товара (soft delete) |
| `/api/admin/categories` | GET, POST | Список + создание |
| `/api/admin/categories/[id]` | PATCH, DELETE | Обновление + деактивация |
| `/api/admin/reviews` | GET | Список с фильтром по статусу |
| `/api/admin/reviews/[id]` | PATCH, DELETE | Модерация (approve/reject + admin_reply) + пересчёт рейтинга товара |
| `/api/admin/promos` | GET, POST | CRUD промокодов |
| `/api/admin/promos/[id]` | PATCH, DELETE | Обновление + деактивация |
| `/api/admin/leads` | GET, PATCH | Список лидов + смена статуса |
| `/api/admin/calc-requests` | GET | Список заявок на расчёт |
| `/api/admin/calc-requests/[id]` | PATCH | Обновление статуса, manager_comment, quoted_amount |
| `/api/admin/contacts` | GET, PATCH | Обращения с сайта |
| `/api/admin/settings` | GET, PUT | Чтение/запись настроек (upsert) |
| `/api/admin/users` | GET | Список пользователей (только owner) |
| `/api/admin/users/[id]` | PATCH | Обновление роли/имени/статуса (защита owner) |

### Middleware — расширен RBAC
- Защита `/admin/*` и `/api/admin/*`
- Редирект залогиненных с /admin/login → /admin/dashboard
- Проверка `profiles.role` и `is_active`
- Content-менеджер: доступ только к `/admin/blog`, `/admin/content`
- 401/403 для API-роутов вместо редиректов

### Инфраструктура
1. **Admin auth helper** (`src/core/lib/admin-auth.ts`) — `requireAdmin(roles)` → AdminUser | NextResponse
2. **Audit log** (`src/core/lib/audit.ts`) — `logAdminAction()` — insert в audit_log, non-blocking
3. **Уведомления** (`src/core/lib/notifications.ts`) — Telegram Bot API + SMTP stub, 7 типов событий
4. **`.env.example`** обновлён переменной NOTIFICATION_EMAIL

## 2. Артефакты (созданные/изменённые файлы)

Все пути относительно `c:/Users/megos/OneDrive/Desktop/2x2-shop/`.

### Core библиотеки (новые)

| Файл | Что в нём |
|------|-----------|
| `src/core/lib/validation.ts` | 15+ Zod-схем, parseBody(), parseSearchParams() |
| `src/core/lib/cdek/client.ts` | OAuth клиент СДЭК, cdekFetch(), кэширование токена |
| `src/core/lib/cdek/types.ts` | TypeScript-типы для СДЭК API v2 |
| `src/core/lib/cdek/index.ts` | Barrel export |
| `src/core/lib/cdek-pay.ts` | CDEK Pay: createPayment(), verifyWebhookSignature() |
| `src/core/lib/admin-auth.ts` | requireAdmin() — проверка авторизации для admin API |
| `src/core/lib/audit.ts` | logAdminAction() — audit_log insert |
| `src/core/lib/notifications.ts` | Telegram + SMTP уведомления (7 типов) |

### API routes — витрина (новые)

| Файл | Что в нём |
|------|-----------|
| `src/app/api/cdek/cities/route.ts` | Автокомплит городов СДЭК |
| `src/app/api/cdek/calculate/route.ts` | Расчёт стоимости доставки |
| `src/app/api/cdek/pvz/route.ts` | Поиск ПВЗ |
| `src/app/api/cdek/proxy/route.ts` | Прокси для СДЭК Widget |
| `src/app/api/cdek/create-order/route.ts` | Создание заказа СДЭК |
| `src/app/api/cdek/webhook/route.ts` | Вебхук статусов СДЭК |
| `src/app/api/payment/create/route.ts` | Создание платежа CDEK Pay |
| `src/app/api/payment/webhook/route.ts` | Вебхук оплаты |
| `src/app/api/payment/success/route.ts` | Redirect при успехе |
| `src/app/api/payment/fail/route.ts` | Redirect при ошибке |
| `src/app/api/calculator/route.ts` | Калькулятор стоимости |
| `src/app/api/promo/route.ts` | Валидация промокода |
| `src/app/api/contact/route.ts` | Контакт-форма |
| `src/app/api/upload/route.ts` | Загрузка файлов |
| `src/app/api/auth/login/route.ts` | Вход |
| `src/app/api/auth/logout/route.ts` | Выход |
| `src/app/api/auth/me/route.ts` | Текущий пользователь |

### API routes — админка (новые)

| Файл | Что в нём |
|------|-----------|
| `src/app/api/admin/dashboard/route.ts` | Дашборд метрики |
| `src/app/api/admin/orders/route.ts` | GET: список заказов |
| `src/app/api/admin/orders/[id]/route.ts` | GET: детали, PATCH: статус |
| `src/app/api/admin/products/route.ts` | GET: список, POST: создание |
| `src/app/api/admin/products/[id]/route.ts` | GET, PATCH, DELETE |
| `src/app/api/admin/categories/route.ts` | GET: список, POST: создание |
| `src/app/api/admin/categories/[id]/route.ts` | PATCH, DELETE |
| `src/app/api/admin/reviews/route.ts` | GET: список |
| `src/app/api/admin/reviews/[id]/route.ts` | PATCH: модерация, DELETE |
| `src/app/api/admin/promos/route.ts` | GET, POST |
| `src/app/api/admin/promos/[id]/route.ts` | PATCH, DELETE |
| `src/app/api/admin/leads/route.ts` | GET, PATCH |
| `src/app/api/admin/calc-requests/route.ts` | GET |
| `src/app/api/admin/calc-requests/[id]/route.ts` | PATCH |
| `src/app/api/admin/contacts/route.ts` | GET, PATCH |
| `src/app/api/admin/settings/route.ts` | GET, PUT |
| `src/app/api/admin/users/route.ts` | GET |
| `src/app/api/admin/users/[id]/route.ts` | PATCH |

### Модифицированные файлы

| Файл | Изменения |
|------|-----------|
| `src/app/api/orders/route.ts` | Полная перезапись: Zod, пересчёт цен, промо, audit |
| `src/app/api/orders/one-click/route.ts` | Zod, audit, уведомления |
| `src/app/api/orders/calc-request/route.ts` | Zod, audit, уведомления |
| `src/app/api/reviews/route.ts` | Zod POST + GET с пагинацией |
| `src/core/lib/supabase/middleware.ts` | RBAC: роли, content-manager ограничения |
| `.env.local` | Добавлен NOTIFICATION_EMAIL |
| `.env.example` | Добавлен NOTIFICATION_EMAIL |

## 3. Ключевые решения

### D-016: Audit через INSERT вместо RPC (backend-developer, 2026-04-13)
**Решение:** `logAdminAction()` делает прямой INSERT в `audit_log` вместо вызова RPC `log_admin_action`. 
**Почему:** RPC-вызов через типизированный Supabase клиент требует strict-типы аргументов, что приводит к TS-ошибкам при произвольных `new_data`. Прямой INSERT через `as never` проще и надёжнее.
**Влияет на:** Все admin API, все create/update endpoints.

### D-017: CDEK tarifflist с fallback на per-tariff (backend-developer, 2026-04-13)
**Решение:** Сначала пробуем `/calculator/tarifflist` (один запрос → все тарифы). Если ошибка — fallback на `/calculator/tariff` для каждого тарифа отдельно.
**Почему:** tarifflist может быть недоступен в тестовой среде. Per-tariff гарантированно работает.
**Влияет на:** Расчёт доставки в чекауте.

### D-018: CDEK Pay подпись через sorted keys + SHA256 (backend-developer, 2026-04-13)
**Решение:** Параметры сортируются по ключу, конкатенируются без разделителя, дополняются secret key, SHA256.
**Почему:** Документация CDEK Pay требует именно этот порядок.
**Влияет на:** `/api/payment/create`, `/api/payment/webhook`.

### D-019: Demo fallback в калькуляторе (backend-developer, 2026-04-13)
**Решение:** Калькулятор пытается: 1) RPC, 2) JS с данными из calculator_configs, 3) demo с hardcoded формулами.
**Почему:** Без подключённой БД калькулятор должен показывать осмысленные цены.
**Влияет на:** Карточка товара, чекаут.

### D-020: Admin API через REST routes, не Server Actions (backend-developer, 2026-04-13)
**Решение:** Все admin-операции — через REST API routes (`/api/admin/*`), а не Next.js Server Actions.
**Почему:** REST API дают: 1) явные URL для тестирования, 2) middleware-защиту, 3) возможность использования из внешних клиентов (мобилка, Telegram-бот).
**Влияет на:** Frontend-developer при создании админки.

## 4. Проблемы и риски

- ⚠️ **Supabase не подключён** — все данные через demo fallback. Все API работают, но возвращают заглушки при отсутствии БД.
- ⚠️ **CDEK тестовые ключи** — sandbox-среда работает, но может не поддерживать все тарифы. Прод-ключи обязательны для реального расчёта.
- ⚠️ **CDEK Pay test_shop_login** — платежи не работают. Нужны реальные ключи.
- ⚠️ **Email уведомления — stub** — nodemailer не в зависимостях. Console.log вместо отправки. При необходимости добавить `npm install nodemailer`.
- ⚠️ **Telegram уведомления** — работают, если заданы TELEGRAM_BOT_TOKEN и TELEGRAM_CHAT_ID.
- ⚠️ **HMAC верификация webhook СДЭК** — СДЭК v2 не использует HMAC-подпись в webhooks (в отличие от CDEK Pay). Вебхук СДЭК принимает любой POST. В продакшене рекомендуется ограничить по IP.
- ⚠️ **Rate limiting** — не реализован. Для продакшена нужен middleware rate limiter (upstash/ratelimit или custom).

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

Без изменений — все предыдущие блокеры остаются:

- [ ] **Supabase проект** (URL + anon key + service_role key) — P0
- [ ] **СДЭК прод-ключи** (account + secure_password) — P0
- [ ] **СДЭК from_location** — подтвердить код 1104 для Ханты-Мансийска — P0
- [ ] **CDEK Pay ключи** (shop_login + secret_key) — P0
- [ ] **Yandex Maps API key** — P1
- [ ] **Telegram Bot Token + Chat ID** — P2 (для уведомлений менеджера)
- [ ] **SMTP credentials** — P2 (для email-уведомлений)

## 6. Задачи для следующего агента

### Для orchestrator:

Backend полностью реализован:

- [x] Zod-валидация для всех API
- [x] СДЭК API v2: OAuth, города, расчёт, ПВЗ, прокси для виджета, создание заказа, вебхук
- [x] CDEK Pay: создание платежа, вебхук, верификация подписи
- [x] Калькулятор стоимости (RPC + JS fallback + demo)
- [x] Заказы: серверный пересчёт цен, промокоды, audit, уведомления
- [x] «Купить в 1 клик» + «Заказать расчёт» — с audit и уведомлениями
- [x] Контакт-форма + загрузка файлов
- [x] Auth API: login/logout/me
- [x] Admin API: 18 эндпоинтов (dashboard, orders, products, categories, reviews, promos, leads, calc-requests, contacts, settings, users)
- [x] Middleware RBAC: owner/manager/content роли
- [x] Уведомления: Telegram + email stub
- [x] Audit log через прямой INSERT
- [x] Build clean (0 errors, 0 warnings, 40 API routes)

**Рекомендация:**
1. `code-reviewer` для ревью backend-кода
2. `frontend-developer` для этапов 06-10 (админка) — все API уже готовы
3. `tester` для E2E тестирования API

### Что НЕ вошло (для следующих этапов):
- Rate limiting middleware
- Реальная отправка email (нужен nodemailer + SMTP)
- Интеграция с системой учёта (МойСклад / 1С)
- СДЭК Widget React-компонент (это frontend задача)
- Вебхук для регистрации в СДЭК (POST /webhooks)

## 7. Контекст для следующего агента

Обязательно прочитать:

- `c:/Users/megos/OneDrive/Desktop/1clin/CLAUDE.md` — общий брифинг
- `c:/Users/megos/OneDrive/Desktop/1clin/06-admin-core.md` — задача 06 (ядро админки)
- `c:/Users/megos/OneDrive/Desktop/1clin/agents/handoffs/007-from-backend-developer-to-orchestrator.md` — этот файл
- `c:/Users/megos/OneDrive/Desktop/1clin/cdek-reference.md` — справочник СДЭК
- `c:/Users/megos/OneDrive/Desktop/2x2-shop/src/core/lib/validation.ts` — все Zod-схемы (контракт API)
- `c:/Users/megos/OneDrive/Desktop/2x2-shop/src/core/lib/admin-auth.ts` — аутентификация админки

### API Reference для frontend-developer

**Витрина:**
```
POST /api/orders              — создание заказа (корзина)
POST /api/orders/one-click    — «Купить в 1 клик»
POST /api/orders/calc-request — «Заказать расчёт»
POST /api/promo               — валидация промокода
POST /api/calculator          — расчёт цены
POST /api/reviews             — отправка отзыва
GET  /api/reviews             — список отзывов
POST /api/contact             — контакт-форма
POST /api/upload              — загрузка файла
GET  /api/search              — поиск товаров
GET  /api/cdek/cities         — города СДЭК
POST /api/cdek/calculate      — расчёт доставки
GET  /api/cdek/pvz            — ПВЗ
GET  /api/cdek/proxy          — прокси для виджета
POST /api/payment/create      — создание платежа → payment_url
```

**Админка (все защищены auth + role):**
```
GET    /api/admin/dashboard
GET    /api/admin/orders
GET    /api/admin/orders/:id
PATCH  /api/admin/orders/:id        — { status, comment }
GET    /api/admin/products
POST   /api/admin/products
GET    /api/admin/products/:id
PATCH  /api/admin/products/:id
DELETE /api/admin/products/:id
GET    /api/admin/categories
POST   /api/admin/categories
PATCH  /api/admin/categories/:id
DELETE /api/admin/categories/:id
GET    /api/admin/reviews
PATCH  /api/admin/reviews/:id       — { action: "approve"|"reject", admin_reply }
DELETE /api/admin/reviews/:id
GET    /api/admin/promos
POST   /api/admin/promos
PATCH  /api/admin/promos/:id
DELETE /api/admin/promos/:id
GET    /api/admin/leads
PATCH  /api/admin/leads             — { id, status, manager_comment }
GET    /api/admin/calc-requests
PATCH  /api/admin/calc-requests/:id — { status, manager_comment, quoted_amount }
GET    /api/admin/contacts
PATCH  /api/admin/contacts          — { id, status, admin_reply }
GET    /api/admin/settings
PUT    /api/admin/settings          — { key: value, ... }
GET    /api/admin/users
PATCH  /api/admin/users/:id         — { role, full_name, is_active }
POST   /api/auth/login              — { email, password }
POST   /api/auth/logout
GET    /api/auth/me
```

## 8. Как продолжить (инструкция для пользователя)

> Backend полностью готов. Для тестирования API:
> ```
> cd c:/Users/megos/OneDrive/Desktop/2x2-shop
> npm run dev
> ```
> 
> Примеры запросов:
> ```bash
> # Расчёт доставки (СДЭК sandbox)
> curl -X POST http://localhost:3000/api/cdek/calculate \
>   -H "Content-Type: application/json" \
>   -d '{"to_city_code":44,"packages":[{"weight":1000}]}'
>
> # Калькулятор (demo)
> curl -X POST http://localhost:3000/api/calculator \
>   -H "Content-Type: application/json" \
>   -d '{"product_id":1,"params":{"quantity":500}}'
>
> # Промокод (demo)
> curl -X POST http://localhost:3000/api/promo \
>   -H "Content-Type: application/json" \
>   -d '{"code":"WELCOME10","subtotal":5000}'
> ```
> 
> Следующий шаг: `code-reviewer` или `frontend-developer` (этапы 06-10).
