# P0-фикс: `/api/leads/quote` теряет записи

**От:** backend-developer
**Дата:** 2026-04-25
**Severity:** P0 (production data loss)
**Статус:** ИСПРАВЛЕНО, задеплоено в прод, проверено end-to-end

---

## TL;DR

Все заявки на расчёт через `/api/leads/quote` молча терялись из-за
несовместимости типа: код передавал `attachments` через `sql.json(...)`,
но колонка БД — `TEXT[]`. INSERT падал, ошибка глоталась `console.warn`,
клиенту возвращался ложный `success: true`. Исправлено заменой на
`sql.array(value, 1009)` + защита от silent loss (500 при сбое INSERT) +
регрессионный тест.

После деплоя — POST вернул 200, в БД создалась запись `id=1, CR-000001`.
Это **самая первая** запись в `calculation_requests` за всё время —
подтверждает что баг был с момента запуска прода.

---

## Точная диагностика

**Файл:** `app/api/leads/quote/route.ts`

**Что было (строка 104):**
```ts
${sql.json(attachments as unknown as Parameters<typeof sql.json>[0])},
```

**Схема БД** (`db/migrations/002_schema.sql:222`):
```sql
attachments TEXT[] NOT NULL DEFAULT '{}',
```

**Postgres ошибка** (SQLSTATE 42804):
```
column "attachments" is of type text[] but expression is of type jsonb
```

**Что усугубляло баг:**
1. `catch` ловил эту ошибку и логгировал через `console.warn` (низкий уровень).
2. После `catch` код падал в неветвление: `requestId = null`, но дальше
   функция спокойно отдавала клиенту `{ success: true, request_id: null }`.
3. Клиентский код смотрит только `success`, поэтому пользователь видел
   «спасибо, заявка принята», менеджер ничего не получал, в БД пусто.

Идемпотентность как раз работала корректно — если бы кто-то отправил
дважды один Idempotency-Key, второй POST вернул бы duplicate. Но первый
INSERT всё равно никогда не проходил.

## Почему `sql.json` для `params` (JSONB) — ОК, а для `attachments` (TEXT[]) — нет

`params JSONB NOT NULL DEFAULT '{}'::jsonb` — для него `sql.json(value)`
правильный способ. postgres-js обёртывает значение в `JSON.stringify` и
говорит Postgres'у «это JSON».

Для массивов Postgres `text[]/bigint[]/...` нужен **другой** механизм —
`sql.array(value, oid)`. OID для `text[]` = **1009** (есть в pg_type).
Этот же паттерн уже используется в `features/admin/api/promos.ts:92` для
`bigint[]` (OID 1016) — так что я следовал существующей конвенции.

## Что изменил

### 1. `app/api/leads/quote/route.ts`

```diff
-    const attachments = (input.attachments ?? []) as unknown[];
+    // attachments — это TEXT[] в БД (см. db/migrations/002_schema.sql:222),
+    // массив URL-строк (Zod гарантирует z.array(z.string().url())).
+    // Передаём через sql.array(value, 1009) — postgres OID для `text[]`.
+    // НЕЛЬЗЯ использовать sql.json() — это сериализует в JSONB и ломает
+    // INSERT (column "attachments" is of type text[] but expression is of
+    // type jsonb), из-за чего раньше все заявки молча терялись.
+    const attachments = (input.attachments ?? []) as string[];
...
-        ${sql.json(attachments as unknown as Parameters<typeof sql.json>[0])},
+        ${sql.array(attachments, 1009)},
...
-    console.warn("[api/leads/quote] DB insert failed:", err);
+    insertFailed = true;
+    console.error("[api/leads/quote] DB insert failed:", err);
   }
+
+  // Если INSERT не прошёл и id не получен — возвращаем 500, а не ложный
+  // success. Иначе клиент думает что заявка принята, а её нет в БД, и
+  // менеджер никогда о ней не узнает (это и был исходный P0-баг).
+  if (insertFailed || requestId === null) {
+    return NextResponse.json(
+      { error: "Не удалось сохранить заявку. Попробуйте позже." },
+      { status: 500 },
+    );
+  }
```

### 2. `tests/mocks/db.ts`
Добавил `mockSql.array` (по аналогии с `mockSql.json`) — теперь моки
поддерживают `sql.array` для unit-тестов.

### 3. `tests/unit/api-leads-quote-attachments.test.ts` — новый
7 регрессионных кейсов:
- attachments идут через `sql.array(value, 1009)`, не `sql.json` — проверяется через mock.
- Пустой массив (default из Zod) тоже использует `sql.array`.
- attachments URL'ы НЕ должны попадать в `sql.json` (защита от регрессии).
- Эмуляция исходной ошибки `42804` → ответ 500, не ложный success.
- Пустой RETURNING → 500.
- Happy path → 200 с request_id и request_number.
- Идемпотентность по Idempotency-Key → duplicate без второго INSERT.

## Что НЕ трогал (по ограничениям задачи)

- `app/api/leads/one-click/route.ts` — там `context JSONB`, `sql.json` корректен.
- `app/api/contact/route.ts` — нет TEXT[] колонок, всё ОК.
- Схему `calculation_requests` (миграция не нужна — фикс на стороне INSERT).
- `lib/validation.ts` `calcRequestSchema` — Zod уже правильно валидирует
  `attachments: z.array(z.string().url()).max(10).default([])`.

