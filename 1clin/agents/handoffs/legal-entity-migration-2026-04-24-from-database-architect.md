# Отчёт о передаче работ

**От агента:** `database-architect`
**Кому:** `orchestrator` → `frontend-developer`
**Дата:** 2026-04-24
**Этап проекта:** точечная правка — юр. реквизиты в `site_settings`

---

## 1. Что сделано

- Создана новая миграция `db/migrations/008_legal_entity.sql` — идемпотентная (`ON CONFLICT (key) DO NOTHING`), вставляет ключ `legal_entity` в `site_settings` с пустыми дефолтами. Номер 008 был свободен (последняя — 007_promotions_dedup.sql).
- Обновлён seed `db/seed_cms.sql`: в секцию дефолтов `site_settings` добавлен блок `legal_entity` с теми же пустыми полями. Это гарантирует, что на свежесозданной БД без применения отдельной миграции ключ всё равно появится.
- Обновлена Zod-схема `features/admin/schemas/site-settings.ts`: добавлены `legalEntitySettingSchema` и запись `legal_entity` в `SITE_SETTING_SCHEMAS`. Теперь `updateSiteSettingAction('legal_entity', …)` автоматически валидирует входящие данные.
- Для ИНН/ОГРН/КПП/БИК/расчётного счёта сделан helper `digitsOrEmpty(exact[], label)` — принимает пустую строку либо строку цифр фиксированной длины (10/12, 13/15, 9, 20, 9). Пустой ввод допустим, клиент может сохранить форму без реквизитов.
- `pnpm typecheck` — чисто. `pnpm lint --quiet` — чисто. `pnpm vitest run tests/unit/admin-settings-schemas.test.ts` — 47/47 тестов зелёные (существующих тестов на `legalSettingsSchema` из старой key-value таблицы `settings` не затронул).

## 2. Артефакты (созданные/изменённые файлы)

| Файл | Что в нём |
|------|-----------|
| `db/migrations/008_legal_entity.sql` | **НОВЫЙ.** Идемпотентная вставка ключа `legal_entity` в `site_settings`. |
| `db/seed_cms.sql` | +15 строк: блок `('legal_entity', {...})` в общем INSERT, перед `ON CONFLICT (key) DO NOTHING`. |
| `features/admin/schemas/site-settings.ts` | +33 строки: helper `digitsOrEmpty`, `legalEntitySettingSchema`, запись в `SITE_SETTING_SCHEMAS`. |

Не тронул:
- `features/admin/actions/site-settings.ts` — уже маршрутизирует по `SITE_SETTING_SCHEMAS[key]`, новый ключ подхватится автоматически.
- `lib/data/settings.ts` — работает с произвольным key/JSONB, правки не нужны.
- `types/database.ts` — `site_settings.value: Json` (generic JSONB), типа легал-объекта там нет и не должно быть.
- `features/admin/schemas/settings.ts` — там отдельный `legalSettingsSchema` для **старой** key-value таблицы `settings` (store_*). Не путать, не объединять.

## 3. Ключевые решения

- **Решение:** Хранить юр. данные одним JSONB-блоком `legal_entity`, а не плоскими ключами `legal_name` / `inn` / `ogrn` / …
  **Почему:** 1) Соответствует ТЗ пользователя («добавь аналогично `legal_entity` JSONB»). 2) Согласуется со стилем остальных ключей `site_settings` (`contacts`, `socials`, `business_hours` — тоже JSONB-объекты). 3) Одна вставка, один `updateSiteSettingAction`, одна форма — меньше boilerplate.

- **Решение:** Все поля — пустые строки по умолчанию, не `NULL`.
  **Почему:** React Hook Form требует controlled input'ы. Пустая строка = input просто пустой, форма не ругается на `undefined → ""` transition. При валидации Zod через `.default("")` `undefined` превращается в `""`.

