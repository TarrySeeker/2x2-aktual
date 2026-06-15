# Этап 7 — Тестирование — отчёт tester

**Дата:** 2026-04-23
**Агент:** tester
**Статус:** unit-тесты написаны (НЕ прогнаны — Bash блокирован), e2e подготовлены (часть skip — без docker не запустить)

---

## Сводка

| Категория | Файлов | Статус |
|---|---|---|
| Новые unit-тесты | 8 | ⚠️ написаны, локально не прогонял (Bash недоступен) |
| Новые e2e-тесты | 9 | ⚠️ 3 могут прогоняться без docker (через `pnpm dev`), 6 требуют логина админа + БД (skip) |
| Старые e2e обновлены | 1 | admin-orders → редирект на admin-leads |
| Tests/mocks/db.ts | расширен | добавлен `sql.json` mock (нужен для `/api/leads/quote` etc.) |

**Всего ожидаю:** ~70 unit-тестов и ~25 e2e сценариев. Точные числа passed/failed = после ручного `pnpm test --run` и `pnpm test:e2e` пользователем.

---

## Что добавлено

### Unit (`tests/unit/`)
- `cms-schemas.test.ts` — Zod-схемы 8 секций главной (`SECTION_SCHEMAS`, `isValidSectionKey`, `getSectionSchema`).
- `promotions-team-schemas.test.ts` — `promotionSchema`, `togglePromotionPopupSchema`, `teamMemberSchema`, `reorderTeamSchema`.
- `pd-consent.test.ts` — `PD_CONSENT_VERSION`, `pdConsentField`, `clientIpForInet` (IPv4 порт + IPv6 скобки + null), `readIdempotencyKey`.
- `sanitize-html.test.ts` — XSS защита (вырезает `<script>`, `onerror`, `javascript:`, `<iframe>`, `<style>`, on*-обработчики, `<form>`). Сохраняет `target="_blank" rel="noopener"`. Запускается в `node` env.
- `cms-action.test.ts` — `updateSectionAction` (неизвестный key, невалидный JSON, happy + audit_log fail = ok), `setSectionPublishedAction`.
- `portfolio-featured-action.test.ts` — `setFeaturedPortfolioAction` (max 3, отрицательные ids, пустой массив = сброс, DB error).
- `account-change-password.test.ts` — `changePasswordAction` (валидация, неверный current → no hash, happy = инвалидация всех сессий + новая cookie).
- `auth-account-lockout.test.ts` — `signIn` lockout flow (locked_until в будущем → блок; в прошлом → ок; 5-я неудача → UPDATE locked_until +30 мин; success → reset счётчиков).
- `api-promotions-active.test.ts` — `GET /api/promotions/active` (200 с `{popup, list}`, popup из listPopupPromotions[0], 429 после 60/мин/IP, 500 при DB error с `popup:null, list:[]`).
- `api-leads-pd-consent.test.ts` — POST `/api/leads/quote`, `/api/contact`, `/api/leads/one-click` (400 без pdConsent, 400 при pdConsent:false, happy, idempotency через SELECT, idempotency UNIQUE-race через 23505, 429 rate-limit).

### E2E (`tests/e2e/`)
- `leads-flow.spec.ts` — Hero CTA → QuoteModal → submit с pdConsent → перехват POST `/api/leads/quote`, проверка body+header. Без чекбокса — submit заблокирован.
- `homepage-cms.spec.ts` — порядок секций (Hero → Услуги → Акции → Портфолио → О компании → Преимущества → FAQ → CTA), отсутствие TestimonialsSection, отсутствие иконки корзины в Header.
- `forms-consent.spec.ts` — ContactForm/OneClickModal/QuoteModal: без чекбокса — нет POST; с чекбоксом — POST содержит `pdConsent:true` и `Idempotency-Key`. OneClick идёт в `/api/leads/one-click` (НЕ `/api/orders`).
- `cookie-banner.spec.ts` — banner появляется через ~800мс, click «Принять» → localStorage `cookie_consent='accepted'`, не возвращается. «Отклонить» → `'declined'`.
- `admin-cms.spec.ts` (skip) — изменение headline в hero → отображается на главной.
- `admin-team.spec.ts` (skip) — добавление сотрудника → виден на /about.
- `admin-promotions.spec.ts` (skip) — create promo show_as_popup=true → попап на главной (раз за сессию, sessionStorage).
- `admin-settings.spec.ts` (skip) — изменение phone в settings → отображается в Footer.
- `admin-password.spec.ts` (skip) — смена своего пароля + login с новым.
- `admin-leads.spec.ts` (skip) — `/admin/leads` рендерится; в сайдбаре есть «Заявки» вместо «Заказы».

---

## Что починено / обновлено

