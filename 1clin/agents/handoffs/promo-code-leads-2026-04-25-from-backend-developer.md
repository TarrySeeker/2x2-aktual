# Промокод-маркер на формах заявок — backend + витрина + админка

**Автор:** backend-developer
**Дата:** 2026-04-25
**Репо:** c:\Users\pup\Desktop\2x2\2x2-shop
**Базовая ветка:** main (HEAD до старта: `31e60c4`, после: `206e8a4`)

## Что сделано

Промокод теперь принимается во всех трёх формах заявок витрины
(`QuoteModal`, `OneClickModal`, `/contacts`), сохраняется в БД как
обычный текст в новой колонке `promo_code` и виден менеджеру в
`/admin/leads`. Промокод НЕ даёт автоскидку — это маркер «клиент знает
про акцию X», что соответствует бизнес-модели «только индивидуальный
расчёт». Существующая таблица `promo_codes` (миграция 002) не тронута.

## Коммиты (по одному на часть, как просили)

| # | Hash | Заголовок |
|---|------|-----------|
| 1 | `1956f5c` | `feat(db): migration 016 — promo_code marker on lead/quote/contact tables` |
| 2 | `ce41d16` | `feat(api): accept promoCode on lead, quote and contact endpoints` |
| 3 | `f5b4b1e` | `feat(forms): optional promo code field on quote, one-click and contact forms` |
| 4 | `206e8a4` | `feat(admin/leads): show promo_code badge on recent leads list` |

> Между коммитами 3 и 4 в репо появились два не мои коммита
> (`6f8cac1` + `619bd58`) — другая параллельная работа, которая лежала
> в working tree. Они не пересекаются с моей задачей.

## Изменённые / созданные файлы

### Миграция (commit 1)
- `db/migrations/016_lead_promo_code.sql` — новый файл. `ALTER TABLE
  ... ADD COLUMN IF NOT EXISTS promo_code text` для трёх таблиц,
  partial-индексы `WHERE promo_code IS NOT NULL`, идемпотентно.

### Backend / Zod / API (commit 2)
- `lib/validation.ts` — новый export `promoCodeSchema` (preprocess →
  trim → null on empty, regex `^[A-Za-z0-9_-]{4,50}$`). Поле
  `promoCode` добавлено в `contactSchema`, `oneClickSchema`,
  `calcRequestSchema`.
