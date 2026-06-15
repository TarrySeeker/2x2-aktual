# Отчёт о передаче работ — финальная зачистка + сквозная проверка прода

**От агента:** `devops-engineer`
**Кому:** `orchestrator`
**Дата:** 2026-04-25
**Этап проекта:** ad-hoc финальная зачистка после серии правок (post repo-cleanup)

---

## 1. Что сделано

1. Удалил **28 stale-файлов** на проде (`130.49.129.65:~/2x2-shop`) по детерминированному списку из раздела 5 отчёта `repo-cleanup-2026-04-25-from-backend-developer.md` — все 28 удалены, остатков нет.
2. Применил миграции БД **014, 015, 016, 017, 018** через `docker compose exec postgres` (идемпотентно, все NOTICE/SKIP корректные). 018 (services) реально создала таблицу + засеяла **6 услуг** (polygrafiya, naruzhnaya-reklama, vyveski, svetovye-bukvy, stely, fasady). 014–017 уже были применены ранее, прогон только подтвердил это.
3. Выполнил **чистый деплой**: `git archive HEAD` → `scp` → `tar -xf` → backup/restore `.env` → `docker compose build app` (49.8 s, чисто, без `tsc`-ошибок благодаря удалению stale) → `docker compose up -d app`. Контейнер `2x2-app` поднялся в `healthy` за ~21 s.
4. Прогнал **5 сквозных тестов «БД→витрина»** (имитация админки). 4 PASS, 1 FAIL. По FAIL найден **реальный баг в коде**: `slogan` из `site_settings.organization` нигде не публикуется наружу — главная использует hardcoded `SITE.slogan` из `lib/seo/site.ts`, Footer объявляет проп `slogan?:` но не рендерит. Откат на оригинальные значения после каждого теста подтверждён диффом главной.
5. Прогнал **HTTP smoke**: 10/10 публичных страниц = 200 (включая `/admin/login`); 6/6 детальных `/services/<slug>` = 200; sitemap = 200 с **15 URL** (не 16+ как в задании — детальные `/services/<slug>` не включены, это известный TODO из репорта `services-editor`).
6. Проверил **MinIO/Caddy media path**: и прямой `/2x2-media/uploads/<f>.jpg` (200, immutable cache 1 год), и `/_next/image` через прокси (200, must-revalidate).
7. `/api/health` = 200, все checks ok (`nextjs`, `database`, `cdek_api`).

## 2. Артефакты (созданные/изменённые файлы)

| Файл / объект | Что в нём |
|---|---|
| Прод VPS `~/2x2-shop/**` | Полностью пересобран из `git archive HEAD` (SHA `4aa074649d800509c82226c3ba6c77a875008e34`); 28 stale-файлов удалены |
| Прод БД `shop2x2` | Применены миграции 014/015/016/017/018; добавлена таблица `services` + 6 строк seed |
| Лид `CR-000003` в `calculation_requests` | Тестовая запись от Test 4 (`E2E Final`, `+79998881234`, `promo_code='E2EPROMO'`) — **оставлен для аудита**, удалить можно вручную |
| `c:\Users\pup\Desktop\WORK\1clin\agents\handoffs\final-smoke-2026-04-25-from-devops.md` | Этот отчёт |

В коде локального репо ничего не менял.

## 3. Ключевые решения

- **Решение:** Применил все 5 миграций (014–018), а не только 018.
  **Почему:** Хотя 015/016/017 уже были видимы в БД (по фактическим check-запросам), отчёт `services-editor` явно просил «заодно убедиться, что 014/015/016/017 применены». Все они написаны как идемпотентные (`IF NOT EXISTS` / `ON CONFLICT DO NOTHING` / NOTICE-skip). Оверхед нулевой, гарантия 100 %.

- **Решение:** Использовал `git archive HEAD` + `tar -xf` (как в инструкции), не `rsync --delete`.
  **Почему:** `rsync --delete` — правильное долгосрочное решение (отдельный пункт в USER-ACTIONS репорта), но для текущего деплоя нужен был детерминизм без новых движущихся частей. Раз stale-файлы предварительно удалены вручную, `tar -xf` не вернёт их (он только перезаписывает существующие и добавляет отсутствующие). Подтверждено: все 4 sentinel-файла (`app/cart/page.tsx`, `components/shop/cart/CartDrawer.tsx`, `features/admin/components/RevenueChart.tsx`, `store/cart.ts`) после деплоя — `OK_GONE`.

- **Решение:** Не делал revert коммитов `c25df79` и `4aa0746` (stub-типы `ChartDataPoint`/`TopProduct`).
  **Почему:** Это явно отмечено как «опционально» в репорте `repo-cleanup` и не входит в эту задачу. Stub'ы помечены `@deprecated`, нигде не импортируются и не вредят. Revert при необходимости делается одним коммитом — минут 5.