- **Решение:** Для цифровых полей (ИНН/ОГРН/КПП/БИК/р/с) — пустая строка ИЛИ строка цифр точной длины.
  **Почему:** 1) ТЗ: "опционально". 2) Чтобы нельзя было сохранить мусор вроде `"123"` в ИНН. 3) Длины взяты из реалий РФ: ИНН 10 (ЮЛ) / 12 (ИП), ОГРН 13 / ОГРНИП 15, КПП 9, р/с 20, БИК 9. Частичный ввод блокируется Zod'ом — форма покажет ошибку.

- **Решение:** НЕ хардкодить реальные реквизиты в seed/миграции.
  **Почему:** 1) Требование пользователя. 2) У клиента пока нет ИНН/ОГРН (поле помечено ⏳ в `CLAUDE.md`). 3) Клиент заполнит через `/admin/content/settings` после получения учредительных документов.

- **Решение:** Не трогать права в `updateSiteSettingAction` — оставил `requireAdmin()` с дефолтом `[owner, manager]`.
  **Почему:** ТЗ просит «UPDATE только для role=owner/manager/content», но это вся таблица `site_settings`. Открывать всю таблицу роли `content` ради одного поля — небезопасно (content сможет менять контакты, телефоны, SEO и др.). Если нужно дать content-у доступ именно к `legal_entity` — это отдельная доработка: либо добавить список «разрешённых content'у ключей» в экшен, либо выделить отдельный экшен `updateLegalEntityAction`. Пометил как задачу backend-developer'а, если клиент подтвердит такой сценарий.

- **Решение:** RLS-политики не добавлял.
  **Почему:** Проект на чистом self-hosted Postgres (`db/README.md` явно: «Без RLS, без storage.buckets: безопасность реализована в Server Actions через `requireAdmin()`»). Миграции 002/004/006 тоже без RLS. Авторизация на чтение — через сервер-компоненты (fetch идёт с сервера, клиент не имеет прямого доступа к БД). Авторизация на запись — через Server Action `updateSiteSettingAction`, где `requireAdmin()` уже стоит.

## 4. Проблемы и риски

- ⚠️ В проекте сосуществуют две таблицы с близким смыслом:
  - `settings` (старая key-value) — схема `features/admin/schemas/settings.ts`, где уже есть `legalSettingsSchema` (legal_name/legal_inn/legal_ogrn/legal_address). Используется старой страницей `SettingsPageClient.tsx`.
  - `site_settings` (новая, миграция 006) — схема `features/admin/schemas/site-settings.ts`, куда я добавил `legal_entity`. Используется новой `SiteSettingsPageClient.tsx`.

  Я не объединял/удалял старую — это вне скоупа задачи. Но frontend-developer должен понимать, что настоящие юр. реквизиты теперь живут в `site_settings.legal_entity`, а старый блок «Юр. лицо» в `SettingsPageClient.tsx` (если он есть) — legacy, его отрисовывать на `/privacy`/в футере НЕ нужно.

- ⚠️ Пустое ОГРН vs ОГРНИП: в одной строке `13 или 15` — валидатор примет обе длины. Это ок для данных, но в админке UI можно показать подсказку «ОГРН для ЮЛ — 13 цифр, ОГРНИП для ИП — 15».

- ⚠️ `updated_by` при применении миграции 008 руками = `NULL` (потому что INSERT в миграции без юзер-контекста). При последующем редактировании через админку заполнится корректно. Это не баг, отражает реальную историю: «создано системой».

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

- [ ] Подтвердить юр. реквизиты компании (когда будут на руках учредительные документы): `legal_name`, `inn`, `ogrn`, опционально `kpp`, `legal_address`, `ceo_name`, банковские реквизиты. Вписать в `/admin/content/settings` → новая вкладка «Реквизиты» (её должен создать frontend-developer, см. ниже).
- [ ] Решить, должен ли **контент-менеджер** (`role=content`) иметь доступ к редактированию юр. реквизитов. Сейчас — нет (только owner/manager). Если да — backend-developer разрешит этот ключ отдельно.

## 6. Задачи для следующего агента

### Для `frontend-developer` (приоритет)

