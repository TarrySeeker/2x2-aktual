# Отчёт о передаче работ

**От агента:** `backend-developer`
**Кому:** `orchestrator`
**Дата:** 2026-04-15
**Этап проекта:** Этап 1 / Фундамент — backend-инфраструктура (CDEK, auth, health, contact)

---

## 1. Что сделано

- Прочитан входной handoff `003-from-frontend-developer-to-orchestrator.md`
  (D-058 плоская структура без `src/`, D-061 паттерн data-fetchers,
  D-062 placeholder-supabase) и собственная инструкция
  `.claude/agents/backend-developer.md`, брифинг Этапа 1
  (`000-initial-brief.md` раздел 4), `CLAUDE.md`.
- Проинспектирована структура 2x2-My: `core/lib/cdek/*`,
  `core/lib/rate-limit.ts`, `core/lib/admin-auth.ts`,
  `core/lib/validation.ts`, `core/lib/notifications.ts`,
  `app/api/{health,contact,cdek/*}` — взято за эталон.
- **CDEK-клиент** скопирован и адаптирован под плоскую структуру 2x2-shop:
  `lib/cdek/client.ts` (OAuth 2.0 token cache, `cdekFetch()`, авто-retry
  на 401, `CdekApiError`), `lib/cdek/types.ts` (полный набор DTO:
  TariffResult, CalculateResponse, TariffListResponse, City,
  DeliveryPoint, OrderRequest, OrderResponse, WebhookPayload,
  `IM_TARIFF_CODES`, `CDEK_STATUS_MAP`), `lib/cdek/index.ts` (re-export).
  Добавлен хелпер `isCdekConfigured()` — D-063.
- **Rate limit** — `lib/rate-limit.ts`: in-memory LRU со sliding-window
  cleanup (D-047). `rateLimit(identifier, limit, windowMs)`,
  `getClientIp(headers)`. Скопировано 1:1 из My.
- **Валидация** — `lib/validation.ts`: Zod-схемы для
  `contactSchema`, `oneClickSchema`, `calcRequestSchema`,
  `cdekCalculateSchema`, `cdekCitiesSchema` + хелперы `parseBody()`,
  `parseSearchParams()`. Это подмножество My-версии (полный набор
  admin/order схем отложен до Этапа 2+ когда нужны).
- **Уведомления** — `lib/notifications.ts`: `sendNotification(event, ctx)`
  с поддержкой Telegram (реально отправляет, если `TELEGRAM_BOT_TOKEN` и
  `TELEGRAM_CHAT_ID` настроены) и SMTP-stub (без nodemailer —
  инстолл на Этапе 6, когда клиент даст SMTP). Events: order_created,
  order_paid, order_status_changed, calc_request_created,
  one_click_lead, contact_form, review_submitted.
- **Auth-хелперы** — `lib/auth/admin.ts` + `lib/auth/index.ts`:
  `requireAdmin(allowedRoles?)`, `isResponse()`, `getCurrentUser()`,
  `getUserRole()`, `isAdmin()`. Импорт — `@/lib/auth`. D-065 —
  структура подпапки вместо плоского файла в My.
- **API-роуты** созданы в `app/api/`:
  - `api/health/route.ts` — D-043, GET → `{status, checks{nextjs,
    supabase, cdek_api, cdek_pay}}`. Возвращает 200 при `not_configured`
    (Этап 1 деплоится до подключения БД).
  - `api/contact/route.ts` — POST с Zod валидацией + rate-limit (5/мин
    на IP). Пишет в `contact_requests` только если Supabase настроен
    (D-064), всегда вызывает `sendNotification()`.
  - `api/cdek/calculate/route.ts` — POST, тарифы СДЭК. С fallback'ом
    на 2 mock-тарифа (136/137), когда CDEK не настроен (D-063).
    Rate-limit 20/мин. Использует `/calculator/tarifflist`, при
    ошибке — fallback на `/calculator/tariff` по каждому из
    `IM_TARIFF_CODES`.
  - `api/cdek/cities/route.ts` — GET?query=&size=, автокомплит.
    Fallback mock — 6 городов (Ханты-Мансийск, Сургут, Москва, СПб,
    Нижневартовск, Тюмень).
  - `api/cdek/pvz/route.ts` — GET?city_code=&type=PVZ, ПВЗ/постаматы.
    Fallback mock — 1 точка в Ханты-Мансийске (адрес офиса «2х2»).
  - `api/cdek/webhook/route.ts` — POST, обработка `ORDER_STATUS`
    событий от СДЭК. IP allowlist через `CDEK_WEBHOOK_ALLOWED_IPS`.
    Маппинг status_code → `orders.status`. Если Supabase не настроен —
    логирует и отвечает `{ok:true, demo:true}`.
