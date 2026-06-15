# Handoff: code-reviewer → (цепочка завершена)
**Chain:** chain-20260416-151753  
**Step:** 4 of 4 (LAST)  
**Timestamp:** 2026-04-16T17:10:00  
**Status:** DONE  

---

## Code Review: Этап 08+09 — Заказы/Клиенты + Блог/CMS/SEO/Настройки

**Reviewed files:** 40+ файлов в `features/admin/`, `app/admin/`, `app/api/upload/`  
**Verdict:** 🟢 **GREEN — APPROVED**

---

## 1. Что сделано

- Полное code review этапа 08+09 (заказы, клиенты, блог, CMS, SEO, настройки)
- Подтверждены все P1 fixes из этапа 06+07 (requireAdmin, Zod, bucket whitelist)
- Проверены: auth, Zod-валидация, server-only, workflow security, XSS/CSV injection, role-based access, type safety, производительность
- Вердикт: GREEN — все критичные проверки пройдены, блокеров нет

---

## 2. Результаты ревью

### ✅ P1 Fixes из 06+07 — ВСЕ ЗАКРЫТЫ

| P1 | Файл | Проверка | Статус |
|----|-------|----------|--------|
| P1-001 | `features/admin/actions/products.ts` | `requireAdmin()` в каждом action (строки 19, 24, 30, 39, 46) | ✅ ЗАКРЫТ |
| P1-001 | `features/admin/actions/categories.ts` | `requireAdmin()` в каждом action (строки 23, 28, 33, 39, 46, 52) | ✅ ЗАКРЫТ |
| P1-001 | `features/admin/actions/product-form.ts` | `requireAdmin()` в каждом action (строки 15, 21, 27) | ✅ ЗАКРЫТ |
| P1-002 | Все файлы выше | `.parse(data)` на все входные данные через Zod-схемы | ✅ ЗАКРЫТ |
| P1-004 | `app/api/upload/route.ts:19,92` | `ALLOWED_BUCKETS = new Set(["images", "blog"])` + проверка | ✅ ЗАКРЫТ |

### ✅ Auth в server actions — 100% покрытие

| Файл | Auth | Zod |
|------|------|-----|
| `actions/orders.ts` (4 actions) | `requireAdmin()` ✅ | statusUpdateSchema, assignOrderSchema, managerCommentSchema, idSchema ✅ |
| `actions/customers.ts` (2 actions) | `requireAdmin()` ✅ | Typed params (filters, phone) |
| `actions/blog.ts` (8 actions) | `requireContentAccess()` ✅ | blogPostSchema, blogCategorySchema, idSchema ✅ |
| `actions/banners.ts` (4 actions) | `requireAdmin()` ✅ | bannerSchema, idSchema, idsSchema ✅ |
| `actions/pages.ts` (3 actions) | `requireContentAccess()` ✅ | pageSchema, idSchema ✅ |
| `actions/menu.ts` (4 actions) | `requireAdmin()` ✅ | menuItemSchema, idSchema, idsSchema, enum parse ✅ |
| `actions/seo.ts` (4 actions) | `requireAdmin()` ✅ | redirectSchema, seoTemplateSchema, idSchema ✅ |
| `actions/settings.ts` (1 action) | `requireAdmin()` ✅ | settingsUpdateSchema ✅ |

### ✅ `server-only` imports — 11/11 API файлов

```
features/admin/api/banners.ts     ✅
features/admin/api/blog.ts        ✅
features/admin/api/categories.ts  ✅
features/admin/api/customers.ts   ✅
features/admin/api/dashboard.ts   ✅
features/admin/api/menu.ts        ✅
features/admin/api/orders.ts      ✅
features/admin/api/pages.ts       ✅
features/admin/api/products.ts    ✅
features/admin/api/seo.ts         ✅
features/admin/api/settings.ts    ✅
```

### ✅ Workflow Security

- `VALID_TRANSITIONS` — жёсткая карта статусов в `features/admin/api/orders.ts:15-25`
- `updateOrderStatus()` загружает текущий статус из БД, проверяет по карте, затем обновляет
- Dropdown в UI показывает только допустимые переходы (из клиентской копии карты)
- Отмена через ConfirmDialog

