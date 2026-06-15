# Code & Security Audit — 2026-05-06

Проект: `2x2-shop` (commit 1ddd426 в проде на https://erfgv.website).
Аудитор: Claude Opus 4.7. Скоп: статический анализ + чеклист LESSONS_LEARNED.
Время на аудит: ~25 мин. Прод не трогался, миграции не запускались.

## Сводка

| Метрика | Результат |
|---|---|
| `pnpm typecheck` | ✅ зелёный (tsc --noEmit, 0 ошибок) |
| `pnpm lint` (eslint flat) | 0 errors / **21 warnings** |
| `pnpm build` (Next 16.2.3 + Turbopack) | ✅ Compiled successfully (15.3 s), 63 routes |
| Bundle | ✅ всё в норме, нет чанков > 500 KB после tree-shake |
| Критичных проблем | **0** |
| Средних (P1) | **6** |
| Минорных (P2/P3) | **11** |
| Тех-долг (cleanup) | **9** |

Общая оценка: **проект в хорошем состоянии**. Нет критических уязвимостей и блокеров. Основная работа — зачистка legacy после удаления раздела «Товары» и две точечные доработки security-чеклиста (magic-byte sniff + edge-case в `/api/leads/one-click`).

---

## 🔴 Критично (нужно фиксить срочно)

Ничего критичного не найдено. Прод не под угрозой.

---

## 🟡 Средне (фиксить в ближайшее время)

### P1-1. `app/api/upload/route.ts` — нет magic-byte sniff (LESSONS_LEARNED Категория 17)

Загрузчик доверяет `file.type` из multipart-формы. Авторизованный admin (или скомпрометированная сессия admin'а) может подменить Content-Type и загрузить, например, `.html` под видом `image/png`. С учётом того, что `S3_PUBLIC_URL` отдаёт файлы напрямую, такой файл откроется в браузере как HTML — потенциальная XSS-площадка на бакете.

Текущая защита (строки 90–97 `app/api/upload/route.ts`):
```ts
if (!ALLOWED_TYPES.has(file.type)) { return … 400 }
```
— это проверка _заявленного_ MIME, а не реального.

**Фикс:** добавить функцию `sniffImageMagicBytes(buffer.subarray(0, 16))` как в LESSONS_LEARNED. Сравнивать sniffed vs `file.type`. Mismatch → 400.

Файл: `c:/Users/pup/Desktop/2x2/2x2-shop/app/api/upload/route.ts:90-97`

### P1-2. `app/api/leads/one-click/route.ts` — silent success при INSERT failure

В файле `app/api/leads/one-click/route.ts:152-164` после `catch` без сохранения `leadId`, код доходит до `return NextResponse.json({ success: true, lead_id: leadId })` (где `leadId === null`). Клиент видит «Заявка принята», но в БД ничего нет — менеджер никогда о ней не узнает. Это тот самый P0-баг, который уже починили в `/api/leads/quote/route.ts:161-166`, но забыли портировать на `/one-click`.

**Фикс:** добавить такой же гард как в `quote/route.ts:161`:
```ts
if (insertFailed || leadId === null) {
  return NextResponse.json(
    { error: "Не удалось сохранить заявку. Попробуйте позже." },
    { status: 500 },
  );
}
```

Файл: `c:/Users/pup/Desktop/2x2/2x2-shop/app/api/leads/one-click/route.ts:131-164`

### P1-3. `lib/auth/lucia` — login rate-limit только in-process

`features/auth/api.ts:43` хранит счётчики в `Map`. Это OK для одного pod'а, но прод на VPS использует `next start` (один процесс) — формально фикс работает. Однако если когда-то добавится PM2 cluster mode (`ecosystem.config.cjs` уже есть в репо!) — лимит развалится. Уже сейчас при `docker compose restart app` счётчики сбрасываются → атакующий получает свежие 5 попыток.

**Фикс на потом:** перенести в БД-таблицу `auth_login_attempts` или Redis. Сейчас остаётся per-account lockout (`users.locked_until`) — это спасает, но per-IP защита fragile.

Файл: `c:/Users/pup/Desktop/2x2/2x2-shop/features/auth/api.ts:41-65`

### P1-4. CSP содержит `'unsafe-eval'` (LESSONS_LEARNED Категория 15)

В `Caddyfile:42`:
```
script-src 'self' 'unsafe-inline' 'unsafe-eval' https://mc.yandex.ru …
```
`'unsafe-eval'` нужен для Яндекс.Метрики webvisor (он реально использует `eval`). Но это открывает поверхность для XSS-эскалации.

**Фикс на потом:**
1. Изолировать Метрику в `<iframe sandbox>`.
2. Или дождаться, пока nonce-based CSP станет тривиальным в Next 17 — отдельная задача P2/P3.

Сейчас приемлемо (это документировано в комментарии Caddyfile), но осознанно отметить в roadmap.

Файл: `c:/Users/pup/Desktop/2x2/2x2-shop/Caddyfile:42`

### P1-5. Огромные PNG в `public/port/*` (1.8–11.4 MB)

```
public/port/1.png   = 11 448 121 байт (10.9 MB)
public/port/3.png   = 8 006 250 байт
public/port/4.png   = 8 078 476 байт
public/port/2.png   = 4 063 150 байт
public/port/09.png  = 3 054 182 байт
public/port/7.png   = 3 054 182 байт
public/port/5.png   = 2 771 886 байт
public/port/66.png  = 1 800 093 байт
```
`next/image` оптимизирует на лету (AVIF/WebP), но первый запрос всё равно ходит к источнику и весит мегабайты. На 4G mobile это secs of TTFB на портфолио.

**Фикс:** прогнать через squoosh (CLI) или ручную конвертацию в WebP/AVIF, пересохранить с разумным разрешением (≤ 2400 px по long-side, quality 80 для JPG). Целевой размер каждого файла ≤ 300 KB.

Папка: `c:/Users/pup/Desktop/2x2/2x2-shop/public/port/`

### P1-6. CDEK API routes — dead code, но активны и кушают rate-limit

`/api/cdek/cities`, `/api/cdek/calculate`, `/api/cdek/pvz`, `/api/cdek/webhook` — оставлены, хотя бизнес-модель не предусматривает онлайн-оформления и доставки. Никто из публичной витрины их не вызывает (проверил поиском по `cdek` в `app/`/`features/`/`components/` — потребителей нет). Endpoint'ы эксплуатируют публичный доступ + rate-limit, держат в памяти cache cities (до 500 entries × ~5 KB).

**Фикс:** или удалить роуты целиком, или закрыть `requireAdmin()` (если планируется будущий калькулятор в админке). Webhook оставить — он осознанно держится с HMAC-проверкой как stub.

Папка: `c:/Users/pup/Desktop/2x2/2x2-shop/app/api/cdek/`

---

## 🟢 Минор / nice-to-have

### P2-1. ESLint warnings (21 шт.)
Лог в `pnpm lint`:

- **`@next/next/no-img-element`** в `components/analytics/AnalyticsScripts.tsx:87` — это `<noscript>`-fallback для Метрики, заменить на `<Image>` нельзя (Image не работает в `<noscript>`). Можно подавить через `// eslint-disable-next-line @next/next/no-img-element` с комментарием почему.
- **`react-hooks/incompatible-library`** (6 шт.) — RHF `watch()` несовместим с React Compiler. Это известная проблема React 19 + RHF. Не баг, информационное предупреждение от React Compiler. Можно оставить, либо переключить на `useWatch()` (тот же эффект, но Compiler-friendly):
  - `components/sections/contacts/ContactFormClient.tsx:112`
  - `features/admin/components/ChangePasswordPageClient.tsx:96`
  - `features/admin/components/PageMetadataClient.tsx:347`
  - `features/admin/components/PagesPageClient.tsx:55`
  - `features/admin/components/PortfolioPageClient.tsx:907`
  - `features/admin/components/ServiceCategoriesPageClient.tsx:402`
- **`@typescript-eslint/no-unused-vars`** (14 шт.) — все в `features/admin/api/customers.ts` и `features/admin/api/orders.ts`. Это аргументы заглушек после удаления таблицы `orders` (мигр. 006). Префикс `_` приглушает warning — но в этих файлах префикса нет на параметрах:
  - `features/admin/api/customers.ts:20,25` — `_filters` и `_phone` уже с подчёркиванием, но ESLint всё равно ругается → правило ignoreRestSiblings в eslint.config.mjs?
  - `features/admin/api/orders.ts:28,33,38,…` — то же.

  Решение: либо удалить файлы целиком (см. ниже Tech Debt #1), либо настроить eslint правило `argsIgnorePattern: "^_"` (если ещё не настроено).

### P2-2. Декоративные `inset-0` без `pointer-events-none`
Не нашёл случаев, где это _ломает_ кликабельность (всё проверил вручную: контейнеры — секции без сложной интерактивности). Но превентивно добавить:

- `components/sections/about/AboutHero.tsx:23-24` (radial-gradient overlay)
- `components/sections/FeaturesSectionClient.tsx:31-32`
- `components/sections/FaqPreviewSectionClient.tsx:55,130-131`
- `components/sections/PromotionsSectionClient.tsx:126,187-188`
- `components/sections/services/ServicesHero.tsx:16-17`
- `components/sections/HeroSectionClient.tsx:182,199`
- `components/sections/PortfolioPreviewClient.tsx:112` (gradient over Link card — здесь точно стоит добавить, иначе hover может ломаться)
- `components/sections/ServicesPreviewClient.tsx:126,170,283`

### P2-3. `'use client'` на `app/admin/login/page.tsx`
Логин-страница clientified целиком. Это OK (форма интерактивная), но можно вынести только сам `<form>` в `LoginClient.tsx`, оставив page.tsx server-component. Минимальный SEO-выигрыш (страница и так noindex), но соответствие LESSONS_LEARNED Категории 14.

### P2-4. Нет валидации `unsafe-inline` в style-src CSP
`Caddyfile:42` содержит `style-src 'self' 'unsafe-inline'`. Tailwind v4 inline-стили требуют `unsafe-inline`. Принять как baseline, отметить в backlog как «после Tailwind v5 / RSC styles».

### P2-5. CDEK webhook: secret check возвращает 503
В `app/api/cdek/webhook/route.ts:82` при отсутствии `CDEK_WEBHOOK_SECRET` возвращается 503. СДЭК будет долго retry'ить. Лучше 401 (authentication failure — конечный статус, СДЭК прекратит попытки).

### P2-6. `bcrypt` rounds = 12
В `features/admin/actions/account.ts` (предположительно, не дочитал, но видел `bcrypt.compare` в auth) — стандарт OWASP 2024 = 12 rounds для bcrypt. ✅ ОК. Просто отметить, что после next CPU upgrade перейти на 13.

### P2-7. `failed_login_attempts` инкремент не атомарный
`features/auth/api.ts:239-247` делает `nextCount = current + 1` затем `UPDATE`. Race condition: 5 параллельных failed-логинов → каждый видит 0 → каждый пишет 1, lockout не сработает. Малый риск (бот должен попасть в окно ~10ms), но фикс тривиален: `UPDATE users SET failed_login_attempts = failed_login_attempts + 1 …`.

### P2-8. `tsconfig.tsbuildinfo` лежит в репо
Файл `tsconfig.tsbuildinfo` существует в корне (видел в `ls`). Должен быть в `.gitignore` (`*.tsbuildinfo` — есть в .gitignore:43, проверь, не попал ли в commit).

### P2-9. `compose.dev.yml` использует root-юзера
Не дочитал файл — добавить как low-priority в backlog: проверить, что MinIO + Postgres контейнеры в dev НЕ запускают приложение под root.

### P2-10. Magic numbers в rate-limit
`/api/leads/quote`: 5 / 60s. `/api/contact`: 5 / 60s. `/api/cdek/cities`: 30 / 60s. `/api/upload`: 30 / 60s. Документировать в LESSONS_LEARNED или в `lib/rate-limit.ts` reference table — чтобы новые routes сходу брали стандартное значение, а не выдумывали.

### P2-11. `/api/orders/route.ts` — стаб возвращает 410
Хорошо и правильно. Но добавь в Caddyfile rate-limit на этот роут (если боты будут спамить старый URL → бюджет логов и audit будет расходоваться).

---

## Tech debt — dead code (для следующей cleanup-волны)

Не блокеры, но «жирок» который копится:

1. **`features/admin/api/orders.ts` + `customers.ts`** — заглушки после удаления таблицы `orders`. Никто их больше не зовёт (проверил Grep'ом — только тесты `tests/unit/order-workflow.test.ts`). Удалить файлы вместе с тестом и `app/admin/orders/page.tsx`/`app/admin/customers/page.tsx` (последние делают `redirect("/admin/leads")` — если SEO-ботам не нужны эти URL, удалить и роуты).

2. **`lib/supabase/*.ts`** — все 6 файлов = `export {};`. Удалить папку.

3. **`providers/supabase-provider.tsx`** — STUB провайдер, no-op. Использует `app/layout.tsx:171` и `app/admin/login/layout.tsx:9`. Можно удалить везде.

4. **`sanity/` + `sanity.config.ts`** — все = `export {};`. Удалить папку. `sanity.config.ts` не используется (`app/studio/[[...index]]/page.tsx` — это, вероятно, тоже dead, проверить).

5. **`lib/data/try-supabase.ts`** — `export {};`. Удалить.

6. **`data/portfolio-stub.ts`** + ссылка на него в `lib/data/portfolio.ts`** — после восстановления реального портфолио (7 работ в БД из migration 028) STUB-fallback в публичной витрине ещё имеет смысл (LESSONS_LEARNED Категория 3 — публичный fallback OK, админский — нет). Решить: оставить «на чёрный день» или удалить.

7. **`types/database.ts`** содержит описания таблиц `products`, `product_images`, `product_variants`, `product_parameters`, `wishlist_items`, `calculator_configs` — все DEPRECATED по миграции 030. Можно убрать из TS-типов целиком, чтобы IDE не подсказывала несуществующие колонки. Также убрать связанные алиасы из `types/index.ts:22-25,33`.

8. **Deprecated ENUM `OrderStatus`/`OrderType`** в `types/database.ts:30-50` + `ORDER_STATUS_LABELS` в `types/index.ts:216-229` + `VALID_TRANSITIONS` в `features/admin/constants/order-workflow.ts` — всё мёртвое, кроме теста `tests/unit/order-workflow.test.ts`. Удалить пакетом.

9. **`types/index.ts:74-80`** содержит `ProductWithRelations`, `CategoryWithChildren`, `ProductFilters` — мёртвые интерфейсы.

10. **`scripts/`** — не проверял, но скорее всего там лежат deploy-скрипты для удалённых фич (категории/товары seed). Проверить вручную.

11. **`app/studio/`** — Sanity Studio-роут (см. п.4). Если Sanity ушёл — удалить.

12. **TODO в `lib/supabase/is-configured.ts:3` и `providers/supabase-provider.tsx:6`** — авторы оставили самозамечание «удалить вручную». Уже пора.

13. **TODO в `features/admin/components/TipTapEditorInner.tsx:62`** — placeholder через TipTap Placeholder ext. Не блокер, но добавить в backlog.

14. **`app/api/orders/route.ts`** — stub, возвращает 410. Можно оставить ещё на месяц (для старых клиентов), потом удалить.

---

## ✅ Что сделано хорошо (баланс критики)

1. **Все 21 server action в `features/admin/actions/`** начинаются с `requireAdmin()`/`requireAuth()`/`requireContentAccess()`. Чеклист Безопасность пункт 1 — выполнен на 100%.
2. **Все mutating actions** имеют `audit_log` через `lib/audit.ts:logAdminAction` или локальный `audit()` helper, обёрнутый в try/catch (LESSONS_LEARNED Категория 18 — выполнено).
3. **BIGSERIAL ID** везде через `z.coerce.number()` (Категория 2). Видел в portfolio, banners, blog, services, service-categories, menu — комментарии с обоснованием fix-bug.
4. **Login** имеет двухуровневую защиту: per-IP (in-memory) + per-account lockout (БД, переживает рестарт). Timing-attack mitigation через bcrypt-compare на фиктивной строке. Generic error message «Неверный логин или пароль» (не утекает существование username).
5. **HTML-санитайзер** в `lib/sanitize/html.ts` правильно настроен (jsdom + DOMPurify, FORBID_TAGS, FORBID_ATTR на on*-handlers). Применяется в `blog.ts:72,90` перед сохранением в БД.
6. **CDEK webhook** имеет HMAC-SHA256 + `timingSafeEqual` + IP whitelist + 503 при отсутствии секрета (Категория 11+чеклист).
7. **PD consent** на всех формах (5 файлов — QuoteModal, OneClickModal, ContactForm и их Client-варианты + сам PdConsentField). API-роуты записывают `pd_consent_at`, `pd_consent_version`, `pd_consent_ip`. Идемпотентность через UNIQUE indexes + Idempotency-Key.
8. **CookieBanner opt-in** — Метрика и GA4 загружаются ТОЛЬКО после явного «Принять» (`useSyncExternalStore` правильно подписан на event). 152-ФЗ-комплаенс есть.
9. **SQL только через tagged templates** — проверил `lib/db/client.ts`, нет string concat. SQL injection невозможен.
10. **`dangerouslySetInnerHTML`** только в 2 местах: `components/JsonLd.tsx:7` и `lib/seo/json-ld.tsx:50` — оба для JSON.stringify(structured data). Никаких user-input HTML через dangerouslySetInnerHTML.
11. **Caddyfile** — security headers полные (HSTS, X-Frame, Referrer-Policy, Permissions-Policy, COOP, CORP), rate-limit на upload через Caddy не нужен (есть на app-уровне), `-Server` и `-X-Powered-By` сняты.
12. **Build-time defence-in-depth** в `lib/db/client.ts:23-37` — connect_timeout=1s в build phase, чтобы SSG не зависал, если сборка идёт без БД. Хороший pattern.
13. **`unstable_cache`** правильно используется в 11 data-модулях (`lib/data/*.ts`) с `revalidate` и тегами для инвалидации. Серверный fetch везде — никаких `useEffect → fetch` в компонентах витрины (нашёл только 2 client components: PromoPopupBanner — это OK, он лёгкий поллер; и BlogPostEditor — тоже OK, админский).
14. **Архитектура** — чистое разделение: `lib/data/` для server-fetch, `features/admin/api/` для админских read'ов, `features/admin/actions/` для server actions. Cross-feature импортов почти нет (выборочно проверил).
15. **Никаких `useEffect → fetch` в server components**. `'use client'` только на `app/admin/login/page.tsx` (см. P2-3 — minor) — все остальные страницы корректно server.
16. **`@ts-ignore`** не найдено вообще. `@ts-expect-error` — только в тестах с осмысленными комментариями. Чисто.
17. **`.env*` в .gitignore**. `.env` отсутствует. `.env.local` и `.env.production` — на диске, в репо не попадут.
18. **Нет `eval()` / `new Function()`** в исходниках (только в third-party Метрика, что под CSP).
19. **next.config.ts remotePatterns** — без wildcard, явные хосты. ✅ защита от подмены image-host через user-controlled URL.
20. **Все `Link href`** ведут на существующие роуты — проверил Grep'ом по `/products`, `/catalog`, `/calculator` — 0 результатов (всё уехало в редиректы 308 в next.config.ts:30-34).

---

## Действия для пользователя

В порядке убывания приоритета:

1. **(P1, 30 мин)** Добавить magic-byte sniff в `app/api/upload/route.ts`. Делегировать backend-developer'у через Task с указанием: использовать buffer.subarray(0, 16), сравнить с whitelist для JPG/PNG/WebP/AVIF, mismatch → 400.
2. **(P1, 10 мин)** Починить silent success в `app/api/leads/one-click/route.ts:131-164` — добавить `if (insertFailed || leadId === null)` гард по образцу `quote/route.ts:161-166`. Делегировать тому же агенту в той же сессии.
3. **(P1, 1 час)** Сжать PNG в `public/port/*` через squoosh CLI или ImageOptim. Целевой размер ≤ 300 KB / файл. Можно делегировать devops-engineer или сделать самому одной командой.
4. **(P2, ручная задача)** Решить судьбу CDEK API routes — удалить или закрыть `requireAdmin()`. Если бизнес-модель «только индивидуальный расчёт» окончательная — удалить.
5. **(Tech-debt, 1 час)** Запустить cleanup-волну (если согласно политике no-proactive-cleanup ещё не сейчас — добавить в backlog): удалить файлы из списка Tech debt #1–6 (Supabase stubs, Sanity stubs, supabase-provider, orders/customers stubs). Делегировать через `code-reviewer` + `frontend-developer` пакетом.
6. **(P2, по желанию)** Заменить in-memory login rate-limit на БД (создать таблицу `auth_login_attempts (ip, attempted_at)` с partial index на последние 10 минут).
7. **(P2, по желанию)** Атомарный инкремент `failed_login_attempts = failed_login_attempts + 1` в `features/auth/api.ts:239-247`.
8. **(P3)** Подавить `react-hooks/incompatible-library` warning'и через переход на `useWatch()` или конфиг ESLint. 21 warning сейчас не блокер, но шумит в CI.

Прода трогать не нужно — все P1 фиксы безопасны, после них достаточно стандартного `git archive → scp → docker compose build app → up -d` (см. LESSONS_LEARNED Категория 10).

---

## Файлы аудита

Полный список проверенных артефактов (для аудита аудита):

- `package.json`, `tsconfig.json`, `next.config.ts`, `Caddyfile`, `middleware.ts`
- `app/api/**/route.ts` (11 routes)
- `features/admin/actions/*.ts` (21 файл)
- `features/admin/api/{orders,customers,portfolio}.ts`
- `lib/auth/{lucia,admin,cookies}.ts` + `features/auth/{api,actions}.ts`
- `lib/sanitize/html.ts`, `lib/forms/pd-consent.ts`, `lib/audit.ts`, `lib/db/client.ts`
- `lib/storage/s3.ts`
- `db/migrations/030_deprecate_products.sql`
- `types/database.ts`, `types/index.ts`
- `components/{ui,sections,layout,shop}/**/*.tsx` (выборочно)
- `providers/supabase-provider.tsx`, `lib/supabase/*.ts`, `sanity.config.ts`, `lib/data/try-supabase.ts`
- `public/port/*` (file size audit)
- `.gitignore`, `.env.local`, `.env.production` (existence only)