- **Решение:** При FAIL Теста 3 продолжил выполнение, не откатывал деплой.
  **Почему:** Прямо указано в ограничениях задачи («НЕ rollback автоматически если что-то падает — зафиксируй и продолжай»). FAIL — это не runtime-ошибка, а конструктивная находка о реальном баге продукта.

- **Решение:** Принял `customer_name`/`customer_phone` (а не `name`/`phone` из задания) для Теста 4.
  **Почему:** Реальная Zod-схема `calcRequestSchema` в `lib/validation.ts` ожидает именно `customer_*`. Поля `name`/`phone` из задания не совпадают с продакшен-валидатором; первая попытка вернула 400 «Required». Вторая со скорректированными полями — 200, лид в БД с `promo_code='E2EPROMO'`.

## 4. Проблемы и риски

### Тест 3 FAIL — slogan не публикуется наружу (реальный баг продукта)

При прямом `UPDATE site_settings SET value = jsonb_set(value, '{slogan}', '"E2E TEST SLOGAN"') WHERE key='organization'` и ожидании 90 s — на главной `https://erfgv.website/` строка не появилась.

Причина (по результатам анализа кода):

| Место использования | Источник |
|---|---|
| `app/layout.tsx:66` (og:image alt) | `SITE.slogan` (hardcoded в `lib/seo/site.ts:18`) |
| `lib/seo/json-ld.tsx:52` (JSON-LD `slogan`) | `SITE.slogan` (hardcoded) |
| `content/home.ts:23,159` | hardcoded строка `'2х2 — потому что с нами просто!'` |
| `components/layout/Footer.tsx:46` | проп `slogan?:` объявлен, **но никто не передаёт и не рендерит** |
| `page_sections` для `/`, секция `hero` | поле `typewriter: "2×2, потому что с нами просто!"` — отдельное поле, не связанное с `site_settings.organization.slogan` |