- `app/api/leads/one-click/route.ts` — INSERT теперь пишет колонку
  `promo_code` (значение из Zod-trim'нутого `input.promoCode ?? null`).
- `app/api/leads/quote/route.ts` — то же самое для
  `calculation_requests`.
- `app/api/contact/route.ts` — то же для `contact_requests`.
- `types/database.ts` — `promo_code: string | null` в трёх Row-типах.
- `tests/unit/api-leads-promo-code.test.ts` — 13 тестов: success/
  missing/trim/cyrillic/length для всех трёх endpoints.

### Витрина (commit 3)
- `components/shop/modals/PromoCodeField.tsx` — новый общий
  компонент. Collapsed-toggle «Есть промокод?» с lucide-Tag, при
  раскрытии — Input с `autoCapitalize="characters"`, max 50, regex
  client-валидация через `validatePromoCode`. Поведение «expanded если
  value уже есть» — для bfcache/back-button.
- `components/shop/modals/QuoteModalClient.tsx` — state + Zod-trim →
  body, добавлен PromoCodeField между comment-блоком и
  PdConsentField. `trackEvent(calc_request_submit, { has_promo_code })`.
- `components/shop/modals/QuoteModal.tsx` (server-обёртка) — fallback
  и `pick(...)` для четырёх ui_strings ключей.
- `components/shop/modals/OneClickModalClient.tsx` — аналогично,
  событие `one_click_submit`.
- `components/shop/modals/OneClickModal.tsx` — fallback'и + ui_strings.
- `components/sections/contacts/ContactFormClient.tsx` — RHF: новое
  поле в FormData, отдельная collapse-секция (без shared-компонента,
  потому что у формы свой стиль input'ов через `inputCls`),
  `register('promoCode', { validate })`.
- `components/sections/contacts/ContactForm.tsx` — fallback'и + ui_strings.

### Админка (commit 4)
- `app/admin/leads/page.tsx` — расширил заглушку: оставил счётчики,
  добавил таблицу «Последние заявки» (UNION ALL по трём таблицам,
  лимит 30, sort `created_at DESC`). Колонка «Промокод» — orange-
  badge `bg-brand-orange/10 text-brand-orange ring-brand-orange/30`
  если поле непустое, иначе «—». Ссылка на `/admin/promos` в шапке.

## API контракт (новое поле)

Во всех трёх POST-ах body теперь принимает опциональное поле:

```json
{
  "...existing fields": "...",
  "promoCode": "VIZIT2026"  // optional, max 50
}
```

**Валидация (server, Zod):**
- пустая строка / отсутствие → null в БД, success;
- trim применяется автоматически;
- regex `^[A-Za-z0-9_-]{4,50}$` (только латиница, цифры, `_`, `-`);
- иначе 400 с `error: "Промокод: только латиница, цифры, _ и -"` или
  `"Промокод слишком длинный"`.

**Endpoints:** `POST /api/leads/quote`, `POST /api/leads/one-click`,
`POST /api/contact`.

## Где админ видит промокод

`/admin/leads` → таблица «Последние заявки» → колонка «Промокод».
Если код введён — виден заметный orange-badge в верхнем регистре.
Иначе — серый дефис. Ссылка «Управлять промокодами →» в шапке секции
ведёт на `/admin/promos`.

## Аналитика

В `trackEvent(calc_request_submit | one_click_submit, ...)` добавлено
поле `has_promo_code: boolean`. Сам код в аналитику НЕ
отправляется (промокоды иногда совпадают с UTM-таргетами или
SEO-keywords — лишний раз не светим). На странице `/contacts` форма
ещё не подключена к `trackEvent(contact_form_submit)` —
существующее ограничение, не относится к этой задаче.

## Что замокано / отложено

- **Применение миграции 016 на прод НЕ выполнено** — по просьбе
  пользователя, только локально через `db/migrations/`. Применит
  кто-то после ручной проверки.
- **Полный список заявок с фильтрами / пагинацией** не делал —
  это вне scope (давний TODO). Сейчас в `/admin/leads` показано
  последние 30 записей.
- **Не сделана** строгая валидация против таблицы `promo_codes` —
  намеренно. Раскрывает список действующих кодов перебором, при
  необходимости можно завести триггер «по INSERT матчить
  promo_code → promo_code_id (FK SET NULL)» в будущей миграции.

## Что НЕ сделано (нужно ли — решает оркестратор/клиент)

1. **Триггер автомэтчинга** `lead.promo_code → promo_codes.id`. Не
   делал, потому что:
   - реальная скидка не применяется (модель индивид. расчёта);
   - пользователь может ввести устаревший/опечатанный код, и
   менеджер всё равно сам решает.
   Если понадобится отчёт «сколько заявок по конкретной акции» —
   можно добавить one-shot триггер или просто сделать SELECT
   `WHERE promo_code = 'X'`.
2. **Отчёт по использованию промокодов** в админке —
   `/admin/promos/[code]/leads` или вкладка «Заявки» в карточке
   промокода. Не делал, дождёмся фактической потребности.
3. **Применение миграции 016 на прод** — отдельная задача
   devops-engineer.

## Регламент-проверки

| Команда | Результат |
|---------|-----------|
| `pnpm typecheck` | clean |
| `pnpm lint` | 0 errors, 65 warnings (все pre-existing) |
| `pnpm test` | **508/508 passed**, в т.ч. 13 новых в `tests/unit/api-leads-promo-code.test.ts` |
| `pnpm build` | success |

## TODO для будущего

- Опционально: report-страница `/admin/reports/promo-codes` с
  агрегатом по `promo_code` (count + topN). Сейчас можно через ad-hoc
  SQL.
- Опционально: ui_strings ключи `form.promo.toggle_label`,
  `form.promo.field_label`, `form.promo.placeholder`,
  `validation.promo_code_invalid` — добавить в seed CMS, чтобы клиент
  мог редактировать через `/admin/content/ui-strings`. Пока работают
  fallback'и из server-обёрток.

## От пользователя

- Применить миграцию 016 на прод (devops через PM2 / docker compose
  exec postgres psql или ручной `psql -f`).
- Опционально решить, нужен ли отчёт «сколько заявок по промокоду X»
  в админке — если да, заведём отдельную задачу.

## Рекомендация о следующем агенте

`tester` — прогнать e2e на трёх формах с пустым/валидным/невалидным
промокодом и проверить badge в `/admin/leads`. Опционально потом
`code-reviewer`.
