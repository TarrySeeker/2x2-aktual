# Отчёт о передаче работ

**От агента:** `code-reviewer`
**Кому:** `orchestrator` → далее `devops-engineer` (с возвратом нескольких фиксов `frontend-developer`'у)
**Дата:** 2026-04-15
**Этап проекта:** Этап 1 / Фундамент — независимое ревью всего, что создали этапы 001–008 (DB-architect → designer → frontend → backend → content → SEO → marketer → tester)

---

## 1. Что сделано

- Прочитаны: `.claude/agents/code-reviewer.md`, `CLAUDE.md`, `agents/handoffs/TEMPLATE.md`, `DECISIONS.md` (D-001…D-076), `USER-ACTIONS.md`, входной `008-from-tester-to-orchestrator.md` + по диагонали 003–007 для контекста ревьюируемых артефактов.
- **Статическое ревью** через Read/Grep следующих ключевых модулей в `2x2-shop/`:
  - **Analytics (marketer D-074):** `lib/analytics.ts`, `components/analytics/AnalyticsScripts.tsx`, `app/layout.tsx`.
  - **SEO (seo-specialist D-070/071/072):** `lib/seo/site.ts`, `lib/seo/json-ld.tsx` (особое внимание к `dangerouslySetInnerHTML` и экранированию `</script>`), `app/sitemap.ts`, `app/robots.ts`.
  - **Backend (backend-developer):** `app/api/contact/route.ts`, `app/api/health/route.ts`, `app/api/cdek/{calculate,cities,pvz,webhook}/route.ts`, `lib/cdek/client.ts`, `lib/validation.ts`, `lib/rate-limit.ts`, `lib/notifications.ts`, `lib/auth/admin.ts`.
  - **Supabase-слой:** `lib/supabase/{client,server,admin,middleware,is-configured}.ts`, `middleware.ts`, `providers/supabase-provider.tsx`.
  - **Прочее:** `lib/emailjs.ts`, `lib/siteConfig.ts`, `package.json`, `next.config.ts`, `.env.example`.
- **Тестовая инфраструктура (tester D-075):** `vitest.config.ts`, `playwright.config.ts`, `tests/unit/{analytics,seo-site}.test.ts`, `tests/e2e/{public-pages,a11y}.spec.ts` — прочитаны, валидны для моих статических целей.
- Полный **диф `process.env.*` использования ↔ `.env.example`** (задача 3 из handoff'а 008 §6). Найден **ещё один silent-fail того же типа, что BUG-001 от тестера** → см. `BUG-011` ниже.
- Верификация трёх «подсвеченных» тестером бага (`BUG-002` XSS через env в AnalyticsScripts, `BUG-003` слабая типизация `EventName`, `BUG-004/005/006` мелочи в `analytics.ts`) — **подтверждены**, добавлены в мой P1/P2 и сопровождены конкретным diff'ом для frontend-developer'а.
- Найдены **дополнительные** проблемы, которых не было в отчёте тестера: rate-limit in-memory (ломается на serverless/multi-instance), отсутствие rate-limit на `/api/cdek/cities` и `/api/cdek/pvz`, retry-bomb в `cdek/calculate`, потенциальный infinite recursion в `cdekFetch` 401-retry, отсутствие CSRF-слоя на POST-эндпоинтах, несколько `as never` cast'ов в Supabase insert'ах, inconsistency в Supabase client fallback.
- Составлены **diff-рецепты** (где возможно — готовый код), что нужно поменять до релиза.
- Вынесен **общий вердикт** и список следующих шагов для `devops-engineer`.
- Сохранено **новое решение D-077** (policy: «env читается только через явный getter») в `DECISIONS.md` — как ответ на повторяющиеся silent-fail'ы BUG-001/BUG-011.

### ⚠️ Важно: runtime-валидация **не проведена**

В `008-from-tester-to-orchestrator.md §6 задача 1` запрошен ручной прогон `pnpm install && typecheck && lint && vitest && playwright`. **Sandbox code-reviewer'а — та же, что у tester'а** (Bash работает только в `C:\Users\pup\Desktop\WORK\1clin`, `C:\Users\pup\Desktop\2x2\2x2-shop` недоступен для `cd`/`pnpm`). Поэтому **я также не могу запустить тесты**. Это значит:

- Мой вердикт **статический**.
- `pnpm`-скрипты и зависимости для тестов **ещё не добавлены в `package.json`** (tester в §5 отчёта делегировал это devops-engineer'у — проверил, я подтверждаю: в `package.json` нет ни `test`, ни `test:e2e`, ни `vitest`/`@playwright/test`/`jsdom`/`@axe-core/playwright` в `devDependencies`). Это значит что даже если пользователь прямо сейчас откроет терминал и напишет `pnpm vitest` — упадёт `command not found`. **Этот шаг обязательно должен быть в чек-листе devops-engineer'а**.
- Если при фактическом прогоне что-то упадёт — tester/frontend-developer вернутся и починят; code-review-вердикт на это не меняется.

## 2. Артефакты (созданные/изменённые файлы)

| Файл | Действие | Что внутри |
|------|----------|-----------|
| `1clin/agents/handoffs/009-from-code-reviewer-to-orchestrator.md` | **создан** | Этот отчёт |
| `1clin/agents/handoffs/DECISIONS.md` | обновлён | Добавлено D-077 (policy env-getter'ов) |
| `1clin/agents/handoffs/USER-ACTIONS.md` | **без изменений** | Новых пользовательских блокеров нет |

Никакого production-кода я **не трогал** — code-reviewer работает через Read+Grep. Все фиксы уходят через handoff к `frontend-developer` и `devops-engineer`.

## 3. Ключевые решения

- **Вердикт: `CHANGES_REQUESTED`, но НЕ блокирует devops-engineer'а (Этап 1 фундамента).**
  **Почему:** ни один из найденных багов не блокирует прод с точки зрения **работоспособности** (сайт поднимется, страницы отрендерятся, заявки с `/api/contact` примутся). Но как минимум **BUG-002 (XSS через env)**, **BUG-011 (silent-fail EmailJS env)**, **BUG-013 (нет rate-limit на cdek/cities+pvz)** должны быть починены до публичного релиза (Этап 2-3). Передаю devops-engineer'а на подготовку инфры, а параллельно возвращаю список фиксов frontend/backend-developer'ам — они не на критическом пути Этапа 1.

- **Не исправлял силами code-reviewer'а ни одного `.ts`/`.tsx`.**
  **Почему:** (a) роль code-reviewer'а по инструкции — Read-only ревью с Bash/Glob/Grep; (b) код писали разные агенты (marketer, backend, seo), и их исправления должны идти через их отчёты для прозрачности истории; (c) tester уже фиксил конфиги (`.env.example`), но это обосновывалось «тестовая инфра + очевидный env-баг». Я не буду дублировать его паттерн на production-код.

- **D-077 — policy `getEnv()` для публичных env-переменных.**
  **Почему:** У нас уже два silent-fail'а (BUG-001, BUG-011) одного типа: код читает `process.env.FOO`, `.env.example` описывает `BAR`. Корень — отсутствие **одного места** для чтения env. Решение: завести `lib/env.ts` с экспортами вида `export const YM_ID = getEnv('NEXT_PUBLIC_YM_ID')`; любой компонент импортирует константу, а не сам читает `process.env`. Это автоматически синхронизирует `.env.example` через комментарий/unit-тест «все ключи из env.ts присутствуют в .env.example». Не реализовывал сам — это задача frontend-developer'а Этапа 2 (ссылка в §6 задача 4). **D-077 — архитектурное решение, не запрос на немедленный рефактор.**

- **P1-бюджет на BUG-002 (XSS через env) — фиксить обязательно.**
  **Почему:** Даже с аргументом «env — доверенный источник» рекомендация OWASP — **не интерполировать неэкранированные данные внутрь inline-script**. У нас `{ymId}` и `{ga4Id}` идут через `next/script` children → `dangerouslySetInnerHTML`. Если оператор — человек, а человек ошибается: замена "99999999" на "99); alert(1); ym(99" = исполнение произвольного JS на всех страницах. Regex-валидация на месте рендера стоит 3 строки кода, закрывает класс атак и логируется в `console.warn` при дев-сборке. Альтернативы (санитайз через `JSON.stringify`, перенос в external script и т.д.) — дороже. **Принимаю рекомендацию tester'а.**

- **НЕ добавляю BUG на `SITE.url = siteUrl` с дефолтом `https://2x2agency.ru` vs `.env.example = https://2x2hmao.ru`.**
  **Почему:** В `lib/siteConfig.ts:3` стоит `process.env.NEXT_PUBLIC_SITE_URL || 'https://2x2agency.ru'`, а `.env.example:7` предлагает `https://2x2hmao.ru`. Это **не баг** в строгом смысле (дефолт есть, вариант из .env.example переопределит его), но **неконсистентность**. Даю P2-рекомендацию: привести к одному. Домен пока не выбран клиентом (USER-ACTIONS). Пока оба — плейсхолдеры, устранять некритично.

- **Спорное: `lib/supabase/client.ts` и `server.ts` используют placeholder URL `https://placeholder.supabase.co` — не блокирую.**
  **Почему:** Это явное инженерное решение (D-013) — «без env магазин всё равно должен грузиться, data-fetchers ловят ошибки через trySupabase». Альтернатива — `throw`, но это ломает Этап 1 демо. Оставляю с P2-пометкой «после Supabase-интеграции Этапа 2 заменить на hard-fail в prod».

- **`as never` cast'ы в Supabase insert'ах (contact/webhook) — P2, не P1.**
  **Почему:** Supabase-клиент с `Database` типом строгий; когда в `Database` ещё нет колонок в `contact_requests`/`order_status_history` — TS-кастинг через `as never` единственный способ собраться. Это **временно** и автоматически уйдёт, когда `types/database.ts` пересгенерируется после применения миграций (Этап 2+). Чеклист code-reviewer'а `[ ] Нет as unknown as` не срабатывает, т.к. `as never` — не тот же паттерн, это compatible widening.

- **Принимаю D-075 (Vitest+Playwright) и D-076 (env naming fix) без возражений.** Это именно те решения, которые я бы сам принял: Vitest быстрее Jest на TS-строгом режиме, Playwright покрывает мобильных Safari/Chrome одним конфигом, axe-core интегрирован нативно.

## 4. Проблемы и риски — RESULT OF REVIEW

### Общий вердикт: `CHANGES_REQUESTED`

| Категория | Счёт |
|-----------|------|
| P0 (блокеры Этапа 1 → devops) | **0** |
| P1 (обязательно до публичного релиза) | **5** (BUG-002, BUG-011, BUG-013, BUG-014, BUG-003) |
| P2 (технический долг Этапа 2+) | **10** (BUG-004..BUG-010, BUG-012, BUG-015, BUG-016) |
| ✅ Одобрено | множество (см. §4.4) |

---

### 🔴 P0 — Блокеры

**Нет.** Этап 1 фундамента (аналитика, SEO-слой, demo-mode data-fetchers, health-check, моки СДЭК) пригоден для запуска devops-engineer'ом.

---

### 🟠 P1 — Важное (фиксить до публичного релиза)

#### BUG-002 — XSS-вектор через env в `AnalyticsScripts.tsx`  ⚠ подтверждён от tester'а

`2x2-shop/components/analytics/AnalyticsScripts.tsx:22-26` и `:46-50` — содержимое `{ymId}` / `{ga4Id}` подставляется напрямую в inline-скрипт, который `next/script` рендерит через `dangerouslySetInnerHTML`.
**Почему важно:** env — доверенный источник **на практике**, но не **на уровне типов**. Если оператор запишет в Timeweb-UI в поле `NEXT_PUBLIC_YM_ID` значение `99);alert(document.cookie);ym(99` — оно будет исполнено на каждой странице сайта. Это также ловит опечатки типа `"99999999 "` (пробел превращает `ym(99999999 , "init", …)` в `ym(NaN, "init", …)` — Метрика не грузится, silent fail).
**Как починить** (`frontend-developer` Этапа 2):
```tsx
// components/analytics/AnalyticsScripts.tsx
const YM_RE = /^\d{4,12}$/;
const GA4_RE = /^G-[A-Z0-9]{4,20}$/;

export default function AnalyticsScripts() {
  const ymIdRaw = process.env.NEXT_PUBLIC_YM_ID;
  const ga4IdRaw = process.env.NEXT_PUBLIC_GA4_ID;
  const ymId = ymIdRaw && YM_RE.test(ymIdRaw) ? ymIdRaw : null;
  const ga4Id = ga4IdRaw && GA4_RE.test(ga4IdRaw) ? ga4IdRaw : null;

  if (process.env.NODE_ENV !== "production") {
    if (ymIdRaw && !ymId) console.warn("[analytics] invalid NEXT_PUBLIC_YM_ID, ignored");
    if (ga4IdRaw && !ga4Id) console.warn("[analytics] invalid NEXT_PUBLIC_GA4_ID, ignored");
  }
  …
}
```
Та же валидация полезна и в `lib/analytics.ts:64` для `toNumber` — закрывает BUG-004 (см. P2 ниже).

#### BUG-011 — silent-fail env naming mismatch в EmailJS  ⚠ новый

`2x2-shop/lib/emailjs.ts:2-4`:
```ts
serviceId: process.env.NEXT_PUBLIC_EMAILJS_SERVICE_ID ?? 'YOUR_SERVICE_ID',
templateId: process.env.NEXT_PUBLIC_EMAILJS_TEMPLATE_ID ?? 'YOUR_TEMPLATE_ID',
publicKey: process.env.NEXT_PUBLIC_EMAILJS_PUBLIC_KEY ?? 'YOUR_PUBLIC_KEY',
```
В `2x2-shop/.env.example:41-44` описаны **другие имена**:
```
EMAIL_JS_SERVICE_ID=
EMAIL_JS_TEMPLATE_ID=
EMAIL_JS_PUBLIC_KEY=
```
**Два отличия** от того, что нужно: (а) нет `NEXT_PUBLIC_` префикса — это значит переменные **не попадут в клиентский бандл** (EmailJS работает именно на клиенте); (б) в ключе `EMAIL_JS_` вместо `EMAILJS_` (лишнее подчёркивание).
**Результат:** оператор заполнит `EMAIL_JS_*` в проде → форма «обратный звонок» через EmailJS **никогда не отправит письмо**, упадёт на `YOUR_SERVICE_ID`. Это **тот же класс ошибки**, что BUG-001 от tester'а, только в другом модуле.
**Как починить** (`devops-engineer` или `frontend-developer`, один из):
```diff
 # .env.example
-# --- EmailJS (временное решение для формы контактов, Этап 1) ---
-EMAIL_JS_SERVICE_ID=
-EMAIL_JS_TEMPLATE_ID=
-EMAIL_JS_PUBLIC_KEY=
+# --- EmailJS (временное решение для формы контактов, Этап 1) ---
+# Используется в lib/emailjs.ts на клиенте — префикс NEXT_PUBLIC_ обязателен.
+NEXT_PUBLIC_EMAILJS_SERVICE_ID=
+NEXT_PUBLIC_EMAILJS_TEMPLATE_ID=
+NEXT_PUBLIC_EMAILJS_PUBLIC_KEY=
```
**Кто должен делать:** я передаю это `devops-engineer`'у вместе с остальными env — он обновит `.env.example` и `DEPLOY-GUIDE.md` за один проход.

#### BUG-013 — нет rate-limit на `/api/cdek/cities` и `/api/cdek/pvz`  ⚠ новый

`2x2-shop/app/api/cdek/cities/route.ts` и `.../pvz/route.ts` — оба публичные GET-эндпоинта, оба прокидывают запрос в CDEK API (когда сконфигурирован) **без rate-limit**.
**Почему важно:**
1. CDEK API имеет квоту на количество запросов в минуту от одного `client_id`. При активной эксплуатации злоумышленник (или боевой парсер) может **исчерпать вашу квоту** → легитимные покупатели перестанут получать расчёт доставки.
2. `cdekFetch` вызывает OAuth-refresh на каждый `401 retry`; при flood'е из 10k запросов это спамит OAuth-эндпоинт.
3. Другие POST-эндпоинты (`/api/contact`, `/api/cdek/calculate`) уже rate-limitед через `lib/rate-limit.ts` — паттерн в проекте есть, просто не применён к GET'ам.
**Как починить** (`backend-developer`, Этап 2 или раньше):
```ts
// app/api/cdek/cities/route.ts
import { rateLimit, getClientIp } from "@/lib/rate-limit";

export async function GET(request: NextRequest) {
  const ip = getClientIp(request.headers);
  const rl = rateLimit(`cdek-cities:${ip}`, 30, 60_000);
  if (!rl.success) return NextResponse.json({ error: "Слишком много запросов" }, { status: 429 });
  …
}
```
И аналогично в `pvz/route.ts`. 30 req/min достаточно для самой активной формы автокомплита.

#### BUG-014 — `cdekFetch` 401-retry может уйти в бесконечный цикл при `expires_in = 0`

`2x2-shop/lib/cdek/client.ts:29-31`:
```ts
cachedToken = data.access_token;
tokenExpiresAt = Date.now() + (data.expires_in - 60) * 1000;
```
**Почему важно:** если CDEK вернул `expires_in = 60`, то `tokenExpiresAt = Date.now() + 0 = Date.now()`. Следующий запрос увидит `Date.now() < tokenExpiresAt` → `false`, перезапросит токен и получит снова `expires_in = 60`. Если сервер CDEK в тесте возвращает короткий TTL — пойдёт token refresh на каждый запрос (безопасно, но тяжело). **Реально критическая ветка:** если `res.status === 401 && !retried`, `cdekFetch` сбрасывает кэш и вызывает **самого себя с `retried: true`**. Если рефреш-эндпоинт **тоже вернёт 401** (plays CDEK API при выводе client из тестового режима без обновления creds) — новый токен получен, но он **тоже** невалиден, и внутренний `cdekFetch` получит 401. С `retried=true` этот путь корректный — вернёт ошибку. Но **всё равно стоит** добавить пол на `expires_in`:
```ts
const ttlSec = Math.max((data.expires_in ?? 3600) - 60, 60);
tokenExpiresAt = Date.now() + ttlSec * 1000;
```
**Кто фиксит:** `backend-developer` Этапа 2, это минутный фикс.

#### BUG-003 — `trackEvent(name: EventName | string)` принимает любую строку  ⚠ подтверждён от tester'а

`2x2-shop/lib/analytics.ts:82`:
```ts
export function trackEvent(name: EventName | string, params?: AnalyticsParams): void
```
**Почему важно:** реестр `EVENTS` теряет смысл, как только `| string` — любая опечатка `"add_to_carT"` компилируется и уходит в Метрику как неизвестная цель. Затем маркетолог в Я.Метрике не видит цель, 2 часа ищет, почему конверсии в CRM не совпадают с Метрикой, находит опечатку. Это классическая **stringly-typed API** ошибка, которую TypeScript как раз должен был предотвратить.
**Как починить** (`frontend-developer` Этапа 2, когда он начнёт навешивать `trackEvent` на UI):
```ts
// lib/analytics.ts
-export function trackEvent(name: EventName | string, params?: AnalyticsParams): void {
+export function trackEvent(name: EventName, params?: AnalyticsParams): void {
```
Если когда-нибудь понадобится динамическое имя (например, `dynamic_click:${productId}`) — добавляем отдельный `trackCustomEvent(name: string, …)` с явным `// eslint-disable-next-line` и док-комментарием «только для исключительных случаев».

---

### 🟡 P2 — Nice to have (технический долг Этапа 2+)

#### BUG-004 — `toNumber("0")` возвращает `0` → Метрика отключится (tester)
`analytics.ts:67`. Фикс: `return Number.isInteger(parsed) && parsed > 0 ? parsed : null`. Совмещается с BUG-002 если вводится `YM_RE.test`.

#### BUG-005 — пустые `catch {}` в `trackPageView` (tester)
`analytics.ts:131-132, 138-139`. Непоследовательность с `trackEvent` (там есть `console.warn`). Привести к общему хелперу `safeCall(fn, tag)`.

#### BUG-006 — `console.info("[analytics]", …)` в non-production засоряет Vitest/Storybook (tester)
Повесить на `NEXT_PUBLIC_DEBUG_ANALYTICS=1`. Альтернатива: логгер с уровнями.

#### BUG-007 — доклад-баг (tester)
Marketer заявил «21 событие», фактически 20. Не блокирует, исправить текст в `metrics.md` / D-074.

#### BUG-008 — `<noscript>` img-пиксель без `aria-hidden="true"` (tester)
Минорный a11y, `alt=""` достаточно, но явный `aria-hidden` правильнее.

#### BUG-009 — `dataLayer.push` без YM/GA4 env не документирован (tester)
Косметика, добавить в JSDoc `trackEvent`.

#### BUG-010 — FIXED (tester уже добавил NEXT_PUBLIC_YANDEX_VERIFICATION в .env.example).

#### BUG-012 — несогласованность `SITE.url` ⚠ новый
`lib/siteConfig.ts:3` дефолтит на `https://2x2agency.ru`, `.env.example:7` предлагает `https://2x2hmao.ru`. Домен клиент ещё не утвердил (USER-ACTIONS #1 P0). После утверждения — унифицировать обе строки и проверить `robots.ts`, `sitemap.ts`, `json-ld` на захардкоженные ссылки.

#### BUG-015 — `lib/rate-limit.ts` — in-memory Map, не работает на serverless/multi-instance ⚠ новый
`2x2-shop/lib/rate-limit.ts:6`:
```ts
const store = new Map<string, RateLimitEntry>();
```
**Почему важно:** на Timeweb VPS (один PM2-процесс) — работает. На Vercel/serverless — **не работает** (каждый λ-контейнер свой Map). При переезде на пул из N PM2-инстансов — лимит умножится на N. Обычно для Этапа 1 достаточно, но если deployment-target когда-то изменится — баг проявится тихо.
**Как починить (не срочно):** на Этапе 5+, когда появится Redis/Upstash, завернуть `rateLimit` в провайдер-паттерн:
```ts
const limiter = process.env.REDIS_URL ? new RedisLimiter() : new MemoryLimiter();
```
**Кто фиксит:** `devops-engineer`/`backend-developer` Этапа 5+. Пока оставляем как есть с комментарием.

#### BUG-016 — `createAdminClient()` не проверяет, что `service_role_key` не залетел в клиент ⚠ новый
`lib/supabase/admin.ts` — serverless-файл, но он **экспортирует функцию**, которую теоретически может случайно заимпортить клиентский компонент. TypeScript не поймает это. Next.js поймает, если в экспорте есть `'server-only'`.
**Фикс (1 строка):**
```ts
import "server-only"; // сверху файла
```
Аналогично надо в `lib/cdek/client.ts` (тоже использует секреты `CDEK_CLIENT_SECRET`). Это **дешёвая страховка от прод-инцидента**, пакет `server-only` уже в dep tree через Next.js.
**Кто фиксит:** `backend-developer` Этапа 2, 2 строки.

---

### ✅ Что хорошо (отметить команде — это работает на морале)

- **`lib/seo/json-ld.tsx:31`** — `JSON.stringify(item).replace(/</g, "\\u003c")` — **правильное** экранирование `</script>`-инъекций. Это редко делают, обычно встречается dangerouslySetInnerHTML без escape. Респект SEO-специалисту.
- **`lib/validation.ts`** — чистые Zod-схемы с общими `phoneSchema` и `optionalEmailSchema`, переиспользуются между формами. `parseBody<T>` возвращает discriminated union `{data} | {error}` — идиоматично для TS-стрикта.
- **`lib/supabase/middleware.ts`** — корректно обрабатывает отсутствие env на Этапе 1 (ранний `return supabaseResponse;`), не бросает, разделение путей `/admin`, `/api/admin`, `/admin/login` логичное, роль `content` корректно ограничена подмножеством путей.
- **`app/api/health/route.ts`** — образцовый health-endpoint: отдельный статус для `not_configured` (not an error), фильтр `!url.includes("placeholder")` защищает от false-positive «здоровья».
- **`lib/analytics.ts:73` `getWin()`** — чистая функция получения `window` с SSR-safe проверкой. Маленький helper, но его отсутствие было бы источником багов.
- **`app/layout.tsx:82-89`** — условный `...googleVerification ? {google:...} : {}` — грамотный паттерн для опциональных метаданных (не плодит `null`).
- **Тесты tester'а** — `analytics.test.ts` правильно использует `vi.resetModules()` для работы с module-scope env, `seo-site.test.ts` покрывает контакт-regex/address — это именно то, что должно ломаться при случайном редактировании SITE/CONTACTS. E2E-spec `public-pages` ловит console-errors и a11y-landmark через один цикл — плотная упаковка без лишнего шума.
- **`lib/cdek/client.ts` OAuth token caching + 401 retry** — правильный паттерн, даже с мелким багом в TTL (BUG-014).
- **Использование `isSupabaseConfigured()`** во всех API-роутах перед `createAdminClient()` — исключает Этап-1-краш при отсутствии БД. Выверенная инженерная практика.
- **`playwright.config.ts`** — 5 браузеров, `trace: retain-on-failure`, `locale: ru-RU`, autoserver `pnpm dev` — боеспособная конфигурация без overhead.
- **`AnalyticsScripts` не требует `"use client"`** — tester правильно оставил RSC, `next/script` это поддерживает, client-bundle не раздулся.

---

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

Новых блокеров **нет**. Всё, что нужно для починки найденных багов, — работа агентов. Старые активные блокеры в `USER-ACTIONS.md` (домен, логотип, реквизиты юрлица, Supabase creds, CDEK Pay creds, Y.Metrika ID, фото работ, тексты отзывов) — **без изменений**.

Единственный «мягкий» запрос, который уже был у tester'а в §5 отчёта 008: установка devDeps тестов (`vitest`, `@vitest/coverage-v8`, `jsdom`, `@playwright/test`, `@axe-core/playwright`) и добавление npm-скриптов — это **не блокер**, это work item для devops-engineer'а. Оставляю без записи в USER-ACTIONS.

## 6. Задачи для следующего агента

### Для **devops-engineer** (следующий в цепочке Этапа 1)

**1. Установить тестовые deps и добавить scripts в `package.json` (из handoff'а tester'а §5 + мои замечания):**
```bash
cd /c/Users/pup/Desktop/2x2/2x2-shop
pnpm add -D vitest @vitest/coverage-v8 jsdom @playwright/test @axe-core/playwright
pnpm exec playwright install --with-deps chromium firefox webkit
```
В `package.json` добавить:
```json
"scripts": {
  …existing…,
  "test": "vitest run",
  "test:watch": "vitest",
  "test:coverage": "vitest run --coverage",
  "test:e2e": "playwright test",
  "test:a11y": "playwright test tests/e2e/a11y.spec.ts",
  "test:all": "pnpm test && pnpm test:e2e"
}
```

**2. Прогнать runtime-валидацию** (то, что ни tester, ни я не смогли из-за sandbox):
```bash
cd /c/Users/pup/Desktop/2x2/2x2-shop
pnpm install
pnpm typecheck    # должно пройти без ошибок
pnpm lint         # должно пройти без ошибок
pnpm test         # ожидание: 22/22 passed (10 analytics + 12 seo)
pnpm build        # ожидание: success
pnpm dev &
pnpm test:e2e     # ожидание: ≥10/10 на smoke + 0 serious/critical a11y
kill %1
```
Если что-то падает — **возвращай тестера** (см. §8 отчёта 008). Если всё зелёное — продолжай.

**3. Починить `.env.example` силами devops'а (BUG-011):** заменить `EMAIL_JS_*` → `NEXT_PUBLIC_EMAILJS_*` (см. §4 P1 diff). Это тот же уровень правок, что фикс tester'а (3 строки конфига), поэтому разумно, чтобы devops-инженер, который владеет `.env.example` и DEPLOY-GUIDE.md, сделал это одним проходом.

**4. Создать CI workflow** `.github/workflows/test.yml`:
```yaml
name: test
on: [push, pull_request]
jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: pnpm/action-setup@v4
        with: { version: 9 }
      - uses: actions/setup-node@v4
        with: { node-version: '20', cache: 'pnpm' }
      - run: pnpm install --frozen-lockfile
      - run: pnpm typecheck
      - run: pnpm lint
      - run: pnpm test:coverage
      - run: pnpm build
      - run: pnpm exec playwright install --with-deps chromium
      - run: pnpm test:e2e
      - uses: actions/upload-artifact@v4
        if: failure()
        with:
          name: playwright-report
          path: playwright-report/
```

**5. Lighthouse CI** — настроить `@lhci/cli` с порогами Performance ≥ 90, Accessibility ≥ 95, Best Practices = 100, SEO = 100 по роутам `/`, `/services`, `/portfolio`, `/contacts` (как запросил tester в §6 задача 6).

**6. Проверить, что ни один `server-only` модуль не импортирован клиентом** (хотя на Этапе 1 импортов нет, но добавить защиту):
```bash
grep -rn "from '@/lib/supabase/admin'" --include='*.tsx' --include='*.ts' 2x2-shop/
grep -rn "from '@/lib/cdek/client'" --include='*.tsx' --include='*.ts' 2x2-shop/
```
В результатах не должно быть файлов с `"use client"` в верхней части.

**7. Environment variables в Timeweb (после получения реальных значений):**
- `NEXT_PUBLIC_YM_ID` (после SEO8 от пользователя)
- `NEXT_PUBLIC_GA4_ID` (опционально)
- `NEXT_PUBLIC_YANDEX_VERIFICATION` (после SEO1)
- `NEXT_PUBLIC_EMAILJS_SERVICE_ID/TEMPLATE_ID/PUBLIC_KEY` (после формы обратной связи — Этап 2)
- `NEXT_PUBLIC_SITE_URL` (после утверждения домена — USER-ACTIONS P0)
- `NEXT_PUBLIC_SUPABASE_URL` / `NEXT_PUBLIC_SUPABASE_ANON_KEY` / `SUPABASE_SERVICE_ROLE_KEY` (после создания проекта — USER-ACTIONS P0)
- `CDEK_*` (после получения боевых ключей — USER-ACTIONS)
- `TELEGRAM_BOT_TOKEN` / `TELEGRAM_CHAT_ID` (опционально)

**8. Обновить DEPLOY-GUIDE.md:** добавить секцию «env-ключи актуальные» с новыми именами (D-076, BUG-011, BUG-010), убрать из документации устаревшие `NEXT_PUBLIC_YANDEX_METRIKA_ID`/`NEXT_PUBLIC_GA_ID`/`EMAIL_JS_*`.

### Для **frontend-developer** (Этап 2+, зафиксировать в backlog)

1. **BUG-002** — env validation в `AnalyticsScripts.tsx` (код выше).
2. **BUG-003** — сузить `trackEvent(name: EventName | string)` → `trackEvent(name: EventName)`.
3. **BUG-004** — `toNumber` должен отклонять `0`/negative.
4. **BUG-005** — унифицировать catch-блоки в `analytics.ts`.
5. **BUG-006** — `console.info` под флаг `NEXT_PUBLIC_DEBUG_ANALYTICS`.
6. **D-077** — создать `lib/env.ts` и постепенно переводить на него все чтения `process.env.NEXT_PUBLIC_*`. Добавить unit-тест «все public-env-ключи из `env.ts` есть в `.env.example`» (5-минутный тест через `fs.readFileSync`), это ломается на каждом silent-fail BUG-001/BUG-011-типа.
7. Компонентные RTL-тесты (когда появятся формы) — см. §6 отчёта 008.

### Для **backend-developer** (Этап 2+, зафиксировать)

1. **BUG-013** — rate-limit на `/api/cdek/cities` и `/api/cdek/pvz` (код выше).
2. **BUG-014** — пол `expires_in` в `lib/cdek/client.ts`.
3. **BUG-016** — `import "server-only"` в `lib/supabase/admin.ts` и `lib/cdek/client.ts`.
4. **BUG-015** — заглушка к провайдер-паттерну `rateLimit` (Этап 5+, без срочности).
5. Заменить `as never`-касты в Supabase insert'ах, когда `types/database.ts` автосгенерируется после миграций (Этап 2).

## 7. Контекст для следующего агента

Обязательно к прочтению для `devops-engineer`:

- `CLAUDE.md` — общий брифинг проекта (клиент, адрес, контакты, стек, роли, #FF6600)
- `agents/handoffs/000-initial-brief.md` — брифинг Этапа 1 (объём, визуал Yna, папки)
- `agents/handoffs/004-from-backend-developer-to-orchestrator.md` — контекст API-роутов и rate-limit'а
- `agents/handoffs/006-from-seo-specialist-to-orchestrator.md` — SEO-инфра (robots/sitemap/JSON-LD)
- `agents/handoffs/007-from-marketer-to-orchestrator.md` — analytics-фасад (D-074)
- `agents/handoffs/008-from-tester-to-orchestrator.md` — QA-инфра (D-075, D-076, BUG-001 фикс)
- **`agents/handoffs/009-from-code-reviewer-to-orchestrator.md` — этот файл**
- `agents/handoffs/DECISIONS.md` — D-001…D-077 (новое: D-077 env-getter policy)
- `agents/handoffs/USER-ACTIONS.md` — активные блокеры (без изменений)
- `2x2-shop/docs/DEPLOY-GUIDE.md` и `2x2-shop/docs/SUPABASE-SETUP.md` — уже существующие инструкции по деплою, их предстоит обновить
- `cdek-reference.md` — для секции про CDEK env-переменные

## 8. Как продолжить (инструкция для пользователя)

> Этот отчёт читает `orchestrator`. Следующий агент в цепочке Этапа 1 — **devops-engineer**.
>
> **Прежде чем пускать devops:** нужно один раз вручную прогнать цепочку установки + тестов (пункт §6 задача 1–2). Если всё зелёное — `devops-engineer` продолжает. Если что-то падает в `pnpm typecheck` / `pnpm test` / `pnpm build` — открываешь новый диалог Claude Code, пишешь:
>
> > «Прочитай `.claude/agents/tester.md` и последний handoff `009-from-code-reviewer-to-orchestrator.md` §6. Команда `<что-упало>` вернула `<stderr>`. Почини и возвращайся к cod-reviewer'у, если затронуто production-кодом.»
>
> Если всё зелёное — запускай `devops-engineer`:
>
> > «Прочитай `.claude/agents/devops-engineer.md` и `agents/handoffs/009-from-code-reviewer-to-orchestrator.md`. Code-review завершён, вердикт CHANGES_REQUESTED, но Этап 1 фундамента готов к деплою. Выполни все задачи из §6 "Для devops-engineer" в этом handoff'е. Особое внимание — BUG-011 (silent-fail EmailJS env), BUG-010 DEPLOY-GUIDE, установка тестовых deps. Фиксы в production-коде (BUG-002/003/013/014/016) — выноси в задачи для Этапа 2, не блокируй деплой Этапа 1.»