1. Добавить в `features/admin/components/SiteSettingsPageClient.tsx` новую вкладку `legal` (иконка `Building2` или `FileBadge` из lucide-react):
   - Расширить `TABS` массив: `{ key: "legal", label: "Реквизиты", icon: Building2 }`.
   - Расширить `SiteSettingsBundle` интерфейс полем `legal_entity: { legal_name?: string; inn?: string; ogrn?: string; kpp?: string; legal_address?: string; actual_address?: string; ceo_name?: string; bank_account?: string; bank_name?: string; bik?: string; }`.
   - Написать компонент `LegalEntityForm` по образцу `ContactsForm`: 10 полей в grid-е 2 колонки, schema = `legalEntitySettingSchema` (импорт уже доступен), submit через `updateSiteSettingAction("legal_entity", data)`.
   - Для ИНН/ОГРН/КПП/БИК/р/с: `inputMode="numeric" pattern="\d*"` — чтобы на мобильных открывалась цифровая клавиатура.
2. Обновить `app/admin/content/settings/page.tsx`:
   - В `DEFAULTS` добавить `legal_entity: { legal_name: "", inn: "", ogrn: "", kpp: "", legal_address: "", actual_address: "", ceo_name: "", bank_account: "", bank_name: "", bik: "" }`.
   - В `bundle` прочитать `map.get("legal_entity") ?? DEFAULTS.legal_entity`.
3. Использовать реквизиты на публичных страницах:
   - **Футер** (`components/layout/Footer.tsx`): если `legal_name` + `inn` заполнены — отрисовать мелким шрифтом внизу блок «ООО "…" · ИНН …».
   - **Страница `/privacy`**: заменить плейсхолдер реквизитов на чтение `getSettingValue<LegalEntity>("legal_entity", {...defaults})`.
   - (опционально) **Договор/оферта**, если появится раздел.

### Для `backend-developer` (если понадобится)

4. Если пользователь подтвердит, что `content`-менеджер должен редактировать юр. данные — в `features/admin/actions/site-settings.ts` добавить whitelist ключей: `const CONTENT_ALLOWED_KEYS = new Set(["legal_entity"])` и если `profile.role === "content" && !CONTENT_ALLOWED_KEYS.has(key)` — вернуть 403.

## 7. Контекст для следующего агента

- `CLAUDE.md` — общий брифинг (см. статус ИНН/ОГРН — ⏳).
- `agents/handoffs/legal-entity-migration-2026-04-24-from-database-architect.md` — этот файл.
- `db/migrations/008_legal_entity.sql` — SQL миграции.
- `features/admin/schemas/site-settings.ts` — Zod-схема (см. `legalEntitySettingSchema`).
- `features/admin/components/SiteSettingsPageClient.tsx` — образец форм для других ключей `site_settings`.
- `db/README.md` — почему RLS нет и авторизация делается в Server Actions.

## 8. SQL миграции (для копирования в отчёт оркестратора)

```sql
-- 008_legal_entity.sql (идемпотентна, можно прогонять повторно)
BEGIN;

INSERT INTO site_settings (key, value) VALUES
  ('legal_entity', $$
    {
      "legal_name":     "",
      "inn":            "",
      "ogrn":           "",
      "kpp":            "",
      "legal_address":  "",
      "actual_address": "",
      "ceo_name":       "",
      "bank_account":   "",
      "bank_name":      "",
      "bik":            ""
    }
  $$::jsonb)
ON CONFLICT (key) DO NOTHING;

COMMIT;
```

## 9. Zod-схема (diff)

До — в `SITE_SETTING_SCHEMAS` было 6 ключей. После добавлены:

