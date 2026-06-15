# 04. Справочник API

Все эндпоинты — в `app/api/**` (Next.js Route Handlers). Rate-limit реализован in-process (`lib/rate-limit.ts`, Map по ключу `endpoint:{ip}`) — работает на один инстанс; для кластера нужен Redis. Формы поддерживают идемпотентность через заголовок `X-Idempotency-Key`.

## Сводка лимитов

| Эндпоинт | Метод | Auth | Rate-limit | Идемпотентность |
|----------|-------|------|-----------|-----------------|
| `/api/health` | GET | — | — | — |
| `/api/contact` | POST | — | 5 / 60 сек | да |
| `/api/leads/quote` | POST | — | 5 / 60 сек | да |
| `/api/leads/one-click` | POST | — | 5 / 60 сек | да |
| `/api/promotions/active` | GET | — | 60 / 60 сек | — |
| `/api/upload` | POST | **админ** | 30 / 60 сек | — |
| `/api/cdek/calculate` | POST | — | 20 / 60 сек | — |
| `/api/cdek/cities` | GET | — | 30 / 60 сек | — (кеш 6 ч) |
| `/api/cdek/pvz` | GET | — | 30 / 60 сек | — |
| `/api/cdek/webhook` | POST | HMAC + IP | — | — |
| `/api/orders` | POST/GET | — | — | отключён (410) |

---

## GET /api/health
Проверка живости. Без параметров и лимитов.

**Ответ 200** (`status: "healthy"`) или **503** (`status: "degraded"`):
```json
{ "status": "healthy", "timestamp": "...", "version": "0.1.0", "uptime": 3600.5,
  "checks": { "nextjs": "ok", "database": "ok", "cdek_api": "ok" } }
```
- `database`: `ok` / `not_configured` (нет `DATABASE_URL`) / `error` (запрос `SELECT 1` упал → 503).
- `cdek_api`: `ok`, если заданы `CDEK_CLIENT_ID` + `CDEK_CLIENT_SECRET`.

---

## POST /api/contact
Форма обратной связи → таблица `contact_requests`.

**Тело (JSON):**
```ts
{
  name: string,            // обязателен, ≤200
  email?: string|null,     // валидный email, ≤255
  phone?: string|null,     // ^\+?[78]\d{10}$ (пробелы/скобки чистятся)
  subject?: string|null,   // ≤300
  message: string,         // обязателен, ≤5000
  promoCode?: string|null, // 4–50, [A-Za-z0-9_-]
  pdConsent: true          // обязательно literal(true)
}
```
**Побочные эффекты:** INSERT в `contact_requests` (+ `pd_consent_*`, `idempotency_key`); `sendNotification('contact_form', ...)`.

**Ответ 200:** `{ "success": true, "id": 42, "duplicate": false }` (при повторе с тем же ключом — `duplicate: true`).
**Ошибки:** 429 (лимит), 400 (валидация/JSON), 500 (БД).

---

## POST /api/leads/quote
Заявка на расчёт → таблица `calculation_requests`.

**Тело:**
```ts
{
  product_id?: number|string|null,   // >0
  product_name?: string|null,        // ≤500
  category_id?: number|string|null,  // >0
  customer_name: string,             // обязателен, ≤200
  customer_phone: string,            // обязателен, телефон
  customer_email?: string|null,
  company_name?: string|null,        // ≤300
  comment?: string|null,             // ≤5000
  params?: Record<string,unknown>,   // → JSONB
  attachments?: string[],            // URL, ≤10
  source_url?: string|null,          // ≤2000
  promoCode?: string|null,
  pdConsent: true
}
```
**Побочные эффекты:** INSERT (RETURNING id, request_number); `sendNotification('calc_request_created', ...)`. Если INSERT не вернул id — честная 500 (не ложный success).

**Ответ 200:** `{ "success": true, "request_id": 123, "request_number": "CR-000123" }`.

---

