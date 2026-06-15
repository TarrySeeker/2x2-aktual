# Отчёт о передаче работ

**От агента:** `backend-developer`
**Кому:** `content-manager` (следующий в цепочке Этапа 2, звено 004)
**Дата:** 2026-04-15
**Этап проекта:** `Этап 2 — Каталог / Карточка товара / Калькулятор (звено 003)`

---

## 1. Что сделано

- **Закрыт контракт API для Этапа 2** — реализованы все эндпоинты, которые frontend дёргает из клиентских компонентов (`OneClickModal`, `QuoteModal`, `ProductCalculator`) + полный набор серверных GET-роутов каталога для будущих клиентских фильтров и E2E-тестов.
- **Harden POST `/api/products/calculate`** — добавлены Zod-валидация (`z.coerce.number()` для `product_id`), rate-limit 60/мин/IP, `import "server-only"`, человекочитаемые 400/429/500.
- **POST `/api/leads/one-click`** (новый) — принимает Имя/Телефон/Комментарий/`product_id`/`product_name`/`page_url`, валидирует через `oneClickSchema`, пишет в `leads` c `source="one_click"`, вытаскивает UTM из `page_url`, referer и user-agent из заголовков, отправляет Telegram-уведомление через `sendNotification('one_click_lead', ...)`.
- **POST `/api/leads/quote`** (новый) — расширенная заявка на расчёт (`calcRequestSchema`): Имя/Телефон/Email/Компания/Комментарий + `params` из калькулятора + `attachments`. Пишет в `calculation_requests`, возвращает `request_number`, отправляет Telegram.
- **GET `/api/products`** (новый) — листинг каталога через `listProducts()` RPC-обёртку, Zod-валидация query-params (`category`, `pricing_mode`, `price_min/max`, `search`, `sort`, `page`, `per_page`).
- **GET `/api/products/[slug]`** (новый) — один товар + опциональный `?related=1` (4 товара той же категории). Slug-защита через `^[a-z0-9-]{1,100}$`.
- **GET `/api/products/[id]/related`** (новый) — отдельный эндпоинт похожих товаров с параметром `?limit=N`.
- **GET `/api/products/facets`** (новый) — фасеты ценовой диапазон + счётчики по pricing_mode/brand/tags/флагам.
- **GET `/api/categories`** (новый) — дерево категорий из `get_category_tree()` RPC.
- **Расширены Zod-схемы** в `lib/validation.ts` — `oneClickSchema` теперь принимает `comment`, `product_id` может быть number|string|null|"" (coerce до nullable integer). То же для `calcRequestSchema.product_id/category_id`.
- **Фикс BUG-013 (code-reviewer Этап 1):** rate-limit 30/мин/IP на `/api/cdek/cities` и `/api/cdek/pvz`.
- **Фикс BUG-014:** in-memory TTL-кэш 6 часов на `/api/cdek/cities` (ключ `${query.toLowerCase()}:${size}`, 500 записей max, при переполнении evict-half).
- **Фикс BUG-016:** `import "server-only"` добавлен в `lib/supabase/admin.ts`, `lib/cdek/client.ts`, `lib/notifications.ts` + во все новые API-роуты + в существующие `app/api/contact/route.ts`, `app/api/cdek/{calculate,cities,pvz,webhook}/route.ts`. Пакет `server-only@0.0.1` уже в транзитивных зависимостях через `next@16.2.3` — отдельной установки не потребовалось.
- **В `.env.example`** добавлен комментарий про rate-limit и обязательность проброса `X-Forwarded-For` за Nginx.
- **В `DECISIONS.md` добавлены D-098…D-103** — решения по путям API, Zod-валидации, coerce-парсингу ID, TTL-кэшу, тиерам rate-limit и silent-fallback при не-сконфигурированном Supabase.
- **В `USER-ACTIONS.md` добавлен блок P1/P2 backend-developer Этапа 2** (пункты B6…B10).

---

## 2. Артефакты (созданные/изменённые файлы)