### ✅ XSS и CSV Injection

- **0 `dangerouslySetInnerHTML`** в `features/admin/` и `app/admin/`
- **0 `supabase/admin`** в client-компонентах
- **CSV**: `escapeCsvCell()` в `orders.ts:259-267` — защита от formula injection (`=`, `+`, `-`, `@`, `\t`, `\r`)
- **TipTap**: контент хранится как HTML, рендерится в TipTap-редакторе (sandbox). На витрине (когда будет) потребуется санитизация — но витрина блога не в scope этого этапа

### ✅ Role-Based Access

- **Blog, Pages**: `requireContentAccess()` — owner + manager + content ✅
- **Banners, Menu, SEO, Settings, Orders, Customers**: `requireAdmin()` — owner + manager only ✅
- **Middleware**: Content-менеджер ограничен маршрутами `/admin/blog` и `/admin/content` ✅
- **Sidebar**: Blog и Content показаны для content-роли ✅

### ✅ Type Safety

- 6 `as any` — все в `zodResolver()` (известная проблема @hookform/resolvers + strict mode). Runtime работает корректно
- 0 `as never`, 0 `@ts-ignore`, 0 `@ts-expect-error` в новых файлах
- 1 `as Json` в `settings.ts` action — после Zod-валидации, безопасно
- 1 `as OrderStatus` в `OrderDetailClient.tsx:78` — данные из БД, безопасно

---

## 3. Найденные проблемы

### 🟠 P2 — Важное (исправить до релиза)

#### P2-001: Settings скрыт от менеджеров в sidebar
**Файл:** `features/admin/components/AdminSidebar.tsx:49`  
**Проблема:** `{ label: "Настройки", ..., roles: ["owner"] }` — но по спецификации (CLAUDE.md) менеджеры имеют "полный доступ ко всему магазину". Backend `requireAdmin()` корректно пропускает и owner, и manager.  
**Почему важно:** Менеджер не видит пункт Настройки в меню, хотя бэкенд разрешает доступ. Несоответствие UI и бизнес-логики.  
**Как починить:** Заменить `roles: ["owner"]` на `roles: ["owner", "manager"]`.

#### P2-002: VALID_TRANSITIONS дублирован в 3 местах
**Файлы:**
- `features/admin/api/orders.ts:15-25` (сервер, авторитативный источник)
- `features/admin/components/OrderDetailClient.tsx:31-41` (клиент)
- `tests/unit/order-workflow.test.ts` (тесты)

**Почему важно:** При изменении workflow нужно обновить 3 файла. Drift = потенциальный баг (клиент показывает одни переходы, сервер разрешает другие).  
**Как починить:** Вынести в `features/admin/constants/order-workflow.ts` (без `import "server-only"`) и импортировать во все 3 места.

#### P2-003: Race condition в updateOrderStatus (TOCTOU)
**Файл:** `features/admin/api/orders.ts:156-207`  
**Проблема:** Функция сначала читает текущий статус (строка 165), затем обновляет (строка 185). Между чтением и записью другой админ может изменить статус — и проверка пройдёт неверно.  
**Почему важно:** При одновременной работе двух менеджеров возможен невалидный переход статуса.  
**Как починить:** Добавить `.eq("status", currentStatus)` в UPDATE-запрос (оптимистичная блокировка) — если статус уже изменён, update вернёт 0 строк, и можно вернуть ошибку.

#### P2-004: Отказ записи в status_history не откатывает статус
**Файл:** `features/admin/api/orders.ts:195-206`  
**Проблема:** Если INSERT в `order_status_history` фейлится, статус заказа уже обновлён (строка 185), но ошибка только логируется в console.error (строка 205). Данные рассинхронизируются.  
**Как починить:** Обернуть обновление и запись истории в Supabase RPC (транзакция) или при фейле history — откатить статус.

### 🟡 P3 — Nice to have

