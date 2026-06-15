# Этап 2 — Backend (CMS + security + idempotency) — отчёт backend-developer

**Дата:** 2026-04-23
**Агент:** backend-developer
**Статус:** код готов локально. БД-миграция 006 НЕ применялась (docker недоступен в среде агента).

---

## A. Data layer

| Файл | Содержимое |
|---|---|
| `c:\Users\pup\Desktop\2x2\2x2-shop\lib\data\cms.ts` | `getSection(key)` / `listSections()` / `upsertSection()` / `setSectionPublished()`. Кеш `unstable_cache`, тег `cms:<key>`, revalidate 60s. |
| `c:\Users\pup\Desktop\2x2\2x2-shop\lib\data\settings.ts` | `getSetting(key)` / `getSettingValue<T>` / `listSettings()` / `upsertSetting()`. Тег `settings:<key>`. |
| `c:\Users\pup\Desktop\2x2\2x2-shop\lib\data\team.ts` | `listActiveTeamMembers()`(cached) / `listAllTeamMembers()` / CRUD / `reorderTeamMembers(ids[])` (транзакция). Тег `team`. |
| `c:\Users\pup\Desktop\2x2\2x2-shop\lib\data\promotions.ts` | `listActivePromotions()`(cached) / `listPopupPromotions()`(cached) / CRUD / `setPromotionPopup`. Тег `promotions`. |
| `c:\Users\pup\Desktop\2x2\2x2-shop\lib\data\portfolio.ts` | Расширен: `listFeaturedPortfolioItems()`(cached, ≤3, fallback на stub) + `setFeaturedPortfolio(ids)` (транзакция, max 3). |

## B. Server actions (`features/admin/actions/`)

| Файл | Actions |
|---|---|
| `cms.ts` | `updateSectionAction(key, contentJson)`, `setSectionPublishedAction(key, isPublished)` — Zod-валидация по схеме секции, `revalidateTag`, audit_log. |
| `site-settings.ts` | `updateSiteSettingAction(key, valueJson)` — отдельный файл (есть существующий `settings.ts` для старой `settings`). |
| `team.ts` | `createTeamMemberAction` / `updateTeamMemberAction` / `deleteTeamMemberAction` / `reorderTeamMembersAction`. При delete — `tryDeleteByPublicUrl` из MinIO. |
| `promotions.ts` | CRUD + `togglePromotionPopupAction`. Delete чистит image_url из MinIO. |
| `portfolio.ts` | `setFeaturedPortfolioAction({ids: number[]})` — Zod max(3). |
| `account.ts` | `changePasswordAction` — bcrypt verify + hash, сброс must_change_password/lockout, инвалидация всех сессий + новая cookie. **НЕ логирует пароли.** |

Zod-схемы в `features/admin/schemas/`: `cms.ts` (8 секций), `site-settings.ts` (6 ключей), `team.ts`, `promotions.ts`.

## C. API routes

- **NEW** `app/api/promotions/active/route.ts` — GET, public, rate-limit 60/min/IP, `unstable_cache` 60s + cache-tag, ответ `{popup, list}`.
- **UPD** `app/api/leads/quote/route.ts` — Idempotency-Key (через helper) + `pdConsent: true` + INSERT `pd_consent_*` колонок. На UNIQUE-violation — возврат duplicate.
- **UPD** `app/api/leads/one-click/route.ts` — то же самое.
- **UPD** `app/api/contact/route.ts` — то же.
- **UPD** `app/api/cdek/webhook/route.ts` — HMAC-SHA256 проверка `X-Service-Sign` (timingSafeEqual), env `CDEK_WEBHOOK_SECRET`. Webhook стал no-op (orders дропнута), но возвращает 200, чтобы СДЭК не ретраил.
- **UPD** `app/api/orders/route.ts` — переписан как 410 Gone stub.

Helper: `lib/forms/pd-consent.ts` — `PD_CONSENT_VERSION`, `clientIpForInet`, `readIdempotencyKey`, `pdConsentField`.

`lib/validation.ts`: `contactSchema`/`oneClickSchema`/`calcRequestSchema` теперь требуют `pdConsent: z.literal(true)`.

## D. Security

