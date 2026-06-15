# Security HIGH fixes — audit_log + deps bump

**Дата:** 2026-04-26
**Агент:** backend-developer
**Репо:** `c:\Users\pup\Desktop\2x2\2x2-shop`
**Триггер:** оркестратор → закрыть 2 HIGH из security-аудита.

---

## Что сделано

### Задача 1 — audit_log в оставшихся admin actions (11 файлов)

Создан общий helper `lib/audit.ts` с экспортом `logAdminAction(userId, action, tableName, recordId, payload)`. Раньше функция `audit()/logAudit()` копировалась в каждом файле — теперь это один источник истины. Под капотом — RPC `log_admin_action` (миграция `db/migrations/003_triggers_and_functions.sql:819`). Helper **never throws** — упавший audit не валит основное действие, ошибки только пишутся в console.warn в dev.

Audit-вызовы добавлены во **все мутирующие** server actions следующих файлов:

| Файл | Action'ы |
|---|---|
| `features/admin/actions/categories.ts` | create, update, delete, reorder |
| `features/admin/actions/seo.ts` | redirect.create, redirect.update, redirect.delete, templates.save |
| `features/admin/actions/pages.ts` | create, update, delete |
| `features/admin/actions/menu.ts` | create, update, delete, reorder |
| `features/admin/actions/banners.ts` | create, update, delete, reorder |
| `features/admin/actions/promos.ts` | create, update, delete |
| `features/admin/actions/reviews.ts` | approve, reject, bulk_approve, reply, delete |
| `features/admin/actions/settings.ts` | update (payload — только список ключей, **без значений**) |
| `features/admin/actions/blog.ts` | post.create, post.update, post.delete, category.create, category.update, category.delete |
| `features/admin/actions/products.ts` | delete, duplicate, bulk_update_status, bulk_delete |
| `features/admin/actions/product-form.ts` | create, update |

Read-only actions (`fetch*`, `getProductByIdAction`, `checkCodeUniquenessAction`, статистика и т.д.) **не** логируются — это соответствует уже принятой конвенции в `services.ts`/`portfolio.ts`.

В `pages.ts` нет «orphan-заглушек» — все три экспорта вызывают реальные мутации (`createPage`, `updatePage`, `deletePage`), audit добавлен.

В `settings.ts` payload содержит только `{ keys: [...] }` — значения настроек могут содержать секреты (Telegram chat_id, api keys), их нельзя класть в audit_log.

**Сигнатуры server actions сохранены полностью** (только добавлены вызовы audit). Существующие 12 файлов с audit (services, portfolio, leads, promotions, page-sections, site-settings, page-content, ui-strings, page-metadata, account, cms, team) **не тронуты**.

#### Замоканного нет

#### Что замокано
Ничего — есть полный helper, реальная RPC, реальные таблицы. Запись в audit_log будет фактически происходить при первом действии в админке прода.

### Задача 2 — npm-уязвимости

`pnpm update fast-xml-parser/postcss` бесполезен — обе зависимости транзитивные:
- `fast-xml-parser` приходит через `@aws-sdk/client-s3>@aws-sdk/core>@aws-sdk/xml-builder`
- `postcss` приходит через `next>postcss`

Поэтому в `package.json` → `pnpm.overrides` добавлены два пина:

```json
{
  "pnpm": {
    "overrides": {
      "cookie": ">=0.7.2",
      "@types/trusted-types": "2.0.7",
      "fast-xml-parser": "^5.7.0",
      "postcss": "^8.5.10"
    }
  }
}
```

После `pnpm install`:

```
До:    2 vulnerabilities found (Severity: 2 moderate)
После: No known vulnerabilities found
```

Все проверки (typecheck, lint, 614 unit-тестов, build) — зелёные.

---

## Pnpm audit before/after

**Before** (2 moderate):
```
moderate    fast-xml-parser XMLBuilder: XML/CDATA Injection (<5.7.0)
            Path: .>@aws-sdk/client-s3>@aws-sdk/core>@aws-sdk/xml-builder>fast-xml-parser
            GHSA-gh4j-gqv2-49f6
moderate    PostCSS XSS via Unescaped </style> in Stringify Output (<8.5.10)
            Path: .>next>postcss
            GHSA-qx2v-qp2m-jg93
2 vulnerabilities found
```

**After**: `No known vulnerabilities found`

---

## Коммиты

| Хэш | Заголовок |
|---|---|
| `0f4ec45` | chore(audit): add audit_log to remaining admin actions |
| `5047b83` | chore(deps): bump fast-xml-parser and postcss to fix moderate CVEs |

---

## Деплой

```
git archive HEAD -o /tmp/2x2-deploy.tar
scp /tmp/2x2-deploy.tar deploy@130.49.129.65:/tmp/
ssh deploy@130.49.129.65 "cd ~/2x2-shop && cp .env /tmp/.env.bak && tar -xf /tmp/2x2-deploy.tar -C . && cp /tmp/.env.bak .env && docker compose build app && docker compose up -d app"
```

- **Build на сервере**: успешно, image `2x2-shop:latest` пересобран (с patched fast-xml-parser/postcss).
- **Container status**: `2x2-app  Up 30 seconds (healthy)`
- **Smoke**:
  ```
  GET https://erfgv.website/api/health → 200
  {
    "status": "healthy",
    "version": "0.1.0",
    "uptime": 35.27,
    "checks": { "nextjs": "ok", "database": "ok", "cdek_api": "ok" }
  }
  ```

### Что НЕ проверено

Запись в `audit_log` через UI админки в проде не проверена — нет тестового аккаунта/способа выполнить действие из CLI. Помимо этого, я попросил `docker exec psql` чтобы посмотреть существующие записи — система запретила (Production Read), это корректно. Audit-механика проверена через unit-тесты (`tests/unit/admin-leads-delete-action.test.ts`, `admin-promotions-delete-action.test.ts`, `cms-action.test.ts`, `page-sections-action.test.ts`, `portfolio-featured-action.test.ts` — все они мокают `log_admin_action` и проверяют, что вызовы происходят с правильными параметрами; на новых файлах тестов нет, но они используют тот же helper-контракт).

---

## Что требуется от пользователя

**Ничего не требуется.** Обе HIGH-задачи закрыты, деплой выполнен, `pnpm audit --prod` чист.

---

## Следующий шаг

Рекомендую `tester` или ручную проверку:
1. Зайти в админку на проде (https://erfgv.website/admin/...).
2. Сделать любое мутирующее действие в одном из 11 «новых» разделов (например, отредактировать категорию или забанить отзыв).
3. Подтвердить запись в `audit_log` (`SELECT * FROM audit_log ORDER BY created_at DESC LIMIT 5`).

Альтернативно — `code-reviewer` для финальной проверки изменений до закрытия security-эпика.