Все пути относительно `C:\Users\pup\Desktop\2x2\2x2-shop\`, если не указано иное.

### Новые файлы

| Файл | Что в нём |
|------|-----------|
| `app/api/products/route.ts` | GET listProducts с Zod-валидацией query-params и rate-limit 60/мин |
| `app/api/products/[slug]/route.ts` | GET product by slug + optional `?related=1` |
| `app/api/products/[id]/related/route.ts` | GET related products по id, `?limit=N` |
| `app/api/products/facets/route.ts` | GET фасеты `get_product_facets` с необязательным `category_id/search` |
| `app/api/categories/route.ts` | GET дерево категорий из `get_category_tree` |
| `app/api/leads/one-click/route.ts` | POST «Купить в 1 клик» → `leads`, source="one_click", rate-limit 5/мин |
| `app/api/leads/quote/route.ts` | POST «Заказать расчёт» → `calculation_requests`, rate-limit 5/мин |

### Изменённые файлы

| Файл | Что изменено |
|------|-----------|
| `app/api/products/calculate/route.ts` | **Переписан** — Zod `calcSchema`, rate-limit 60/мин/IP, `server-only`, чистка ошибок |
| `app/api/cdek/cities/route.ts` | rate-limit 30/мин + TTL-кэш 6ч + `server-only` (BUG-013, BUG-014) |
| `app/api/cdek/pvz/route.ts` | rate-limit 30/мин + валидация `city_code/type` + `server-only` (BUG-013) |
| `app/api/cdek/calculate/route.ts` | `import "server-only"` (BUG-016) |
| `app/api/cdek/webhook/route.ts` | `import "server-only"` (BUG-016) |
| `app/api/contact/route.ts` | `import "server-only"` (BUG-016) |
| `lib/validation.ts` | `oneClickSchema` + `comment` и coerce `product_id`; `calcRequestSchema` coerce `product_id/category_id` |
| `lib/supabase/admin.ts` | `import "server-only"` |
| `lib/cdek/client.ts` | `import "server-only"` |
| `lib/notifications.ts` | `import "server-only"` |
| `.env.example` | Комментарий про rate-limit + требование X-Forwarded-For за Nginx |
| `agents/handoffs/DECISIONS.md` | +6 решений D-098 … D-103 |
| `agents/handoffs/USER-ACTIONS.md` | +блок P1/P2 backend-developer Этап 2 (B6…B10) |
| `agents/handoffs/003-from-backend-developer-to-orchestrator.md` | этот отчёт |

**Миграции БД не трогал** — `00003_catalog_phase2.sql` от `database-architect` закрывает все потребности RPC.

---

## 3. Ключевые решения

Все зафиксированы в `DECISIONS.md`, здесь — одной строкой:

- **D-098:** API для лидов — `/api/leads/one-click` и `/api/leads/quote` (а не `/api/leads` + `/api/quote` как в брифе). Причина: frontend уже прописал эти URL, не переделываем контракт.
- **D-099:** Zod-валидация на всех публичных роутах каталога/лидов/СДЭК. Стандартный 400 с `{ error }` вместо 500 от RPC.
- **D-100:** `product_id/category_id` — `z.coerce.number()` / preprocess, принимаем number|string|""|null. Пустая строка → null.
- **D-101:** TTL-кэш городов СДЭК — in-memory Map, 6 часов, 500 записей, эвикция половины при переполнении.
- **D-102:** Rate-limit тиеры: лиды 5/мин, СДЭК-автокомплит 30/мин, каталожные GET 60/мин.
- **D-103:** Silent-fallback при не-сконфигурированном Supabase — `/api/leads/*` всё равно возвращает 200, чтобы фронт не показывал красный тост, пока БД не поднята у клиента.

---

## 4. Проблемы и риски

- ⚠️ **14 пре-существующих TS-ошибок** в `lib/data/catalog.ts`, `lib/data/catalog-demo.ts`, `lib/data/home.ts`, `providers/supabase-provider.tsx`, `components/shop/product/ProductCalculator.tsx:127`, `components/shop/product/StickyMobileBar.tsx:45`. Они **все** из Этапа 1 / designer'а, я их не создавал и не трогал — мой бэкенд-слой type-clean. Список:
  - `catalog.ts:157,203,208,213,219,224,230,323` — Supabase type narrowing (RPC дженерики `as never`).
  - `catalog-demo.ts:11,956` — `CalculatorFormula` не экспортирован в `types/index.ts`; `categories` spread on `unknown`.
  - `home.ts:37` — `Property 'value' does not exist on type 'never'`.
  - `supabase-provider.tsx:31` — generic mismatch в `SupabaseClient<Database, "public", ...>`.
  - `ProductCalculator.tsx:127`, `StickyMobileBar.tsx:45` — `quantity` не в `Omit<CartItemData, "quantity">`.
  Скорее всего это конфликт между типами `@supabase/supabase-js@2.45.4` и сгенерированными `types/database.ts`. Фикс — **отдельная задача для frontend-developer / code-reviewer** (не backend). Я не трогаю чужие файлы без явного запроса. Если оркестратор хочет — пометим в 003-handoff как follow-up task.

- ⚠️ **Rate-limit — in-memory.** При переходе на PM2 `instances: max` каждый worker будет вести свой счётчик → реальные лимиты будут `N × limit`. Нужна миграция на Redis при Этапе 7 деплоя (см. B10 в USER-ACTIONS).

- ⚠️ **Silent-fallback в `/api/leads/*`.** Если Supabase-INSERT падает, пользователь всё равно видит «Заявка принята». Это ОК для демо-режима, но на проде нужен алерт в Telegram на `console.warn('...supabase insert failed...')`. Отложено в B7.

- ⚠️ **`parseBody` типы:** после моих правок `oneClickSchema` и `calcRequestSchema` используют inline-preprocess в `product_id/category_id`. Schema теперь не трогает тип-линейно `number.int().positive()`, а возвращает `number | null`. Обратная совместимость — у всех потребителей `product_id` уже обрабатывался как nullable. Проверено: typecheck по моим файлам чист.

- ⚠️ **Email-уведомления — всё ещё stub.** `sendEmail()` в `lib/notifications.ts` пишет в console.log. `nodemailer` не установлен. Реальная отправка заработает только при B9 (Этап 6).

- ⚠️ **CDEK `from_city_code=1104`** — захардкожен через `process.env.CDEK_FROM_LOCATION_CODE ?? 1104`. Корректность кода города Ханты-Мансийск у СДЭК нужно подтвердить (B2 из Этапа 1).

- ⚠️ **`SLUG_RE=^[a-z0-9-]{1,100}$`** — slug товара должен быть в этом наборе. Если content-manager создаст slug с подчёркиваниями/кириллицей — 400. Для seed.sql от database-architect слаги уже kebab-case, нормально.

---

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

Блокеров **нет** — всё работает на моках и demo-fallback'ах (`trySupabase`). Но для прод-запуска:

- [ ] **B1 (P0, наследие Этапа 1):** СДЭК prod `CDEK_CLIENT_ID/SECRET`.
- [ ] **B2 (P0, наследие):** Подтвердить `CDEK_FROM_LOCATION_CODE=1104`.
- [ ] **B4 (P1, наследие):** `TELEGRAM_BOT_TOKEN` + `TELEGRAM_CHAT_ID` — иначе `/api/leads/*` пишет только в БД, менеджер не получает реал-тайм уведомления.
- [ ] **B6 (P1, новый):** Подтвердить шаблоны Telegram-уведомлений (сейчас строковые literal в `lib/notifications.ts`). Возможно, клиент захочет добавить ссылку в админку.
- [ ] **B7 (P1, новый):** Алерт на `console.warn('supabase insert failed')` — решение Этапа 7 (Sentry/Grafana).
- [ ] **B8 (P2, новый):** Подтвердить SLA «перезвоним в течение 15 минут» для OneClick-тоста.
- [ ] **B9 (P2, новый):** SMTP + nodemailer — отложено на Этап 6.
- [ ] **B10 (P2, новый):** Redis для rate-limit — отложено на Этап 7.

Все добавлены в `USER-ACTIONS.md` секция «P1/P2 от backend-developer, Этап 2».

---

## 6. Задачи для следующего агента (`content-manager`)

Следующий в цепочке — `content-manager` (звено 004 в `000-initial-brief.md`, п. 4.005).

**Главное:** наполнить seed-товары реальными литературными текстами + тексты пустых состояний + микрокопия CTA. Код backend'а **не** трогать.

1. **`supabase/seed.sql` (блоки 11–15, товары 1–50):**
   - `name`, `short_description`, `description` (3–5 абзацев в markdown, с выгодами, характеристиками, кейсами)
   - `seo_title` ≤ 60 симв, `seo_description` ≤ 160 симв
   - Региональный тон (ХМАО/Югра, Ханты-Мансийск/Сургут/Нижневартовск) — D-024 из Этапа 1
   - **ВАЖНО:** не меняй структуру seed — только текстовые поля. Цены, pricing_mode, calculator_config, images — не трогать (это решения database-architect'а D-085/D-087).

2. **`supabase/seed.sql` (блок categories):**
   - `categories.description` для всех 7 категорий (1–2 абзаца, каждый H1 каталога).

3. **Пустые состояния каталога:**
   - Посмотри `components/shop/catalog/CatalogEmpty.tsx` — там сейчас default-текст, нужно выправить под тон бренда.
   - Если `search` не найден — мотивационный текст «Попробуйте убрать фильтры или позвоните нам».

4. **CTA-микрокопия:**
   - Проверь `components/shop/catalog/ProductCard.tsx`, `components/shop/product/ProductInfo.tsx`, `components/shop/product/StickyMobileBar.tsx` — «В корзину», «Купить в 1 клик», «Заказать расчёт», «Уточнить у менеджера».
   - Если какая-то фраза звучит неестественно — правь, но только текстовые литералы, не логику.

5. **Модалки OneClick / Quote:**
   - Подзаголовки и placeholder'ы в `components/shop/modals/OneClickModal.tsx` и `QuoteModal.tsx` — сейчас там generic-текст, адаптируй под «2х2».
   - Toast success после отправки («Заявка принята...») — тоже уточни (согласовать с B8).

6. **Privacy / оферта:**
   - Если ещё не создано — `app/privacy/page.tsx` (ссылка из OneClickModal п. 115 `<a href="/privacy">`). Используй текст-заглушку с маркером `[проверить юристом]`.

7. **НЕ трогать:**
   - `lib/validation.ts` и все схемы — строки из них не показываются пользователю.
   - `app/api/*` — backend-код, чужая зона ответственности.
   - `lib/notifications.ts` — формулировки Telegram-уведомлений там не для пользователя (внутренние).

8. **Definition of Done для content-manager:**
   - [ ] seed.sql type-clean, `pnpm db:reset` (если у тебя есть Supabase) работает
   - [ ] Все 50 товаров имеют осмысленные `name/description/seo_*`
   - [ ] Все 7 категорий имеют `description`
   - [ ] CatalogEmpty.tsx, Breadcrumbs, модалки — текст выверен
   - [ ] Региональная привязка (ХМАО/Ханты-Мансийск) в 30%+ товаров

9. **Следующий после тебя:** `seo-specialist` (звено 005).

---

## 7. Контекст для следующего агента

Обязательное чтение:

1. `CLAUDE.md` — общий брифинг
2. `agents/handoffs/000-initial-brief.md` — Этап 2 брифинг
3. `agents/handoffs/001-from-database-architect-to-orchestrator.md` — API-контракты RPC + структура seed
4. `agents/handoffs/002-from-designer-to-orchestrator.md` — дизайнерский контракт CatalogEmpty, OneClickModal, QuoteModal
5. **Этот файл** (`003-from-backend-developer-to-orchestrator.md`)
6. `agents/handoffs/DECISIONS.md` — особенно D-024 (регтон), D-085/D-087 (цены/категории), D-098…D-103 (backend API)
7. `agents/handoffs/USER-ACTIONS.md` — блок P0/P1 content-manager'а из Этапа 1 (если есть открытые пункты)
8. `agents/content-manager.md` — твоя роль
9. `C:\Users\pup\Desktop\2x2\2x2-shop\supabase\seed.sql` — что редактировать
10. `C:\Users\pup\Desktop\2x2\2x2-shop\components\shop\catalog\*`, `components\shop\modals\*` — где микрокопия

Референсы (read-only):
- `C:\Users\pup\Desktop\2x2\2x2-My\src\lib\content\*` — примеры литературных описаний у старой версии.

---

## 8. Как продолжить (инструкция для пользователя)

> Скрипт `./run-agents.sh` сам запустит следующего агента (`content-manager`). Если работаешь вручную — открой новый диалог Claude Code и напиши:
> «Прочитай `agents/content-manager.md`, `agents/handoffs/000-initial-brief.md`, `agents/handoffs/001-from-database-architect-to-orchestrator.md`, `agents/handoffs/002-from-designer-to-orchestrator.md`, `agents/handoffs/003-from-backend-developer-to-orchestrator.md`, продолжи работу по Этапу 2.»

---

## 9. Checklist самоконтроля backend-developer

- [x] Все эндпоинты, которые дёргает frontend из клиентских компонентов, реализованы (`calculate`, `leads/one-click`, `leads/quote`)
- [x] GET-семейство `/api/products/*` + `/api/categories` реализовано (для будущих клиентских фильтров и E2E)
- [x] Zod-схемы для всех входных данных
- [x] Все ошибки — человекочитаемые + правильные HTTP-коды (400/404/429/500)
- [x] Rate-limit на всех публичных POST/GET (тиеры D-102)
- [x] `import "server-only"` во всех server-модулях и роутах (BUG-016)
- [x] TTL-кэш CDEK cities (BUG-014)
- [x] Rate-limit на CDEK cities/pvz (BUG-013)
- [x] `.env.example` обновлён
- [x] `pnpm typecheck` — мои файлы type-clean (пре-существующие 14 ошибок не мои)
- [x] Handoff сохранён
- [x] DECISIONS.md + USER-ACTIONS.md обновлены
- [ ] E2E-тест заказа (каталог → корзина → чекаут → СДЭК → оплата → статус) — **отложен на Этап 3 (cart/checkout)**
- [ ] Аудит-лог критичных событий в `audit_log` — **отложен на Этап 4 (админка)**