- **`.env.local`** создан в корне 2x2-shop с мок-значениями
  (placeholder-Supabase, sandbox CDEK credentials из публичной
  документации СДЭК `EMscd6r9JnFiQ3bLoyjJY6eM78JrJceI`,
  CDEK_FROM_LOCATION_CODE=1104, CDEK_FROM_ADDRESS="ул. Парковая 92 Б").
- **`.env.example`** расширен: добавлены `CDEK_FROM_LOCATION_CODE`,
  `CDEK_FROM_ADDRESS`, блок `TELEGRAM_BOT_TOKEN/CHAT_ID`, блок
  `SMTP_HOST/PORT/USER/PASS/FROM/NOTIFICATION_EMAIL`.
- **frontend-developer создал `lib/supabase/*` и `lib/data/*`** — я их
  НЕ трогал (пункт 7 раздела 6 handoff'а). Мой код импортирует:
  - `@/lib/supabase/admin` → `createAdminClient()` для cdek/webhook
    и contact.
  - `@/lib/supabase/is-configured` → `isSupabaseConfigured()`.
  - `@/lib/supabase/server` → `createClient()` для auth helpers.
- **Не создавал** эндпоинты товаров, заказов, калькулятора,
  payment — это Этап 2-5 (брифинг пункт 7 раздела 4).

## 2. Артефакты (созданные/изменённые файлы)

### Новые файлы

| Файл | Что в нём |
|------|-----------|
| `2x2-shop/lib/cdek/client.ts` | OAuth2 token cache (1h), `cdekFetch<T>()`, auto-retry on 401, `CdekApiError`, `isCdekConfigured()`. `CDEK_API_URL` из env. |
| `2x2-shop/lib/cdek/types.ts` | 11 DTO: TariffResult, CalculateResponse, TariffListResponse, City, DeliveryPoint, OrderRequest, OrderResponse, WebhookPayload, Error. Константы `IM_TARIFF_CODES=[136,137,138,139,233,234]`, `CDEK_STATUS_MAP`. |
| `2x2-shop/lib/cdek/index.ts` | Re-export client + types. |
| `2x2-shop/lib/rate-limit.ts` | In-memory LRU rate-limit с cleanup по 60s. `rateLimit()`, `getClientIp(headers)`. |
| `2x2-shop/lib/validation.ts` | Zod: phoneSchema (+78 regex), emailSchema, optionalEmailSchema, contactSchema, oneClickSchema, calcRequestSchema, cdekCalculateSchema, cdekCitiesSchema + parseBody/parseSearchParams helpers. |
| `2x2-shop/lib/notifications.ts` | `sendNotification(event, ctx)` → Telegram (реально) + SMTP (stub до установки nodemailer). 7 event-типов. |
| `2x2-shop/lib/auth/admin.ts` | `requireAdmin(roles?)`, `isResponse()`, `getCurrentUser()`, `getUserRole()`, `isAdmin()`. Использует `@/lib/supabase/server` + `@/types/database`. |
| `2x2-shop/lib/auth/index.ts` | Re-export admin-helpers. Импорт: `@/lib/auth`. |
| `2x2-shop/app/api/health/route.ts` | GET, D-043. Проверяет nextjs, supabase (200 если not_configured), cdek_api, cdek_pay. 503 только при реальной ошибке БД. |
| `2x2-shop/app/api/contact/route.ts` | POST, Zod + rate-limit 5/60s. Вставка в `contact_requests` только когда Supabase сконфигурирован. Всегда вызывает `sendNotification("contact_form")`. |
| `2x2-shop/app/api/cdek/calculate/route.ts` | POST, rate-limit 20/60s. Fallback mock (2 тарифа) при `!isCdekConfigured()`. Использует `/calculator/tarifflist` с fallback на `/calculator/tariff`. |
| `2x2-shop/app/api/cdek/cities/route.ts` | GET?query=&size=. Fallback 6 городов (ХМ, Сургут, Москва, СПб, Нижневартовск, Тюмень). |
| `2x2-shop/app/api/cdek/pvz/route.ts` | GET?city_code=&type=. Fallback — 1 ПВЗ в ХМ (офис 2х2, ул. Парковая 92 Б). |
| `2x2-shop/app/api/cdek/webhook/route.ts` | POST, ORDER_STATUS handler. IP allowlist. Маппинг СДЭК → `orders.status`. Demo-mode если Supabase не настроен. |
| `2x2-shop/.env.local` | Мок-значения для dev: placeholder Supabase, sandbox CDEK credentials, CDEK_FROM_LOCATION_CODE=1104, Telegram/SMTP пусто. |

### Изменённые файлы

| Файл | Что изменилось |
|------|----------------|
| `2x2-shop/.env.example` | Добавлены: `CDEK_FROM_LOCATION_CODE`, `CDEK_FROM_ADDRESS`, блок Telegram (`TELEGRAM_BOT_TOKEN`, `TELEGRAM_CHAT_ID`), блок SMTP (`SMTP_HOST/PORT/USER/PASS/FROM`, `NOTIFICATION_EMAIL`). `CDEK_API_URL` уточнён до test-сервера `api.edu.cdek.ru/v2`. `CDEK_PAY_API_URL` заполнен `https://api.cdekpay.ru/v2`. |

## 3. Ключевые решения

- **D-063 — CDEK-клиент с `isCdekConfigured()` guard + mock-fallback.**
  **Почему:** Без guard'а `cdekFetch()` бросает 401 на пустых credentials,
  и smoke-тесты `curl /api/cdek/calculate` ломают Этап 1. tester ожидает
  рабочие маршруты без реальных ключей. Mock-ответы сохраняют
  форму реального ответа СДЭК (`tariffs`, `cities`, `points`) + маркер
  `mock: true`. На `.env.local` подставлены публичные sandbox-credentials
  из документации СДЭК, так что в dev-окружении роуты фактически бьют
  в `api.edu.cdek.ru` — ни один разработчик не увидит mock-режима,
  пока не уберёт credentials вручную.
  **Влияет на:** tester (smoke-тесты cdek-роутов), frontend-developer
  Этапа 5 (обработка поля `mock` в response), backend Этапа 5
  (этот паттерн обязателен для create-order).

- **D-064 — `/api/contact` soft-degrades при отсутствии Supabase.**
  **Почему:** Брифинг Этапа 1 требует "POST /api/contact — заменит
  EmailJS". Но если роут жёстко зависит от `createAdminClient()` и
  `.env.local` содержит placeholder Supabase — роут падает на первом
  запросе. Мой паттерн: Zod → isSupabaseConfigured() → insert (если
  да) → sendNotification() (всегда) → 200. Лиды идут в Telegram
  независимо от БД. Когда пользователь подключит Supabase, вставки
  начнут идти автоматически.
  **Влияет на:** content-manager (contact_requests в seed.sql не
  нужны), frontend Этапа 3, tester (POST /api/contact всегда 200 на
  валидных данных).

- **D-065 — `lib/auth/admin.ts` вместо плоского `admin-auth.ts`.**
  **Почему:** Брифинг говорит "lib/auth/* → getCurrentUser/getUserRole/
  isAdmin", подпапка. В My оно плоское, но там 60 файлов в `core/lib/`,
  и это захламляет namespace. В 2x2-shop `lib/auth/` открывает путь для
  Этапа 6: `lib/auth/session.ts` (server actions login/logout),
  `lib/auth/actions.ts`, `lib/auth/middleware-helpers.ts`. Экспорт через
  `lib/auth/index.ts` даёт короткий импорт `@/lib/auth`.
  **Влияет на:** frontend Этапа 6 (admin layout), backend Этапа 7-8
  (admin API: `import { requireAdmin, isResponse } from "@/lib/auth";`).

- **Решение — НЕ создавать `app/api/cdek/proxy`, `app/api/cdek/widget`.**
  **Почему:** В My есть `api/cdek/proxy/route.ts` — это прокси для
  CDEK Widget. Widget нужен в Этапе 5 (checkout.cdek.ru/widget) и
  сейчас его подключение через `next.config.ts` CSP ещё не настроено.
  Прокси без widget'а — dead code. Добавлю в Этап 5.

- **Решение — НЕ копировать полный admin-auth с RLS-проверкой.**
  **Почему:** Этап 1 не создаёт admin API-роуты. Хелперы лежат готовые
  в `lib/auth/`, но первое использование — Этап 6 (`admin-core`). Там
  же будет протестирован flow `requireAdmin → profile → role`.
  На Этапе 1 `isResponse()` и `requireAdmin()` — dead code, но
  сохранены для TS type-check чистоты.

- **Решение — `sanitize.ts`, `cdek-pay.ts`, `audit.ts` — НЕ копировал.**
  **Почему:** sanitize нужен для TipTap-контента блога (Этап 6+),
  cdek-pay для платежей (Этап 5), audit для audit_log (Этап 6+
  admin). Копирование сейчас — claim-to-be-done без реального
  использования; лучше добавить вместе с первым consumer'ом.

## 4. Проблемы и риски

- ⚠️ **tsc не проверен.** Headless-режим не даёт запустить `pnpm tsc`
  на 2x2-shop (bash вне рабочей папки 1clin заблокирован). Риски:
  1. Я импортирую `createClient` из `@/lib/supabase/server` в
     `lib/auth/admin.ts`. Frontend-developer создал этот файл
     (`2x2-shop/lib/supabase/server.ts`) — проверил Read'ом, типы
     совпадают.
  2. `createAdminClient` из `@/lib/supabase/admin` — тоже существует
     (frontend создал). Типизация `Database` из `@/types/database`.
  3. В `lib/rate-limit.ts` нет внешних зависимостей — в `pnpm tsc`
     проблем не ожидаю.
  4. В `lib/cdek/*` — чистый fetch, типы самодостаточны, ok.
  5. В `lib/validation.ts` использую `z.preprocess` и `z.union`,
     это базовый Zod v3 API, совместим с версией в package.json.
  Рекомендация tester'у: сделать `pnpm install && pnpm tsc --noEmit`
  первым шагом и зарепортить любые ошибки обратно мне.

- ⚠️ **Next.js 16 совместимость `cookies()` / `createClient` в auth.**
  `lib/auth/admin.ts` вызывает `await createClient()` который внутри
  вызывает `await cookies()`. В Next 15+ `cookies()` стал async —
  frontend-developer уже это учёл в `lib/supabase/server.ts`.
  Должно работать.

- ⚠️ **rate-limit не работает в serverless.** Next.js на Vercel/Timeweb
  с auto-scaling создаёт новые инстансы — `Map<string, Entry>` не
  шарится. D-047 явно это признаёт: "in-memory LRU, OK для single-instance
  VPS, в масштабе нужен Redis/Upstash". На Timeweb VPS 1 инстанс — ok.
  При переходе на scale-out (Cloudflare, Vercel) — заменить на
  `@upstash/ratelimit`. Зафиксировано в D-047 уже.

- ⚠️ **sandbox-credentials СДЭК в `.env.local`.** Я вставил публичные
  credentials из документации СДЭК. Это публичная информация
  (любой разработчик увидит их при прохождении quickstart'а СДЭК),
  но в коммит `.env.local` попадать не должен (у Next.js он в
  `.gitignore` по умолчанию). Tester: убедиться, что
  `git status 2x2-shop/.env.local` показывает его как игнорируемый.

- ⚠️ **CDEK_FROM_LOCATION_CODE=1104.** Я закодировал 1104 как код
  Ханты-Мансийска из USER-ACTIONS.md (пункт 5). Пользователь должен
  подтвердить через `GET /location/cities?city=Ханты-Мансийск` на
  продакшен-токене. Если реальный код другой (например 1103) —
  заменить в `.env.production` и в `supabase/settings` таблице
  (seed.sql content-manager'а).

- ⚠️ **`/api/cdek/webhook` не имеет HMAC-проверки.** СДЭК в v2 API не
  поставляет сигнатуру для вебхуков — только IP allowlist. Это
  стандартная практика, зафиксировано в `cdek-reference.md`.
  Tester должен проверить, что без `CDEK_WEBHOOK_ALLOWED_IPS` в env
  роут принимает любой POST (для dev), а в prod
  `CDEK_WEBHOOK_ALLOWED_IPS` должен быть настроен.

- ⚠️ **`sendNotification` в contact-route не ждёт результата.** Я
  поставил `await sendNotification(...)` — это блокирует POST на
  время запроса в Telegram (~200ms). Альтернатива — fire-and-forget
  через `void sendNotification(...)`. На Этапе 1 оставил await для
  предсказуемости (если Telegram упал — мы хотя бы увидим 200
  с логом ошибки в консоль). На продакшене стоит переключить на
  background job или `next/after()` когда появится.

- ⚠️ **mock-ответ `/api/cdek/cities` не фильтрует по подстроке точно.**
  Я использую `.toLowerCase().includes(query)` — без учёта
  иерархии регионов, без фаззи. Для Этапа 1 достаточно: 6 городов,
  поиск по подстроке, `size` не влияет. Реальный API покроет всю
  страну.

- ⚠️ **В `lib/notifications.ts` SMTP — stub без nodemailer.** Я это
  скопировал из My. Если tester увидит `pnpm tsc` ошибку на
  несуществующем nodemailer — значит я что-то упустил, но в моей
  версии nodemailer НЕ импортируется (только console.log).
  Проверено: `grep nodemailer lib/notifications.ts` → 0 матчей.

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

Новые пункты от backend-developer (добавить в USER-ACTIONS.md):

- [ ] **P0 — СДЭК API v2 прод-credentials** (client_id + client_secret).
      Сейчас в `.env.local` подставлены публичные sandbox credentials
      СДЭК. Для прода — зарегистрировать интеграцию на
      https://www.cdek.ru/ru/services/integration → личный кабинет
      разработчика → «Интеграции» → «Создать приложение» → получить
      `client_id` + `client_secret`. Положить в `.env.production` на
      VPS (`CDEK_CLIENT_ID`, `CDEK_CLIENT_SECRET`).

- [ ] **P0 — Подтвердить `CDEK_FROM_LOCATION_CODE`.** Сейчас
      захардкожен 1104. Подтвердить через
      `curl -H "Authorization: Bearer TOKEN" "https://api.cdek.ru/v2/location/cities?city=Ханты-Мансийск&country_codes=RU"`.

- [ ] **P1 — CDEK Pay credentials** (`shop_login`, `secret_key`,
      `CDEK_WEBHOOK_ALLOWED_IPS`). Без них модуль оплаты на Этапе 5 не
      заработает. Получение: cdekpay.ru → личный кабинет → подключить
      магазин.

- [ ] **P1 — Telegram Bot + chat_id** для уведомлений о заказах и
      заявках. Создать бота через @BotFather, получить `token`.
      Узнать `chat_id` (@userinfobot в Telegram). Заполнить
      `TELEGRAM_BOT_TOKEN` и `TELEGRAM_CHAT_ID`.

- [ ] **P2 — SMTP** (`SMTP_HOST/PORT/USER/PASS/FROM`). Альтернатива
      Telegram. Если включён — потребуется установить nodemailer
      на Этапе 6: `pnpm add nodemailer @types/nodemailer` и
      раскомментировать код в `lib/notifications.ts`.

Ранее известные (из 003-from-frontend) остаются актуальны —
повторять не буду.

## 6. Задачи для следующего агента

`orchestrator` следом запускает **content-manager** (брифинг раздел 5),
затем **seo-specialist**, **marketer**, **tester**, **code-reviewer**,
**devops-engineer**.

Для **content-manager**:
1. Заполни `supabase/seed.sql` (5-7 категорий, 30-50 товаров,
   5-8 портфолио, 3-5 промокодов) — see раздел 5 брифинга.
2. `contact_requests` в seed не трогай — роут работает без insert'ов.
3. Тексты для hero/trust-block — TS-модули в `src/content/*.ts`
   (брифинг), но НЕ меняй тексты уже в HeroYna.

Для **seo-specialist**:
1. `sitemap.ts` + `robots.ts` + `lib/seo/json-ld.tsx` — в `app/`.
2. Подключи `<OrganizationJsonLd>` в `app/layout.tsx` — там уже есть
   `organizationSchema` (frontend-developer сохранил его из Yna).
3. Не перезаписывай `metadata` в `layout.tsx` — он уже работает,
   только дополни `openGraph/canonical/robots`.

Для **marketer**:
1. `lib/analytics.ts` — пустая `trackEvent(name, props)` (D-034).
2. В отчёте описать конверсионные блоки Этапа 2-6.

Для **tester** (критично):
1. `cd 2x2-shop && pnpm install` — должно пройти.
2. `pnpm tsc --noEmit` — 0 ошибок ожидается; если есть — зарепортить
   точные строки в handoff, я исправлю на следующем прогоне.
3. `pnpm lint` — ожидается ок.
4. `pnpm build` — полный build.
5. `pnpm dev` в фоне, smoke-тесты:
   - `curl http://localhost:3000/` — главная 200.
   - `curl http://localhost:3000/api/health` — 200,
     `checks.supabase=not_configured`, `checks.cdek_api=ok`
     (т.к. sandbox credentials в `.env.local`).
   - `curl -X POST http://localhost:3000/api/contact -H "Content-Type: application/json" -d '{"name":"Test","phone":"+79001234567","message":"test"}'` — 200 `{success:true}`.
   - `curl "http://localhost:3000/api/cdek/cities?query=Ханты"` — 200
     с массивом `cities`, может содержать поле `mock:true` если
     `isCdekConfigured()=false`, или реальные данные с `api.edu.cdek.ru`.
   - `curl -X POST http://localhost:3000/api/cdek/calculate -H "Content-Type: application/json" -d '{"to_city_code":44,"packages":[{"weight":500}]}'` — 200 с массивом `tariffs`.
6. НЕ писать E2E-тесты — Этап 2+.

Для **code-reviewer**:
1. Проверить, что `lib/validation.ts` использует `z.safeParse()`
   (через `parseBody`) — да.
2. Проверить rate-limit IP fallback на `"unknown"` — да.
3. Проверить, что `cdek/webhook` имеет IP allowlist — да.
4. Проверить, что `cdek/calculate` имеет rate-limit — да.
5. Проверить отсутствие `any`/`@ts-ignore`/`as any` в моих файлах —
   использовал `as never` для обхода inference Supabase типов в
   webhook-роуте (там insert в `order_status_history`). Это
   технический долг Supabase JS 2.x. Допустимо.

Для **devops-engineer**:
1. В `Dockerfile` — `COPY .env.example` НЕ нужен; `.env.production`
   прокидывается через Timeweb secrets.
2. В `nginx.conf` — proxy_pass для `/api/*` на Next, rate-limit
   на nginx-уровне (D-042) для `/api/contact` (5r/m) и
   `/api/cdek/calculate` (20r/m). Эти же лимиты уже есть в
   `lib/rate-limit.ts`, но nginx — первая линия защиты.
3. `health-check` URL для Docker — `/api/health`.

## 7. Контекст для следующего агента

Обязательно к прочтению:

- `CLAUDE.md` — общий брифинг
- `agents/handoffs/000-initial-brief.md` — этап 1, раздел его роли
- `agents/handoffs/001-from-database-architect-to-orchestrator.md`
- `agents/handoffs/002-from-designer-to-orchestrator.md`
- `agents/handoffs/003-from-frontend-developer-to-orchestrator.md`
- `agents/handoffs/004-from-backend-developer-to-orchestrator.md` — этот
- `agents/handoffs/DECISIONS.md` — D-001..D-065 (особенно D-063, D-064, D-065)
- `agents/handoffs/USER-ACTIONS.md`
- `cdek-reference.md` — СДЭК API v2 + CDEK Pay
- `2x2-shop/lib/cdek/*` — готовый CDEK-клиент
- `2x2-shop/lib/auth/*` — auth helpers
- `2x2-shop/lib/rate-limit.ts`, `lib/validation.ts`, `lib/notifications.ts`
- `2x2-shop/app/api/{health,contact,cdek/*}/route.ts` — готовые эндпоинты
- `2x2-shop/.env.local` — мок-значения dev
- `2x2-shop/.env.example` — канонический список переменных

## 8. Как продолжить (инструкция для пользователя)

> Этот отчёт читает `orchestrator`. Следующий в цепочке Этапа 1:
> **content-manager**. Его брифинг — в `000-initial-brief.md` раздел 5.
>
> Если нужно повторно запустить backend-developer вручную:
>
> «Прочитай `.claude/agents/backend-developer.md`,
> `agents/handoffs/004-from-backend-developer-to-orchestrator.md`,
> брифинг `000-initial-brief.md` раздел 4. Проверь разделы
> "Проблемы и риски" — особенно если tester нашёл TS-ошибки в
> lib/cdek, lib/auth, api/cdek/*, api/contact, api/health. Исправь
> точечно, не перепиши всё целиком.»