#### P3-001: `window.location.reload()` вместо `router.refresh()`
**Файлы:** `BannersPageClient.tsx:242`, `MenuPageClient.tsx:198`, `SeoPageClient.tsx:266`, `PagesPageClient.tsx:110`  
**Проблема:** Полная перезагрузка страницы вместо soft refresh. UX: мигание, потеря scroll position.  
**Как починить:** Использовать `router.refresh()` из `next/navigation` + обновить local state.

#### P3-002: `zodResolver as any` — 6 мест
Известная проблема совместимости `@hookform/resolvers` + `react-hook-form` в strict TypeScript. Runtime работает корректно. Зафиксировано в `eslint-disable-next-line` в BlogPostEditor.  
**Fix (будущий):** Обновить пакеты или написать типизированную обёртку.

#### P3-003: `settingsUpdateSchema` использует `z.unknown()` для value
**Файл:** `features/admin/schemas/settings.ts:42`  
**Проблема:** Позволяет записать любое значение в settings. Комбинация с `as Json` в action.  
**Как починить:** Ограничить `value` до `z.union([z.string(), z.number(), z.boolean()])`.

#### P3-004: Customers агрегация в JS — N+1 performance risk
**Файл:** `features/admin/api/customers.ts:17-53`  
**Проблема:** Загружает ВСЕ заказы в память для агрегации. При тысячах заказов — замедление и OOM.  
**Как починить:** Создать RPC-функцию в PostgreSQL для GROUP BY.

#### P3-005: `currentPosition` state не используется
**Файл:** `features/admin/components/MenuPageClient.tsx`  
`setCurrentPosition()` вызывается, но `currentPosition` нигде не читается. Мёртвый state.

#### P3-006: `fetchCustomerOrdersAction` — phone не валидируется Zod
**Файл:** `features/admin/actions/customers.ts:12`  
Supabase `.eq()` параметризует (нет injection), но для консистентности стоит добавить `z.string().min(1)`.

### ✅ Что хорошо

- **Архитектура чистая**: Feature-Sliced, server-only API, typed actions, Zod schemas — всё на месте
- **Auth + Zod в 100% actions** — ни одного пропуска
- **Role differentiation** продумана: content vs admin vs owner
- **CSV injection protection** — `escapeCsvCell()` покрывает OWASP рекомендации
- **Workflow** — жёсткая карта + серверная проверка текущего статуса из БД
- **TanStack Table** — консистентно используется во всех list-страницах
- **Drag-and-drop** — dnd-kit для баннеров, меню, категорий блога
- **Reuse компонентов** — AdminTable, AdminSearch, AdminPageHeader, StatusBadge, RichTextEditor, ImageUploader, SerpPreview, ConfirmDialog — переиспользуются везде
- **Server components** для data fetching, `'use client'` только где есть интерактив
- **236 тестов**, 91 новый, build green

---

## 4. Артефакты

Этот файл — единственный артефакт code-reviewer. Код не изменён (read-only review).

**Проверенные файлы (полностью прочитаны):**

| Категория | Файлы |
|-----------|-------|
| P1 fixes | `actions/products.ts`, `actions/categories.ts`, `actions/product-form.ts`, `app/api/upload/route.ts` |
| New actions (8) | `actions/orders.ts`, `actions/customers.ts`, `actions/blog.ts`, `actions/banners.ts`, `actions/pages.ts`, `actions/menu.ts`, `actions/seo.ts`, `actions/settings.ts` |
| New API (8) | `api/orders.ts`, `api/customers.ts`, `api/blog.ts`, `api/banners.ts`, `api/pages.ts`, `api/menu.ts`, `api/seo.ts`, `api/settings.ts` |
| Schemas (4) | `schemas/order.ts`, `schemas/blog.ts`, `schemas/settings.ts`, `schemas/seo.ts` |
| UI (3) | `OrderDetailClient.tsx`, `OrderStatusStepper.tsx`, `BlogPostEditor.tsx`, `SettingsPageClient.tsx`, `AdminSidebar.tsx`, `OrdersPageClient.tsx`, `BannersPageClient.tsx` |
| Pages (2) | `app/admin/orders/page.tsx`, `app/admin/orders/[id]/page.tsx` |
| Auth (2) | `features/auth/api.ts`, `lib/supabase/middleware.ts`, `middleware.ts` |

