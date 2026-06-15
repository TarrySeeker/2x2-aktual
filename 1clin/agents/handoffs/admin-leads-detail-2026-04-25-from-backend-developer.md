# Admin /leads — детальная страница и удаление

**От:** backend-developer
**Кому:** orchestrator
**Дата:** 2026-04-26
**Коммит:** `7eb85f2`
**Деплой:** успешно (https://erfgv.website/admin/leads, контейнер 2x2-app healthy)

---

## Что сделано

### 1. Расширен список заявок `/admin/leads`

Файл: `app/admin/leads/page.tsx` + новый клиентский компонент
`features/admin/components/LeadsListClient.tsx`.

В таблице теперь колонки: **Тип, Имя, Телефон (tel:), Email (mailto:),
Услуга, Комментарий (truncate 60 + tooltip), Промокод, Источник, Статус,
Когда, Открыть**. Добавлен фильтр-радио по типу: все / расчёт / в 1 клик
/ контакты. Каждая строка кликабельна (имя → детальная) + явная кнопка
«Открыть».

SQL UNION ALL расширен — JOIN на `products` для получения
`product_name` (для quote и one-click), извлечение `context->>'comment'`
и `context->>'product_name'` для one-click.

### 2. Детальная страница `/admin/leads/<type>/<id|ref>`

Новый файл: `app/admin/leads/[type]/[id]/page.tsx`.

URL-схема:
- `/admin/leads/quote/CR-000001` — по request_number
- `/admin/leads/quote/3` — или по числовому id
- `/admin/leads/one-click/12`
- `/admin/leads/contact/22`

Содержит ВСЕ поля из БД, разбитые по секциям:
- **Контакты**: имя, телефон (кликабельный `tel:`), email (`mailto:`),
  компания (для quote).
- **Содержание**: услуга, тема, полный текст комментария (без truncate,
  whitespace-pre-wrap), промокод (badge), attachments (список ссылок,
  открываются в новой вкладке), params (JSONB pretty-printed).
- **Менеджер**: ответственный, заметки (если есть).
- **Технические данные**: согласие 152-ФЗ (с датой и версией), source,
  source_url/page_url, referer, UTM, IP клиента, User-Agent (моноширинный
  бокс), Idempotency-Key, ID в БД, номер заявки.

Кнопки в шапке: **Удалить** (красная, с ConfirmDialog) и
**Скопировать данные** (готовит текст с именем/телефоном/email/услугой/
комментарием/промокодом для буфера обмена).

### 3. Удаление заявки

Server action: `features/admin/actions/leads.ts → deleteLeadAction(type, id)`.

- `requireAdmin(["owner", "manager"])` — content редиректится на /admin/blog.
- Whitelist `LEAD_TYPES = ["quote", "one-click", "contact"]` через Zod.
- Имя таблицы из const-mapping `LEAD_TABLES` (никакой динамической
  подстановки из user-input).
- `id` — параметризованный INTEGER через `sql.unsafe(query, [id])`.
- Запись в `audit_log` через RPC `log_admin_action` (action=`lead.delete`).
  Сбой audit НЕ блокирует основное удаление (warn в log).
- `revalidatePath("/admin/leads")` после успеха.

UI: компонент `LeadDeleteButton.tsx` использует существующий
`ConfirmDialog` (variant="danger"). После успеха — `toast.success` +
`router.push("/admin/leads")`.

Bulk-delete и чекбоксы НЕ добавлял (опционально по ТЗ; в реальной
работе менеджер открывает заявку → удаляет одну, лень-юзкейс пустых
spam-заявок решается единичным удалением).

---

## API контракты

### Server actions (`features/admin/actions/leads.ts`)

```ts
deleteLeadAction(
  rawType: unknown,
  rawId: unknown,
): Promise<{ ok: boolean; error?: string }>
```

Принимает `unknown` для совместимости с server-action signature
(параметры из form/JS могут быть любыми). Внутри валидирует через
`z.object({ type: z.enum(LEAD_TYPES), id: z.coerce.number().int().positive() })`.

### Public helpers (`features/admin/api/leads.ts`)

```ts
LEAD_TYPES: readonly ["quote", "one-click", "contact"]
LEAD_TABLES: { quote: "calculation_requests", "one-click": "leads", contact: "contact_requests" }
isLeadType(value: unknown): boolean
getLeadDetail(type: LeadType, id: string): Promise<LeadDetail | null>
deleteLead(type: LeadType, id: number): Promise<number>  // returns deleted count
```

### URL-шаблоны

| URL                                | Что делает                                  |
|------------------------------------|---------------------------------------------|
| `/admin/leads`                     | Список 30 последних + счётчики + фильтр     |
| `/admin/leads/quote/<id-or-ref>`   | Детали заявки на расчёт                     |
| `/admin/leads/one-click/<id>`      | Детали «купить в 1 клик»                    |
| `/admin/leads/contact/<id>`        | Детали из формы /contacts                   |

---

## Permissions matrix

| Действие                              | owner | manager | content |
|---------------------------------------|-------|---------|---------|
| Просмотр списка `/admin/leads`        | ✅    | ✅      | ✅      |
| Просмотр детальной                    | ✅    | ✅      | ✅      |
| Удаление заявки                       | ✅    | ✅      | ❌      |
| (content попадёт на /admin/blog при попытке удалить через прямой POST) |

---

## Безопасность

- **SQL-инъекции**: type — whitelist через `z.enum(LEAD_TYPES)` +
  defence-in-depth `isLeadType()`. Имя таблицы — `const-mapping`
  `LEAD_TABLES` (никогда не из user-input). id — параметризованный
  INTEGER.
- **PII в audit**: пишем только `user_id`, `action='lead.delete'`,
  `table_name`, `record_id` — без old/new data, чтобы PII клиента не
  оставался в логах после удаления.
- **Реактивность кеша**: `revalidatePath("/admin/leads")` сразу после
  успешного DELETE.
- **CSRF**: Next.js Server Actions имеют встроенную защиту.

---

## Тесты

37 новых тестов, 0 регрессий (581/581 проходит):

- `tests/unit/admin-leads-api.test.ts` (15) — `isLeadType`, `LEAD_TABLES`,
  `deleteLead` (whitelist, валидация id, sql.unsafe-параметры),
  `getLeadDetail` для каждого типа и нормализация null-полей.
- `tests/unit/admin-leads-delete-action.test.ts` (22) — happy path для
  каждого типа, permissions matrix (owner/manager/content), защита от
  SQL-инъекции (DROP, кириллица, регистр), валидация id (0/-3/1.5/abc/
  null/undefined), обработка ошибок (DELETE вернул 0, DB-сбой,
  audit-сбой).

```
Test Files  43 passed (43)
     Tests  581 passed (581)
```

---

## Файлы изменены / созданы

**Изменены:**
- `app/admin/leads/page.tsx` — переработан в server-component +
  использует новый клиентский компонент. Расширен SQL (JOIN на products,
  context->>... для one-click).

**Созданы:**
- `app/admin/leads/[type]/[id]/page.tsx` — детальная страница (server).
- `features/admin/api/leads.ts` — `getLeadDetail`, `deleteLead`,
  `LEAD_TABLES`, `isLeadType`.
- `features/admin/actions/leads.ts` — `deleteLeadAction`.
- `features/admin/components/LeadsListClient.tsx` — список с фильтром.
- `features/admin/components/LeadDeleteButton.tsx` — кнопка + ConfirmDialog.
- `features/admin/components/LeadCopyButton.tsx` — кнопка «Скопировать».
- `tests/unit/admin-leads-api.test.ts` — unit-тесты api/leads.
- `tests/unit/admin-leads-delete-action.test.ts` — unit-тесты action.

---

## Регламент

- ✅ TypeScript strict — `pnpm typecheck` зелёный
- ✅ `pnpm lint` для всех новых файлов — 0 errors
- ✅ `pnpm test` — 581/581 passed
- ✅ `pnpm build` — успешно, новый роут `/admin/leads/[type]/[id]`
  зарегистрирован
- ✅ Один коммит `feat(admin): lead detail view and delete` (`7eb85f2`)
- ✅ Существующее отображение списка не сломано — расширено
- ✅ Без новых миграций (все нужные поля БД уже были после 006/016)

---

## Технические заметки

1. **`ref` — зарезервированное имя в React 19.** ESLint
   `react-hooks/refs` ругается на любой `obj.ref` в render. Поэтому
   использую `refNumber` в `LeadDetail` и в props компонентов, и
   `ref_number` как алиас в SQL для `request_number`/`lead_number`.

2. **Nested sql-template-literals (`WHERE ${sql\`...\`}`)** убраны из
   `getCalcRequest`/`getOneClickLead` — они работают в продакшн-postgres-js,
   но ломают наш test-mock (`mockSql`) и менее читаемы. Заменены на
   две отдельные SELECT-ветки в зависимости от формата id.

3. **Audit-сбой не блокирует удаление.** Если `log_admin_action` упал
   (например, БД заблокировала запись в audit_log), мы всё равно
   считаем DELETE успешным и логируем warn — деструктивная операция
   уже выполнена, повтор её не сделать.

---

## Деплой

```
[7eb85f2] → tar (49.8 MB) → scp → erfgv.website
2x2-app: Recreated → Started → Up 30 seconds (healthy)
HTTP /admin/leads → 307 redirect to /admin/login (auth работает)
```

---

## Что требует пользователя

1. Открыть https://erfgv.website/admin/leads (войти как admin).
2. Убедиться что таблица расширена и фильтр по типу работает.
3. Кликнуть тестовую заявку CR-000001 → откроется детальная.
4. Нажать «Удалить» → должна появиться модалка → подтвердить → редирект
   на список с toast «Заявка CR-000001 удалена». Проверить что её там
   больше нет.

Тестовые заявки сам не удалял (по ТЗ).

## Рекомендация о следующем агенте

`tester` — для UI-проверки в реальном браузере (Playwright / ручная QA
по чек-листу выше). Также можно подключить `frontend-developer` для
полировки визуала детальной страницы (если клиент попросит).