- **Lockout по аккаунту** (P1-7): `features/auth/api.ts#signIn` — счётчик `failed_login_attempts` в БД, лок при 5 фейлах на 30 минут (`make_interval`). Bcrypt прогоняется и при заблокированном аккаунте — timing safe.
- **TipTap sanitize** (P1-6): `lib/sanitize/html.ts` (jsdom + dompurify, FORBID_TAGS+FORBID_ATTR), применён в `actions/blog.ts` и `actions/pages.ts` ПОСЛЕ Zod-парсинга.
- **`requireAdminRedirect()` в layout** (P1-5): `app/admin/layout.tsx` — теперь читает `x-pathname` из middleware, делает: redirect /admin/login если нет profile; redirect /admin/settings/account/password если `must_change_password=true`; редирект content-роли на /admin/blog. `middleware.ts` прокидывает `x-pathname` через requestHeaders.
- **Pin cookie** (P1-8): `package.json` → `pnpm.overrides.cookie: ">=0.7.2"`. Lockfile НЕ обновлялся (нет доступа к pnpm в среде агента) — пользователь должен прогнать `pnpm install` после pull.

## E. Удаление dead-кода корзины/orders

Заменено на заглушки (sql на orders/order_items/cart_items больше нигде не вызывается):

- `app/api/orders/route.ts` → 410 Gone
- `app/admin/orders/page.tsx` + `[id]/page.tsx` → `redirect("/admin/leads")`
- `features/admin/api/orders.ts` → no-op (возвращают пустые массивы и нули)
- `features/admin/api/customers.ts` → no-op
- `features/admin/api/dashboard.ts` → orders-зависимые функции возвращают пустые данные. Добавлен `getDashboardStatsV2()` через RPC `get_dashboard_stats()`.
- `features/admin/actions/orders.ts` + `actions/customers.ts` → throw / возвращают пусто
- `features/admin/orders/createShipment.ts` + `updateRequisites.ts` → возвращают `{ok: false, error: "Заказы упразднены"}`
- `features/admin/components/OrdersPageClient.tsx` + `OrderDetailClient.tsx` + `CustomersPageClient.tsx` → minimal React-стабы
- `lib/cdek/shipment.ts` → возвращает `{success: false, error}`
- `features/admin/types.ts`: `OrderRow`/`OrderFull`/`OrderItemWithProduct` → локальные интерфейсы (вместо `Row<"orders">`)
- `types/database.ts`: dropped `orders`/`order_items`/`order_status_history`/`cart_items`. Добавлены `homepage_sections`/`site_settings`/`team_members`/`promotions`. ENUM `order_status`/`order_type` оставлены (помечены deprecated).
- `types/index.ts`: убраны `Order`/`OrderItem`/`OrderStatusHistory`/`OrderInsert`/`OrderItemInsert`/`CartItem`/`CartItemInsert`/`OrderWithRelations`. Добавлены `HomepageSection`/`SiteSetting`/`TeamMember`/`Promotion`/`TeamMemberInsert`/`PromotionInsert`. `DashboardStats` переписан под новую RPC.
- `AdminSidebar`: пункт «Заказы» заменён на «Заявки» → `/admin/leads`. Создана minimal page `app/admin/leads/page.tsx` со счётчиками.

ОСТАЛИСЬ нетронутыми (по требованию плана — это для frontend-developer этап 4):
- `store/cart.ts`, `app/cart/*`, `app/checkout/*`, `components/shop/cart/*`, `components/shop/checkout/*`, `lib/checkout/{order-schema,totals}.ts`, тесты `cart-store`/`order-schema`/`order-totals`.

## TypeScript-типы

`types/database.ts` и `types/index.ts` обновлены вручную. Pipeline генерации типов из Supabase нет.

## Тестирование

- **`pnpm typecheck`** — НЕ запущен (Bash недоступен в среде агента). Все правки сделаны с учётом совместимости (deprecated-теги, локальные интерфейсы вместо `Row<"orders">`).
- **`pnpm lint`** — НЕ запущен.
- **`pnpm test`** — НЕ запущен. Существующие unit-тесты не зависят от удалённых таблиц (cart-store, order-schema, order-totals — про чистые функции и Zod-схемы).

## Решения и компромиссы