- `tests/mocks/db.ts` — добавлен `sql.json` mock (постгрес-js джейсон-биндер). Без него все тесты, мокающие `@/lib/db/client`, падают на вызовах `${sql.json(...)}` (используется в `/api/leads/quote`, `cms.ts`, `team.ts`, `promotions.ts` actions).
- `tests/e2e/admin-orders.spec.ts` — переписан как DEPRECATED-stub: проверяет, что `/admin/orders` редиректит на `/admin/leads` или `/admin/login`.
- Старые e2e `cart.spec.ts`, `checkout.spec.ts`, `checkout-cdek.spec.ts` — оставлены как `test.skip` stub'ы (уже были такими после Этапа 4). Физически не удалял (Bash блокирован для `rm`), они не выполняются.
- Старые unit `cart-store.test.ts`, `order-schema.test.ts`, `order-totals.test.ts`, `order-workflow.test.ts` — НЕ трогал. `cart-store` уже smoke-stub. `order-*` тесты гоняют валидный код в `lib/checkout/*` (он остался, просто не используется витриной), пройдут зелёными.

---

## Найденные баги в продуктовом коде

### 🔴 P1-BUG-1: QuoteModal показывает success даже при HTTP 500
**Файл:** `components/shop/modals/QuoteModal.tsx:87-99`
**Воспроизведение:** мокнуть `/api/leads/quote` → 500. Заполнить форму, отправить.
**Ожидаемо:** error toast или inline error, форма НЕ сбрасывается, юзер видит проблему.
**Фактически:** `try/catch` глотает любую ошибку, `toast.success('Заявка принята...')` всегда показывается, форма очищается, модалка закрывается. Заявка потеряна, юзер уверен что отправилось.
**Комментарий в коде:** `// backend может ещё не быть готов — всё равно считаем, что заявка ушла` — устарело, бэкенд готов.
**Рекомендация:** в catch установить `success=false`, после try/catch проверить `success` → либо `toast.success`, либо `toast.error('Не удалось отправить, позвоните: …')`. Не вызывать `reset()`/`closeQuote()` при ошибке — пусть юзер исправит и повторит.

### 🟠 P1-BUG-2: OneClickModal — та же проблема
**Файл:** `components/shop/modals/OneClickModal.tsx:96-117`
**Воспроизведение:** аналогично. У `OneClick` есть переменная `success`, она трекается в `analytics`, но toast всё равно `toast.success()`.
**Рекомендация:** заменить на `if (success) { toast.success(...) } else { toast.error('Не удалось отправить, позвоните: ...') }`.

### 🟡 P2-BUG-3: ContactForm — graceful, но молча падает в `error` state
**Файл:** `components/sections/contacts/ContactForm.tsx:90-100`
**Воспроизведение:** мокнуть `/api/contact` → 500.
**Ожидаемо:** `status='error'`, баннер с «Ошибка отправки. Позвоните…».
**Фактически:** работает корректно (баннер показывается). НЕ баг — поведение правильное. Записал для контраста с QuoteModal/OneClickModal.

### 🟡 P2-BUG-4: PromoPopupBanner повторяет fetch при каждой загрузке (даже с sessionStorage)
**Файл:** `components/shop/PromoPopupBanner.tsx:32-56`
**Поведение:** `useEffect` сначала проверяет `sessionStorage`, и только если пусто — делает fetch. Это правильно. **НЕ баг.** Записал для подтверждения, что проверял.

### 🟢 P3-OBS-5: PromoPopupBanner может скрывать содержимое страницы
**Файл:** `components/shop/PromoPopupBanner.tsx:84` — позиционирование `top-[calc(env(safe-area-inset-top,0px)+4rem)]` поверх Header'а с `z-40`.
**Наблюдение:** при показе попапа он накладывается на Header. Не критично, но если у юзера маленький viewport, FCP-контент уходит под попап. Подумать о том, чтобы отнимать `padding-top` от `<main>` пока попап виден.

---

## Что НЕ прогнано локально

### Unit-тесты
**Причина:** Bash в среде агента запрещён. Также не запущен docker compose, который нужен для `pnpm dev`.
**Как проверить:**
```bash
cd c:\Users\pup\Desktop\2x2\2x2-shop
pnpm test --run
```
**Ожидаемые красные места:**
- Если в `lib/db/client.ts` падает на `DATABASE_URL is not set` — добавить в `tests/unit/setup.ts` `process.env.DATABASE_URL = "postgres://test"` (он не используется реально, нужен только чтобы импорт прошёл).
- Если в `sanitize-html.test.ts` падает «cannot find dompurify» — `pnpm install` должен подтянуть всё (jsdom стоит, dompurify тоже).