```ts
// helper для цифровых полей — пустая строка ИЛИ строка цифр точной длины
const digitsOrEmpty = (exact: number[], label: string) =>
  z
    .string()
    .max(40)
    .optional()
    .default("")
    .refine(
      (v) => {
        if (!v) return true;
        if (!/^\d+$/.test(v)) return false;
        return exact.includes(v.length);
      },
      {
        message: `${label}: ожидаются только цифры, длина ${exact.join(" или ")}`,
      },
    );

export const legalEntitySettingSchema = z.object({
  legal_name:     z.string().max(300).optional().default(""),
  inn:            digitsOrEmpty([10, 12], "ИНН"),
  ogrn:           digitsOrEmpty([13, 15], "ОГРН/ОГРНИП"),
  kpp:            digitsOrEmpty([9], "КПП"),
  legal_address:  z.string().max(500).optional().default(""),
  actual_address: z.string().max(500).optional().default(""),
  ceo_name:       z.string().max(200).optional().default(""),
  bank_account:   digitsOrEmpty([20], "Расчётный счёт"),
  bank_name:      z.string().max(200).optional().default(""),
  bik:            digitsOrEmpty([9], "БИК"),
});

export const SITE_SETTING_SCHEMAS = {
  contacts:       contactsSettingSchema,
  business_hours: businessHoursSettingSchema,
  socials:        socialsSettingSchema,
  stats:          statsSettingSchema,
  seo_defaults:   seoDefaultsSettingSchema,
  pd_consent:     pdConsentSettingSchema,
  legal_entity:   legalEntitySettingSchema,  // ← новое
} as const satisfies Record<string, z.ZodTypeAny>;
```

## 10. Команды для применения (идемпотентные)

### Локально (Docker Compose dev)

```bash
# Применить только новую миграцию к работающей БД:
docker compose -f compose.dev.yml exec db \
  psql -U postgres -d shop2x2 -f /docker-entrypoint-initdb.d/migrations/008_legal_entity.sql

# Или через apply-migrations.sh (если есть в проде):
docker compose exec app sh /app/scripts/apply-migrations.sh
```

### На проде (erfgv.website, VPS)

```bash
# 1. Забрать код с нужной веткой/коммитом.
# 2. Применить миграцию через psql (напрямую к postgres контейнеру):
docker compose -f compose.prod.yml exec -T db \
  psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" < db/migrations/008_legal_entity.sql

# Проверка:
docker compose -f compose.prod.yml exec db \
  psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" \
  -c "SELECT value FROM site_settings WHERE key='legal_entity';"
```

### Повторный прогон

Безопасен. `ON CONFLICT (key) DO NOTHING` + пустые дефолты => если ключ уже есть (с заполненными клиентом данными) — повторный прогон его не перезатрёт.

## 11. Примечания для frontend-developer (что именно передавать в форму)

Структура payload для `updateSiteSettingAction("legal_entity", payload)`:

```ts
type LegalEntityPayload = {
  legal_name:     string;  // "ООО \"Рекламное агентство 2х2\"" или ""
  inn:            string;  // "1234567890" (10) или "123456789012" (12) или ""
  ogrn:           string;  // "1234567890123" (13) или "123456789012345" (15) или ""
  kpp:            string;  // "123456789" (9) или ""
  legal_address:  string;  // "628011, ХМАО-Югра, г. Ханты-Мансийск, ул. Парковая 92 Б" или ""
  actual_address: string;  // "628011, …" или ""
  ceo_name:       string;  // "Иванов Иван Иванович" или ""
  bank_account:   string;  // "40702810000000000000" (20) или ""
  bank_name:      string;  // "ПАО Сбербанк" или ""
  bik:            string;  // "044525225" (9) или ""
};
```

Все поля строго `string` (не `string | undefined | null`) — форма пишет пустую строку вместо отсутствующего значения. Валидация:
- Длина до 300/500/200 символов (Zod max, форма должна отсечь на UI `maxLength`).
- Цифровые поля — только цифры точной длины. Для удобства ввода использовать `inputMode="numeric" pattern="\d*" maxLength={N}`.

Чтение в сервер-компонентах:

```ts
import { getSettingValue } from "@/lib/data/settings";

const legal = await getSettingValue("legal_entity", {
  legal_name: "", inn: "", ogrn: "", kpp: "",
  legal_address: "", actual_address: "",
  ceo_name: "", bank_account: "", bank_name: "", bik: "",
});

// В футере:
if (legal.legal_name && legal.inn) {
  // рендерим блок реквизитов
}
```