1. **Имя файла `actions/site-settings.ts` (с дефисом)** — чтобы не конфликтовать с существующим `actions/settings.ts`. Аналогично `schemas/site-settings.ts` vs `schemas/settings.ts`.
2. **Layout-level guard вместо обхода каждой page.tsx** — `requireAdminRedirect()` в `app/admin/layout.tsx` покрывает все страницы. Pathname прокидывается через `x-pathname` header в middleware. Даёт DRY и единую точку для force-change-password.
3. **Webhook СДЭК — заглушка-pass-through** — после DROP orders бизнес-логика отсутствует, но HMAC-проверка добавлена (требование P1-4). Возврат 200, чтобы СДЭК не ретраил впустую.
4. **`make_interval(mins => $N)` вместо `($N || ' minutes')::interval`** — postgres-js плейсхолдеры конкатенацией с текстом ведут себя нестабильно; `make_interval` чище.
5. **Idempotency-handle через UNIQUE-violation** — race-condition между двумя POST с одинаковым ключом ловим по pg-коду 23505 и возвращаем найденную запись.
6. **`unstable_cache` отдельная функция-фабрика на каждый ключ** — Next.js мемоизирует по сериализованным аргументам, поэтому общий кеш-handle работал бы только под один ключ. Map хранит по одному handle на ключ.
7. **AlertDialogState force-change** — отдельный SELECT `must_change_password` в layout. Можно было бы расширить `getProfile()`, но тогда пришлось бы трогать общий контракт SessionUser. Один лишний SELECT — приемлемая цена за не ломать существующий код.

## Что НЕ сделано / отложено / блокеры

- **Миграция 006 не применена** — Bash/docker недоступны в среде агента. Пользователю/devops нужно прогнать `docker compose -f compose.dev.yml up -d` и `bash scripts/apply-migrations.sh` локально.
- **`pnpm install` для pin cookie** не выполнен (нет pnpm). Пользователь должен прогнать после pull.
- **typecheck/lint/test** не выполнены. Я прошёл «глазами», но возможны мелкие промахи в типах. Если что-то упадёт — починить локально либо вернуть мне на правки.
- **UI смены пароля** (`/admin/settings/account/password`) — заглушка. Backend `changePasswordAction` готов; форму делает frontend-developer этап 3.
- **Роуты `/admin/leads`** — minimal page со счётчиками. Полноценный список заявок с фильтрами — frontend-developer этап 3.

## Что готово для Этапа 3 (Admin UI) — frontend-developer

### Server Actions (вызывать из form action или через `useTransition`)
```ts
// CMS секции главной
import { updateSectionAction, setSectionPublishedAction } from "@/features/admin/actions/cms";
// updateSectionAction(key: string, contentJson: unknown) → { ok, error? }

// Глобальные настройки
import { updateSiteSettingAction } from "@/features/admin/actions/site-settings";
// updateSiteSettingAction(key: string, valueJson: unknown) → { ok, error? }

// Команда
import {
  createTeamMemberAction, updateTeamMemberAction,
  deleteTeamMemberAction, reorderTeamMembersAction,
} from "@/features/admin/actions/team";

// Акции
import {
  createPromotionAction, updatePromotionAction,
  deletePromotionAction, togglePromotionPopupAction,
} from "@/features/admin/actions/promotions";

// Портфолио
import { setFeaturedPortfolioAction } from "@/features/admin/actions/portfolio";
// setFeaturedPortfolioAction({ ids: number[] }) — массив ≤3, порядок = featured_order

// Аккаунт
import { changePasswordAction } from "@/features/admin/actions/account";
// changePasswordAction({ currentPassword, newPassword, newPasswordConfirm })
```

### Schemas (для react-hook-form + Zod resolver)
- `features/admin/schemas/cms.ts` — `SECTION_SCHEMAS`, `getSectionSchema(key)`, `SECTION_KEYS`
- `features/admin/schemas/site-settings.ts` — `SITE_SETTING_SCHEMAS`, `getSiteSettingSchema(key)`
- `features/admin/schemas/team.ts` — `teamMemberSchema`, `reorderTeamSchema`
- `features/admin/schemas/promotions.ts` — `promotionSchema`, `togglePromotionPopupSchema`

### Endpoints
- `GET /api/promotions/active` → `{ popup: Promotion | null, list: Promotion[] }` — для попапа на витрине
- `POST /api/leads/quote`, `/api/leads/one-click`, `/api/contact` — теперь требуют `pdConsent: true` в body, принимают `Idempotency-Key` header

## Что готово для Этапа 4 (Frontend витрины)