**Grep checks:**
- `import "server-only"` → 11/11 API files ✅
- `as any|as never|@ts-ignore` → 6 results, all `zodResolver as any` ✅
- `dangerouslySetInnerHTML` → 0 in admin ✅
- `supabase/admin` in components → 0 ✅
- `console.log` in features/admin → 0 ✅
- `window.location.reload` → 4 places (P3-001) ⚠️

---

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

Нет блокеров. Все проверки пройдены. Вердикт GREEN.

**Рекомендации (не блокирующие):**
- P2-001 (Settings sidebar role) — 1-строчный fix, стоит сделать перед коммитом
- Остальные P2/P3 — можно отложить на tech-debt цикл

---

## 6. Задачи для следующего агента

Цепочка завершена, следующего агента нет.

**Backlog для будущих этапов:**
1. **P2-001**: `AdminSidebar.tsx:49` — `roles: ["owner"]` → `roles: ["owner", "manager"]` для Settings
2. **P2-002**: Вынести `VALID_TRANSITIONS` в shared constants
3. **P2-003**: Оптимистичная блокировка в `updateOrderStatus` (`.eq("status", currentStatus)`)
4. **P2-004**: Транзакция для order status + history
5. **P3-001**: Заменить `window.location.reload()` на `router.refresh()`
6. **P3-003**: Ограничить `settingsUpdateSchema` value
7. **P3-004**: RPC для customers aggregation
8. **P3-005**: Удалить `currentPosition` state из MenuPageClient
9. **P3-006**: Zod для phone в fetchCustomerOrdersAction
10. TipTap content sanitization при рендере на витрине блога (когда будет)

---

## 7. Контекст для следующего агента

Цепочка завершена. Контекст для будущих цепочек:

- Весь код этапа 08+09 прошёл review: GREEN
- P1 из 06+07 закрыты
- Тесты: 236 passed, build green, typecheck clean
- Нерешённые P2/P3 задокументированы в этом файле
- Следующий этап по плану: 10 (Промокоды, отзывы) или 11 (Деплой)

---

## 8. Как продолжить (инструкция для пользователя)

> **Этап 08+09 завершён.** Вердикт: 🟢 GREEN.
>
> **Рекомендуемые действия перед коммитом:**
> 1. (опционально) Исправить P2-001: в `AdminSidebar.tsx` строка 49 заменить `roles: ["owner"]` на `roles: ["owner", "manager"]` для пункта "Настройки"
> 2. Закоммитить: `git add . && git commit -m "feat: stage 08+09 — orders, customers, blog, CMS, SEO, settings admin"`
> 3. Запушить: `git push`
>
> **Следующий этап:** 10 (Промокоды + Отзывы) или 11 (Деплой)

---

## Итоговые метрики

| Метрика | Baseline (9c36db7) | После 08+09 | Verdict |
|---------|--------------------|--------------------|---------|
| `pnpm typecheck` | 0 errors | 0 errors | ✅ |
| `pnpm test` | 145 passed | 236 passed (+91) | ✅ |
| `pnpm build` | green | green | ✅ |
| `pnpm lint` errors | 0 | 0 | ✅ |
| `pnpm lint` warnings | ~22 | 23 | ⚠️ P3 |
| `as any` in admin | 0 | 6 (zodResolver) | ⚠️ P3 |
| `server-only` coverage | 3/3 API | 11/11 API | ✅ |
| Auth in actions | Partial | 100% (30+ actions) | ✅ |
| Zod in actions | Partial | 100% mutations | ✅ |
| Admin routes | 7 | 18 (+11) | ✅ |
| Unit tests | 10 files | 13 files (+3) | ✅ |
| E2E specs | 8 files | 10 files (+2 skip) | ✅ |
| Security P0 issues | 0 | 0 | ✅ |
| P2 issues | 0 | 4 | ⚠️ non-blocking |