## POST /api/leads/one-click
«Купить в 1 клик» → таблица `leads` (source='one_click').

**Тело:** `{ name, phone, comment?, product_id?, product_name?, page_url?, promoCode?, pdConsent:true }`.
**Особенность:** из `page_url` парсятся `utm_*`; сохраняются `referer`, `user_agent`, `context` (JSONB: product_name+comment).
**Ответ 200:** `{ "success": true, "lead_id": 456 }`.

---

## GET /api/promotions/active
Активные акции для витрины. Кеш `unstable_cache` 60 сек (тег `promotions`), заголовок `Cache-Control: public, max-age=30, s-maxage=60, stale-while-revalidate=60`.

**Ответ 200:** `{ "popup": {...}|null, "list": [{...}] }` (объект `promotion` целиком). При ошибке — `{ popup:null, list:[], error:"..." }` (500).

---

## POST /api/upload
Загрузка медиа в S3. **Требует сессии админа** (`requireAdmin`).

**Тело (multipart/form-data):** `file` (обязателен), `folder` (опц., whitelist: `uploads`/`portfolio`/`blog`/`banners`/`avatars`, default `uploads`).
**Валидация файла:** ≤ 10 МБ; MIME из whitelist `image/jpeg|png|webp|avif`; **проверка magic-bytes** первых 12 байт (защита от подмены расширения); **SVG запрещён** (XSS).
**Ответ 200:** `{ "url": "...", "key": "uploads/<ts>-<rand>.jpg", "bucket": "2x2-media" }`.
**Ошибки:** 401 (нет сессии), 403 (нет прав), 429 (лимит), 400 (размер/тип/magic), 503 (S3 не настроен), 500 (ошибка загрузки).

---

## CDEK-эндпоинты
Если CDEK не настроен (`CDEK_CLIENT_ID`/`SECRET` пусты) — возвращаются заглушки с флагом `"mock": true`. Подробнее — «07. Интеграции».

### POST /api/cdek/calculate
**Тело:** `{ to_city_code: number(>0), packages: [{ weight(g,≥1), length?, width?, height? }], tariff_codes?: number[] }`.
**Поведение:** запрос `/calculator/tarifflist`, fallback на `/calculator/tariff` поштучно; сортировка по `delivery_sum`.
**Ответ 200:** `{ tariffs: [{ tariff_code, tariff_name, delivery_sum, period_min, period_max, mode }], from_city_code, mock }`.

### GET /api/cdek/cities
**Query:** `query` (≥2 символа, ≤100), `size?` (1..50, default 10). Кеш in-process 6 ч (до 500 записей).
**Ответ 200:** `{ cities: [{ code, city, region, sub_region, postal_codes[] }], cached, mock }`.

### GET /api/cdek/pvz
**Query:** `city_code` (число >0, обязателен), `type?` (`PVZ`|`POSTAMAT`|`ALL`, default `PVZ`).
**Ответ 200:** `{ points: [{ code, name, type, address, city, work_time, phones[], latitude, longitude, ... }], mock }`.

### POST /api/cdek/webhook
Вебхук статусов CDEK. **Защита:** (1) IP-allowlist `CDEK_WEBHOOK_ALLOWED_IPS` (если задан); (2) обязателен `CDEK_WEBHOOK_SECRET`; (3) HMAC-SHA256 от raw-body, подпись в заголовке `x-service-sign`/`x-cdek-sign`/`x-signature`, сравнение через `timingSafeEqual`.
**Поведение:** событие логируется и **игнорируется** (таблица `orders` удалена). **Ответ 200:** `{ "ok": true, "ignored": true }`.
**Ошибки:** 403 (IP), 503 (нет секрета), 401 (подпись), 400 (body).

---

## POST/GET /api/orders
Отключён. **POST → 410 Gone** (`«Корзинные заказы отключены...»`), **GET → 405**. Использовать формы расчёта / «1 клик».