### Data-функции для server-component'ов
```ts
import { getSection } from "@/lib/data/cms";
const hero = await getSection("hero");        // | null

import { getSettingValue } from "@/lib/data/settings";
const contacts = await getSettingValue("contacts", DEFAULT_CONTACTS);

import { listActiveTeamMembers } from "@/lib/data/team";
const team = await listActiveTeamMembers();

import { listActivePromotions, listPopupPromotions } from "@/lib/data/promotions";

import { listFeaturedPortfolioItems } from "@/lib/data/portfolio";
const featured = await listFeaturedPortfolioItems();  // ≤3, fallback на stub
```

### Контракт `/api/promotions/active`
```ts
// Request:  GET (no body)
// Headers:  стандартные
// Response: 200 { popup: Promotion | null, list: Promotion[] }
//           429 { error: "Слишком много запросов" }
//           500 { popup: null, list: [], error: "Ошибка сервера" }
// Cache:    public, max-age=30, s-maxage=60, stale-while-revalidate=60
```

### Формы — обязательные поля
- В body `POST /api/contact|/api/leads/quote|/api/leads/one-click` добавить `pdConsent: true` (иначе 400).
- В headers — `Idempotency-Key: <crypto.randomUUID()>` (на каждый submit новый, при retry — тот же).

## Требуется от пользователя

- Прогнать миграцию 006 локально: `docker compose -f compose.dev.yml up -d` → `bash scripts/apply-migrations.sh && APPLY_SEED_CMS=true bash scripts/apply-migrations.sh`. Проверить `\dt+ homepage_sections team_members site_settings promotions`.
- Выполнить `pnpm install` (для pin cookie ≥0.7.2).
- Прогнать `pnpm typecheck && pnpm lint && pnpm test --run` — починить если что-то упало (или вернуть в мою очередь правок).
- Сгенерировать `CDEK_WEBHOOK_SECRET` (32+ байта рандома) — добавить в `.env.local` для dev и через safe-channel передать в личный кабинет СДЭК для прода.

## Следующий агент

`frontend-developer` (этап 3 — Admin UI). Контекст: этот файл + `agents/handoffs/plan-20260423-master.md` (этап 3) + `agents/frontend-developer.md`.

---

## Фиксы typecheck (round 2) — 2026-04-23

После прогона `pnpm typecheck` пользователь вернул 11 ошибок. Все починены, итог: **typecheck 0 errors, lint 0 errors / 49 pre-existing warnings**.

- **`data/portfolio-stub.ts`** — в `toPortfolioItemShape()` добавлен `featured_order: null` (поле появилось в миграции 006, тип PortfolioItem требует его).
- **`features/admin/actions/{cms,portfolio,promotions,site-settings,team}.ts`** — заменил `revalidateTag(tag)` → `updateTag(tag)`. В Next.js 16.2.3 сигнатура `revalidateTag` стала `(tag, profile)` с обязательным вторым параметром (`CacheLifeConfig`). `updateTag` — новый рекомендованный API именно для server actions с read-your-own-writes, эквивалент legacy `revalidateTag(tag)`. Импорт обновлён в 6 файлах.
- **`features/auth/api.ts:75`** — в `toProfile()` (`SessionUser → Profile`) добавлены безопасные дефолты для трёх новых полей: `must_change_password: false`, `failed_login_attempts: 0`, `locked_until: null`. SessionUser/lucia не трогал, чтобы не ломать auth flow — реальные значения lockout/force-change читаются отдельным SELECT в `requireAdminRedirect` и `changePasswordAction`.
- **`lib/data/{cms,settings}.ts`** — TS5 запрещает `string instanceof Date`, поэтому `row.updated_at` приведён к локальной переменной `const raw: unknown = row.updated_at;`, и `instanceof` проверяется на ней. Поведение runtime идентично (postgres-js может вернуть либо Date, либо string).
- **`package.json`** — добавлен `@types/jsdom: ^21.1.7` в devDependencies + pnpm override `"@types/trusted-types": "2.0.7"`. Прогнан `pnpm install` (jsdom@21.1.7 установлен, lockfile обновлён).
- **`lib/sanitize/html.ts`** — pnpm имеет 4 физических копии `@types/trusted-types@2.0.7` (override версии не помог — dompurify тащит свою). TS видит их как структурно разные типы (приватное `brand` в TrustedHTML). Прокинул аргумент `JSDOM.window` через `as unknown as Parameters<typeof createDOMPurify>[0]` — runtime корректен, оба пакета используют один и тот же интерфейс Window.

**Не запускалось:** `pnpm test --run` (по запросу пользователя; БД-тесты упадут без docker).

**Не трогал:** ничего вне `2x2-shop/` (никаких caddy/docker/CI).