## Проверки локально

| Команда       | Результат                          |
|---------------|-------------------------------------|
| `pnpm typecheck` | passed (0 errors)               |
| `pnpm lint`   | 0 errors (65 warnings — все pre-existing, не мои) |
| `pnpm test`   | **521 tests passed**, в т.ч. 7 новых регрессионных + 13 старых leads-promo + 10 pd-consent |
| `pnpm build`  | passed                              |

## Деплой

Коммит: **`a3d2f0d`** — `fix(api): quote leads attachments type mismatch`

Workflow:
```
git archive HEAD -o /tmp/2x2-deploy.tar  →  scp deploy@130.49.129.65
ssh: tar -xf, восстановить .env, docker compose build app, up -d app
```

Контейнеры после деплоя:
```
2x2-app        Up 3 minutes (healthy)
2x2-caddy      Up 24 hours
2x2-postgres   Up 24 hours (healthy)
2x2-minio      Up 24 hours (healthy)
```

## End-to-end проверка на проде

### 1. POST из задачи

```bash
curl -sS -X POST https://erfgv.website/api/leads/quote \
  -H 'Content-Type: application/json' \
  -H 'Idempotency-Key: test-quote-fix-001' \
  -d '{"customer_name":"Тест Quote","customer_phone":"+79998887766","pdConsent":true,"promoCode":"TESTQUOTE"}'
```

**Ответ:** `200 OK`
```json
{"success":true,"request_id":"1","request_number":"CR-000001"}
```

### 2. Запись в БД

```sql
SELECT id, request_number, customer_name, customer_phone, promo_code, attachments,
       params, idempotency_key, created_at
FROM calculation_requests ORDER BY created_at DESC LIMIT 3;
```

| id | request_number | customer_phone | promo_code | attachments | idempotency_key     | created_at                    |
|----|----------------|----------------|------------|-------------|---------------------|-------------------------------|
| 1  | CR-000001      | +79998887766   | TESTQUOTE  | `{}`        | test-quote-fix-001  | 2026-04-25 13:06:09.318374+00 |

**Это id=1** — auto-increment начался с 1, что подтверждает: до фикса
ни одна заявка не сохранялась, баг был с момента запуска прода.

### 3. Идемпотентность

Повторный POST с тем же ключом → `200`:
```json
{"success":true,"duplicate":true,"request_id":"1","request_number":"CR-000001"}
```

### 4. attachments как массив URL

```bash
curl ... -d '{"customer_name":"...","attachments":["https://erfgv.website/2x2-media/test1.pdf","https://erfgv.website/2x2-media/test2.png"],...}'
```
→ `id=2, CR-000002`, `array_length(attachments, 1) = 2`,
`{https://erfgv.website/2x2-media/test1.pdf,https://erfgv.website/2x2-media/test2.png}`.

## Что осталось почистить (P1, не блокирует)

1. **Тестовые заявки в проде.** id=1 (TESTQUOTE) и id=2 (тест с
   attachments) — это мои curl-вызовы. Менеджер должен их игнорировать
   или удалить через `DELETE FROM calculation_requests WHERE id IN (1,2)`.
   Не делаю сам — это destructive, по auto-mode rules требует подтверждения.

2. **Аналогичный аудит других INSERT'ов с TEXT[]/JSONB.** Я искал по
   `sql.json(`/`sql.array(` — больше mismatch'ей не нашёл. Колонки
   `tags TEXT[]` (blog_posts), `images TEXT[]` (products, portfolio_works)
   передаются как простой `${data.tags ?? []}` — postgres-js справляется
   через type-inference. Это работает, но менее надёжно чем явный
   `sql.array(..., 1009)`. В рамках текущей задачи не трогаю.

3. **Раздел `/admin/leads`** — server-rendered с `await sql` без явного
   `force-dynamic`, но Next.js по дефолту SSR при каждом запросе для
   async pages. Менеджер увидит новые заявки сразу. Если будет нужен
   мгновенный refresh после POST — добавить `revalidatePath('/admin/leads')`
   в quote-роуте (минорное улучшение).

## Что замокано

Ничего. Все тесты используют моки `sql` (это норма для unit-тестов),
e2e-проверка — реальный prod (POST на `https://erfgv.website`, чтение
из реального Postgres).

## Требуется от пользователя

1. **Удалить тестовые заявки** (id=1, id=2) из `calculation_requests` —
   либо через админку, либо SQL. Они с `customer_name="Тест Quote"`.
2. (Опционально) **Уведомить менеджера**, что с этого момента заявки
   через калькулятор/форму расчёта снова работают.

## Рекомендация о следующем агенте

`code-reviewer` — пусть глянет diff на предмет других похожих
type-mismatch'ей в проекте (особенно если будут добавляться ещё text[]/
jsonb колонки). Также можно проверить, не маскирует ли где-то ещё
`console.warn` критичные ошибки под `success: true`.

После этого — `tester` для e2e-теста полного flow «форма расчёта на
сайте → отображение в /admin/leads».

## Файлы

- `app/api/leads/quote/route.ts` — фикс
- `tests/mocks/db.ts` — добавлен `mockSql.array`
- `tests/unit/api-leads-quote-attachments.test.ts` — новый, 7 кейсов
- Коммит: `a3d2f0d`