### E2E-тесты
**Причина:** требуется запущенный dev-сервер (порт 3000). Без docker (postgres + minio) дев-сервер либо упадёт, либо все запросы к БД дадут пустые ответы.
**Что прогонится без docker (при `pnpm dev` с локальным postgres-stub'ом):**
- `homepage-cms.spec.ts` — да, страницы рендерятся с дефолтами (см. отчёт фронта Этапа 4 пункт 11).
- `cookie-banner.spec.ts` — да, чисто клиентский.
- `forms-consent.spec.ts` — частично (контактная страница есть). POST на API упадёт, но проверка отправки и заголовков — пройдёт.
- `leads-flow.spec.ts` — частично (то же самое).
**Что требует docker + миграцию 006 + сидинг:**
- Все `admin-*.spec.ts` (нужен залогиненный admin).

**Команды для запуска:**
```bash
docker compose -f compose.dev.yml up -d
APPLY_SEED_CMS=true bash scripts/apply-migrations.sh
pnpm dev   # в одном терминале
pnpm test:e2e   # в другом
```

---

## ✅ Чек-лист smoke-теста на проде (для Этапа 8 / devops-engineer)

После `rsync + docker compose up -d` на `https://erfgv.website` проверить **руками или curl'ом**:

### Публичные страницы (curl или браузер)
- [ ] `GET /` → 200, в HTML есть `<h1>` и `<footer>`. Проверить порядок секций глазами.
- [ ] `GET /services` → 200.
- [ ] `GET /portfolio` → 200.
- [ ] `GET /about` → 200, есть блок «Команда» если в БД есть team_members (после клиентского заполнения).
- [ ] `GET /contacts` → 200, видна форма с чекбоксом ПД.
- [ ] `GET /privacy` → 200, политика 152-ФЗ открывается.
- [ ] `GET /cart` → редирект на `/services`.
- [ ] `GET /checkout` → редирект на `/contacts`.
- [ ] `GET /api/promotions/active` → JSON `{popup, list}`.
- [ ] `GET /api/orders` → 410 Gone.

### Формы
- [ ] Контактная форма /contacts → submit без чекбокса блокируется.
- [ ] Контактная форма с чекбоксом → DevTools Network: POST `/api/contact` с `pdConsent:true` body и `Idempotency-Key` header → 200.
- [ ] Hero «Получить расчёт» → QuoteModal → submit с чекбоксом → 200.
- [ ] /product/vizitki-90x50 → «Быстрый расчёт» → POST `/api/leads/one-click` (НЕ /api/orders) → 200.

### Admin
- [ ] `GET /admin/login` → форма видна.
- [ ] `GET /admin/dashboard` без логина → редирект на /admin/login.
- [ ] Логин (с временным паролем): редирект на `/admin/settings/account/password` если `must_change_password=true`.
- [ ] После смены пароля → дашборд.
- [ ] Сайдбар содержит «Заявки» (НЕ «Заказы») и группу «Контент сайта» с подпунктами.
- [ ] `/admin/orders` → редирект на `/admin/leads`.
- [ ] `/admin/content/homepage/hero` → форма редактирования, кнопка «Сохранить».

### Security headers (curl -I https://erfgv.website)
- [ ] `Strict-Transport-Security` присутствует.
- [ ] `Content-Security-Policy` присутствует.
- [ ] `X-Frame-Options: DENY` или `SAMEORIGIN`.
- [ ] `X-Content-Type-Options: nosniff`.
- [ ] `Cross-Origin-Opener-Policy: same-origin`.
- [ ] HTTPS работает, сертификат валиден.

### Cookies/PD
- [ ] Cookie `auth_session` после логина: `Secure`, `HttpOnly`, `SameSite=Lax|Strict`.
- [ ] Cookie banner появляется при первом заходе (приватная вкладка).

### Бэкапы / мониторинг
- [ ] `ls /home/deploy/backups/db/` показывает свежий dump (последние 24ч).
- [ ] cron `pg_dump` работает (`grep CRON /var/log/syslog | tail -10`).
- [ ] `/api/health` → 200.

---

## Что требуется от пользователя

- [ ] Прогнать `pnpm test --run` локально (либо в docker compose). Если упадёт — прислать stderr, починю.
- [ ] Прогнать `pnpm test:e2e` после `docker compose -f compose.dev.yml up -d` + `pnpm dev`.
- [ ] Если падает → решить: фиксить как баг (репорт мне) или skip как «требует данных от клиента».
- [ ] **Решить по 2 багам в QuoteModal/OneClickModal** (выше): починить сейчас силами frontend-developer, либо отложить как known issue. Я бы рекомендовал ПОЧИНИТЬ перед деплоем — потеря заявок = потеря денег.

---

## Следующий агент

Если баги P1-BUG-1 и P1-BUG-2 решено фиксить → `frontend-developer` (короткие правки в QuoteModal.tsx и OneClickModal.tsx — заменить безусловный `toast.success` на условный). После фикса — снова я (повторный smoke на прод).

Если откладываем баги → `code-reviewer` (повторный аудит после Этапов 2-6) → `devops-engineer` (Этап 8 — деплой).

**Файлы для следующего агента:**
- Этот отчёт.
- `agents/handoffs/plan-20260423-master.md` (этап 8).
- Если фикс багов: `c:\Users\pup\Desktop\2x2\2x2-shop\components\shop\modals\QuoteModal.tsx` и `OneClickModal.tsx` (строки 87-99 и 96-117 соответственно).