Это значит: **изменения в админке `/admin/content/settings` для поля `slogan` нигде не отображаются на сайте.** Само изменение успешно сохраняется в `site_settings.organization.slogan` (подтверждено SELECT'ом), но никто его не читает. Откат на `'2х2 — потому что с нами просто!'` подтверждён.

### Sitemap — 15 URL вместо ≥ 16

`sitemap.xml` корректно содержит:
- `/`, `/about`, `/services`, `/portfolio`, `/contacts`, `/faq`, `/calculator`, `/blog`, `/privacy`, `/catalog` (10 статических)
- 5 постов блога

…но НЕ содержит 6 детальных `/services/<slug>` URL, хотя сами страницы рабочие (все 6 = 200). Этот TODO явно отмечен в `services-editor-2026-04-25-from-backend-developer.md` (раздел 5, пункт 5: «Прокинуть детальные /services/<slug> URL в app/sitemap.ts»). После добавления должно стать 21 URL.

### Тестовая запись `CR-000003` оставлена в проде

Лид с `customer_name='E2E Final'` остался в `calculation_requests` для аудита. Стоит удалить вручную:
```sql
DELETE FROM calculation_requests WHERE request_number='CR-000003';
```

### Аналогичные «нечитаемые» поля в `site_settings`?

Не аудировал остальные поля `site_settings.organization` (legal_name, ogrn, contacts, address, social, etc.). Если у `slogan` оборвана связь — возможно, у других тоже. Стоит сделать отдельную задачу: аудит всех ключей `site_settings` против реальных потребителей в коде.

### Stub-типы в `features/admin/types.ts`

После удаления stale-файлов коммиты `c25df79` и `4aa0746` теперь действительно лишние (как и предсказывал репорт `repo-cleanup`). Можно revert в любой момент — следующий чистый деплой не упадёт.

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

- [ ] **Решить, чинить ли баг slogan.** Варианты: (а) убрать поле «слоган» из админ-формы организации (раз он не используется); (б) отрефакторить `lib/seo/site.ts` — читать slogan из `site_settings`, прокинуть в Footer и JSON-LD. Я бы выбрал (б): админ ожидает увидеть свой slogan на сайте, а сейчас это «мёртвая» настройка.
- [ ] **`git push origin main`** — 47 локальных коммитов всё ещё не на GitHub (с момента репорта `repo-cleanup` пушей не было). VPS обновляется через scp+tar, поэтому деплой не страдает, но `git pull` на чистой машине даст устаревший HEAD без ImageUploadField/services. Команда: `git push origin main` (после ревью 47 коммитов).
- [ ] **Продакшен-картинки.** В `page_sections.services.items[].image` сейчас стоит плейсхолдер `https://www.vinegret.cz/...бегемотик.jpg` (см. вывод Теста 2). Заменить на реальные фото услуг (через `/admin/content/sections` или загрузить в MinIO и подставить URL).
- [ ] **(Опционально)** Удалить тестовый лид `CR-000003`. См. SQL в разделе 4.
- [ ] **(Опционально)** Настроить деплой через `rsync --delete` или git-pull, чтобы stale-файлы больше не накапливались.

## 6. Задачи для следующего агента

1. **frontend-developer / backend-developer**: починить связь `site_settings.organization.slogan` → витрина. Минимум: footer должен рендерить `organization.slogan` в копирайт-блоке; JSON-LD organization (`lib/seo/json-ld.tsx:52`) должен брать `SITE.slogan` через async-чтение `getSettingValue('organization')` (как уже делает `Footer.tsx:114`).
2. **backend-developer**: дописать `app/sitemap.ts` — добавить детальные `/services/<slug>` URL (читать `listEnabledServices()` и map в `MetadataRoute.Sitemap[]`). Sitemap станет 21 URL вместо 15.
3. **code-reviewer / qa**: пройтись по остальным ключам `site_settings` (organization, contacts, social, legal, payment_methods, work_hours, ...) и зафиксировать какие реально читаются витриной, а какие — «мёртвые». Те, что мёртвые, либо удалить из админ-формы, либо подключить.
4. **devops-engineer (опционально)**: переключить деплой на `rsync -av --delete --exclude=.env --exclude=node_modules --exclude=.next --exclude=/tmp` или git-pull, чтобы stale-файлы не накапливались. Сейчас защищает только то, что список stale зафиксирован и удаление одной командой.

## 7. Контекст для следующего агента

- `CLAUDE.md` — общий брифинг (бизнес-модель: только индивидуальный расчёт, без cart/checkout — отсюда логика «cart-файлов на VPS быть не должно»)
- `agents/handoffs/repo-cleanup-2026-04-25-from-backend-developer.md` — что сделал backend перед этой задачей (47 коммитов локально, stale-файлы на VPS)
- `agents/handoffs/services-editor-2026-04-25-from-backend-developer.md` — детали миграции 018, data layer services, TODO про sitemap
- `agents/handoffs/unify-cms-homepage-2026-04-25-from-backend-developer.md` — переход с `homepage_sections` на `page_sections`
- Этот файл

## 8. Как продолжить

> «Прочитай `agents/handoffs/final-smoke-2026-04-25-from-devops.md` и почини связь slogan из site_settings → витрина (Footer + JSON-LD organization). Затем добавь детальные /services/<slug> URL в app/sitemap.ts.»

---

## Финальный статус прода

| Проверка | Результат |
|---|---|
| SHA задеплоенного коммита | `4aa074649d800509c82226c3ba6c77a875008e34` |
| Удалено stale-файлов | **28** (полный список из репорта `repo-cleanup`) |
| Применённые миграции | 014, 015, 016, 017, 018 (все идемпотентные); 018 создала `services` + 6 seed |
| Контейнер `2x2-app` | `healthy`, поднят за 21 s после `up -d` |
| Тест 1 (page_sections.hero.eyebrow) | **PASS** — изменение в БД дошло до `https://erfgv.website/` за < 65 s |
| Тест 2 (services.title) | **PASS** — то же |
| Тест 3 (site_settings.organization.slogan) | **FAIL** — баг в коде: slogan нигде не читается на главной и в footer (см. раздел 4) |
| Тест 4 (lead с promo_code) | **PASS** — POST `/api/leads/quote` → 200 `CR-000003`; в БД `promo_code='E2EPROMO'` |
| Тест 5 (MinIO image direct) | **PASS** — 200, `Cache-Control: public, max-age=31536000, immutable` |
| Тест 5 (next/image proxy) | **PASS** — 200, `must-revalidate`, корректный jpeg |
| HTTP smoke (10 страниц) | 10/10 = **200** |
| HTTP smoke (`/services/<slug>` × 6) | 6/6 = **200** |
| sitemap.xml | 200, **15 URL** (ожидалось 16+ — нет детальных `/services/<slug>`) |
| `/api/health` | 200, `{"status":"healthy", checks: nextjs/database/cdek_api = ok}` |
| Главная после всех откатов | Без E2E-остатков, оригиналы вернулись (3× «Рекламное агентство», 5× «Полиграфия») |

### HTTP smoke табличка

```
/                    200
/about               200
/services            200
/portfolio           200
/contacts            200
/faq                 200
/calculator          200
/blog                200
/privacy             200
/admin/login         200
/catalog             200 (бонус, есть в sitemap)
/services/polygrafiya         200
/services/naruzhnaya-reklama  200
/services/vyveski             200
/services/svetovye-bukvy      200
/services/stely               200
/services/fasady              200
sitemap.xml                   200 (15 <loc>)
/api/health                   200
```

### /api/health JSON

```json
{
  "status": "healthy",
  "timestamp": "2026-04-25T14:25:10.227Z",
  "version": "0.1.0",
  "uptime": 622.254,
  "checks": {
    "nextjs": "ok",
    "database": "ok",
    "cdek_api": "ok"
  }
}
```
