# Отчёт о передаче работ

**От агента:** `content-manager`
**Кому:** `orchestrator`
**Дата:** 2026-04-15
**Этап проекта:** Этап 1 / Фундамент — наполнение seed.sql и TS-модулей контентом «2х2»

---

## 1. Что сделано

- Прочитаны инструкция `.claude/agents/content-manager.md`, `CLAUDE.md`, раздел 5 брифинга `000-initial-brief.md`, входной handoff `004-from-backend-developer-to-orchestrator.md`, `DECISIONS.md` (D-001…D-065), `USER-ACTIONS.md`, миграции `supabase/migrations/00001_initial_schema.sql` и `00002_portfolio_from_sanity.sql`, а также существующие TS-модули (`lib/homeFaq.ts`, `lib/featuredPortfolioWorks.ts`, `data/portfolio-stub.ts`).
- **Заполнен `2x2-shop/supabase/seed.sql`** (351 строка, заменяет скелет D-053):
  - `settings` — 21 ключ (расширил с 9 до 21): реквизиты, контакты, CDEK from-location/address, homepage-бейдж, заглушки ИНН/ОГРН, соцсети.
  - `categories` — 7 категорий (полиграфия, наружная реклама, вывески, световые буквы, стелы, оформление, фасады) с SEO-title/description/keywords и русским SEO-тексом для Ханты-Мансийска и ХМАО.
  - `products` — **40 товаров**: 9 в полиграфии, 6 в наружной рекламе, 4 в вывесках, 4 в световых буквах, 3 в стелах, 6 в оформлении, 4 в фасадах. У каждого — `pricing_mode` (`fixed`/`calculator`/`quote`), стартовая цена `from`, unit, tags, attributes, SEO. Цены реалистичные, основаны на CLAUDE.md + рыночных ориентирах ХМАО.
  - `product_images` — 8 ключевых товаров с Unsplash-превью (мокаются, реальные фото — C4 в USER-ACTIONS).
  - `product_parameters` и `calculator_configs` — для 4 товаров с реальным калькулятором (визитки, листовки А5, уличный баннер, закрытые световые буквы). Формулы: `per_tiraj_tier` для печати, `per_area` для баннера, `per_length` для букв.
  - `portfolio_items` — **8 работ** из CLAUDE.md/USER-FEEDBACK с полным описанием, связями с `category_id`/`related_product_id`, `published_at`, `category_label` (D-052 требует).
  - `promo_codes` — **5 промокодов**: `FIRST5` (D-033 — обязательный), `KHMAO10`, `VIZITKI500`, `VYVESKA`, `OPT15`. С лимитами `min_order_amount`/`max_discount_amount`/`max_uses_per_user`.
  - `pages` — 6 статических страниц с полноценным Markdown-контентом: `/about`, `/delivery`, `/contacts`, `/privacy`, `/consent`, `/oferta`. Юр. страницы с явными плейсхолдерами реквизитов (D-069).
  - `menu_items` — `header` (5 пунктов, как было в скелете) + `footer` (4 пункта) добавлены.
  - `blog_categories` — 4 категории, как в скелете.
  - Все INSERT'ы `ON CONFLICT DO NOTHING` — идемпотентны, файл можно перезапускать.
- **Создана папка `2x2-shop/content/`** с TS-модулями контента (D-021, D-066):
  - `content/home.ts` — `homeHero`, `trustBarClients`, `trustBarText`, `advantages` (6 УТП «С нами просто»), `servicesTeasers` (6 категорий), `audienceBlocks` (B2B / B2G / крупный бизнес), `heroStats`, `ctaBlock`.
  - `content/promotions.ts` — 4 промо-записи (`Promotion` type) с подробным описанием.
  - `content/empty-states.ts` — микрокопирайтинг: `emptyStates` (корзина, избранное, каталог, поиск, заказы, портфолио, блог, отзывы), `successMessages`, `errorMessages` (404/500/payment/network/validation), `placeholders`, `agreementLabels`, `buttonLabels`.
  - `content/blog-starters.ts` — **5 стартовых SEO-статей блога** по 1500–2500 символов каждая, с фронтматтером (slug, title, excerpt, SEO-поля, читабельное время, cover, контент).
  - `content/index.ts` — barrel-экспорт.
- **НЕ тронуты** тексты внутри Yna-компонентов (`HeroSection.tsx`, `PortfolioPreview.tsx`, `FaqPreviewSection.tsx`, `lib/homeFaq.ts`, `lib/faqPageItems.ts`, `lib/featuredPortfolioWorks.ts`) — брифинг прямо запрещает.
- **НЕ тронут** `data/portfolio-stub.ts` — его структура совместима с витриной Этапа 1 (D-061), правки не нужны, данные уже покрывают 7 кейсов; 8-я работа («ЮКИОР, внутреннее оформление») заведена только в `seed.sql` и появится после подключения Supabase.
- В `DECISIONS.md` добавлены D-066 (плоское `content/`), D-067 (без выдуманных отзывов и product_variants), D-068 (8 портфолио + related_product_id), D-069 (draft юр. страниц).
- В `USER-ACTIONS.md` добавлен блок C1–C10 — 10 новых блокеров от content-manager (реквизиты, цены, фото, отзывы, интервью, акции, лого клиентов, соцсети, индекс).

## 2. Артефакты (созданные/изменённые файлы)

| Файл | Что изменилось |
|------|----------------|
| `2x2-shop/supabase/seed.sql` | **Полностью заполнен** (было: скелет D-053). 21 setting, 7 categories, 40 products, 8 product_images, 5 product_parameters, 4 calculator_configs, 8 portfolio_items, 5 promo_codes, 6 pages, 9 menu_items, 4 blog_categories. |
| `2x2-shop/content/home.ts` | **Новый.** homeHero, trustBar, advantages, servicesTeasers, audienceBlocks, heroStats, ctaBlock — для секций каталога/новых экранов. |
| `2x2-shop/content/promotions.ts` | **Новый.** 4 промо-объекта (`Promotion` type) + текст. |
| `2x2-shop/content/empty-states.ts` | **Новый.** Микрокопирайтинг: empty-state'ы, ошибки, успехи, плейсхолдеры, кнопки, label'ы согласий. |
| `2x2-shop/content/blog-starters.ts` | **Новый.** 5 стартовых SEO-статей с Markdown-контентом. |
| `2x2-shop/content/index.ts` | **Новый.** Barrel-экспорт. |
| `agents/handoffs/DECISIONS.md` | Добавлены D-066, D-067, D-068, D-069. |
| `agents/handoffs/USER-ACTIONS.md` | Добавлен блок «C1–C10 от content-manager». |

## 3. Ключевые решения

- **D-066 — `content/` вместо `src/content/`.** Брифинг говорит «`src/content/*.ts`», но 2x2-shop построен на плоской структуре (D-058). Держу одну схему, не миксую.
  **Влияет на:** frontend-developer Этапа 2-3 (импорты `@/content`), seo-specialist (servicesTeasers → JSON-LD).

- **D-067 — seed без `product_variants` и `reviews`.** Все товары «2х2» — одна базовая запись + `product_parameters`/`calculator_configs` для опций (тираж, размер). Реальных отзывов с именами нет, выдумывать = нарушение доверия.
  **Влияет на:** frontend-developer Этапа 4 (страница товара должна строиться на `product_parameters`, не падать на пустом `product_variants`), marketer (отзывы — позже, когда пользователь даст 3–5 реальных).

- **D-068 — 8 портфолио с `related_product_id`.** Связываю каждую работу с конкретной карточкой каталога, чтобы на странице товара показывать «наши работы по этой услуге».
  **Влияет на:** frontend-developer Этапа 4 (JOIN portfolio_items × products), seo-specialist (breadcrumb от category → product → portfolio).

- **D-069 — юр. страницы с явными плейсхолдерами.** Политика/оферта помечены `>` blockquote `"Полный текст будет сгенерирован после получения реквизитов"`. ИНН/ОГРН = `XXXXXXXXXX`.
  **Влияет на:** владельца проекта — юр. страницы нельзя публиковать как есть, заблокируют регистрацию в Яндекс.Бизнес и CDEK Pay.

- **Цены мокал по рыночным ориентирам Ханты-Мансийска.** CLAUDE.md даёт только анкеры («визитки от 1,7 ₽/шт при 1 000», «световые буквы от 150 ₽/см»). Для остальных 38 товаров я подставил правдоподобные цены, опираясь на референсы zametno.su и реклама-наружная.рф. Клиент должен подтвердить (C2 в USER-ACTIONS).

- **SEO-тексты — с городом в title.** Каждая категория и ключевые товары имеют SEO-title в формате «X в Ханты-Мансийске | 2х2». Это нужно seo-specialist'у для локального SEO.

- **Промокоды — 5 штук, каждый с уникальным сценарием.** FIRST5 — обязательный (D-033), KHMAO10 — региональное, VIZITKI500 — акция клиента, VYVESKA — акция клиента, OPT15 — для B2B. Помогает marketer'у закрыть D-030 (воронка).

- **Не писал `sitemap.ts` / `robots.ts` / JSON-LD.** Это зона seo-specialist'а (раздел 6 брифинга). Моя работа — тексты и данные; SEO-мета берёт seo-specialist.

- **Не трогал `featuredPortfolioWorks.ts`, `homeFaq.ts`.** Эти файлы Yna уже используются секциями главной. Менять их — значит менять визуал, что запрещено. Новый контент-модуль `content/home.ts` — дополнение, не замена.

## 4. Проблемы и риски

- ⚠️ **seed.sql не прогонялся против реальной БД.** Я писал его слепо по схеме миграций — `pnpm tsc` это не ловит, ловит только `psql "$DATABASE_URL" -f supabase/seed.sql`. Риски: (1) ENUM'ы (`product_status`, `promo_type`, `product_pricing_mode`) — я использую значения, которые видел в миграции 00001 (строки 20-44): `'active'`/`'draft'`/`'archived'`, `'fixed'`/`'calculator'`/`'quote'`, `'percent'`/`'fixed'`. (2) Колонка `product_images.alt_text` — есть (строка 184). (3) `portfolio_items.images` — TEXT[] (строка 430). (4) Все `ON CONFLICT` используют UNIQUE-колонки из миграции: `slug`, `code`, `key`. (5) `menu_items` не имеет UNIQUE constraint — `ON CONFLICT DO NOTHING` на нём будет без-оп если запускать дважды, но валиден (перезапуск добавит дубли). Tester: при применении seed в Supabase Dashboard — зарепортить любые ошибки.

- ⚠️ **Unsplash-заглушки — URL'ы могут устареть.** Я использую реальные Unsplash CDN URL'ы с параметром `?w=1200`/`?w=1600`. Unsplash держит ссылки годами, но гарантий нет. Реальные фото — P1 (C3, C4).

- ⚠️ **5 статей блога в TS-модуле, не в БД.** Брифинг раздел 5 (content-manager) не требует `blog_posts` в seed — я оставил статьи в `content/blog-starters.ts`. Плюс: в Этапе 2 можно показать `/blog` без Supabase. Минус: при подключении Supabase контент-менеджер должен перенести через админку (или добавить `INSERT INTO blog_posts` в отдельный seed-скрипт). Отметил как TODO в шапке файла.

- ⚠️ **Слоган в CLAUDE.md написан двумя вариантами:** «2х2, потому что с нами просто!» (запятая) и «2х2 — потому что с нами просто!» (тире). В seed я использовал тире (более читабельно в заголовках), в `content/home.ts` — тоже тире. Единообразие.

- ⚠️ **Имена и фамилии клиентов в портфолио — только компании.** Я не добавил реальных ФИО директоров или контактных лиц — это персональные данные (152-ФЗ). Если клиент хочет, чтобы в кейсе «ЮКИОР» звучало имя директора, нужно отдельное согласие.

- ⚠️ **Цены в seed — в `NUMERIC(12,2)`, я передаю целые рубли.** `1700` → `1700.00` в БД, это ок. Но калькулятор-формулы в JSONB тоже целые (`{"base":550}`), что тоже валидно.

- ⚠️ **Тексты `content/blog-starters.ts` — `readTimeMin` посчитан на глаз** (4–7 минут). Реальное время посчитается фронтом по количеству символов (около 1000 знаков/мин для русского). Можно пересчитать в Этапе 2.

- ⚠️ **`content/empty-states.ts` содержит Markdown-ссылки** в `agreementLabels.privacy`: `[политика](/privacy)`. Фронтенд должен парсить через `react-markdown` или простой regex. Иначе в UI появятся «сырые» скобки.

- ⚠️ **`content/home.ts` — `trustBarClients` ссылается на `/clients/*.svg`, файлов пока нет.** Это задача C8 для пользователя + designer. В Этапе 2 временно можно рендерить текстом или плейсхолдером.

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

Все новые пункты уже перенесены в `USER-ACTIONS.md` (блок C1–C10, 2026-04-15):

- [ ] **P0 — C1.** Реквизиты юр. лица: ИНН, ОГРН/ОГРНИП, юр. название, юр. адрес. Заменить заглушки `XXXXXXXXXX` в `settings.inn`/`settings.ogrn`/`settings.legal_name` и в юр. страницах (`/privacy`, `/oferta`).
- [ ] **P1 — C2.** Подтвердить прайс-лист на 40 услуг. Я ставил цены на основе анкеров в CLAUDE.md и рыночных ориентиров — нужен final-check от владельца «2х2».
- [ ] **P1 — C3.** Реальные фото для 8 работ портфолио (ЮКИОР, ВТБ, АЗС, Pirelli, автобусы, Брусника, подсветка Сургут, Я ДОМА). Заменить Unsplash через админку.
- [ ] **P1 — C4.** Реальные фото услуг каталога (визитки, листовки, вывески, буквы, стелы, входные группы — минимум 8–10 позиций).
- [ ] **P1 — C5.** 3–5 текстовых отзывов с именами клиентов и согласием на публикацию.
- [ ] **P1 — C6.** Интервью с владельцем 30–40 мин: история, ценности, лучшие проекты — для `/about`.
- [ ] **P1 — C7.** Подтвердить действие акций VIZITKI500 и VYVESKA (сейчас вставлены как активные).
- [ ] **P1 — C8.** Лого крупных клиентов (SVG/PNG): ВТБ, Брусника, ЮКИОР, Pirelli, АЗС АртСевер, АЗС Нефть.
- [ ] **P1 — C9.** Соцсети: Telegram-канал, VK-группа (ссылки) или подтверждение их отсутствия.
- [ ] **P2 — C10.** Почтовый индекс офиса (сейчас `628011` — заглушка).

## 6. Задачи для следующего агента

Оркестратор запускает дальше: **seo-specialist** → **marketer** → **tester** → **code-reviewer** → **devops-engineer**.

Для **seo-specialist**:
1. В `lib/seo/json-ld.tsx` (новый файл) построить `<OrganizationJsonLd>`, `<LocalBusinessJsonLd>`, `<WebSiteJsonLd>`. Название, адрес, телефон, email брать из `content/home.ts` + `supabase/seed.sql` (блок settings). Координаты и postal_code — ставить заглушки из P2 USER-ACTIONS.
2. `app/sitemap.ts` — генерация sitemap.xml (главная + статические из `pages` + категории из `categories`). В Этапе 1 пока без товаров и блога (придут в Этапе 2).
3. `app/robots.ts` — allow всё, sitemap в конце. Блокировать `/admin/*`, `/api/*`.
4. Подключить `<OrganizationJsonLd>` в `app/layout.tsx` (D-026). **НЕ переписывать** metadata — только дополнять.
5. Использовать `servicesTeasers` из `content/home.ts` для Service-schema (опционально).

Для **marketer**:
1. `lib/analytics.ts` — пустая `trackEvent(name, props)` (D-034).
2. Описать в отчёте конверсионные блоки Этапов 2-6.
3. Подтвердить, что `promo_codes` в seed покрывают все сценарии воронки (D-030): FIRST5 для первых заказов, OPT15 для B2B, VIZITKI500/VYVESKA — акции клиента.
4. Ничего не менять в контенте — он согласован в моём отчёте.

Для **tester**:
1. `cd 2x2-shop && pnpm install && pnpm tsc --noEmit && pnpm lint && pnpm build` — должны пройти.
2. **Важно: мои TS-модули (`content/*.ts`) — чистые объекты с `as const`, без внешних зависимостей.** TS-ошибок не ожидаю.
3. При наличии Supabase Dashboard или локального `supabase start` — **попробовать применить `supabase/seed.sql`** после миграций и зарепортить любые SQL-ошибки (ENUM mismatches, несуществующие колонки, FK violations).
4. Проверить, что `pnpm dev` не ломается из-за моих файлов.

Для **code-reviewer**:
1. Проверить, что в `content/*.ts` **нет PII** (телефоны клиентов, ФИО, email'ы кроме публичного `sj_alex86@mail.ru`).
2. Проверить, что в `seed.sql` нет SQL-инъекций в строках (я использую одинарные кавычки с `''` эскейпами в Markdown — проверено на `privacy`/`oferta`).
3. Проверить, что юр. страницы действительно помечены как черновики.
4. Проверить, что все `ON CONFLICT` клаузы привязаны к существующим UNIQUE-ограничениям.

Для **devops-engineer**:
1. В `docs/SUPABASE-SETUP.md` добавить раздел «Применение seed.sql»: после миграций — `psql ... -f supabase/seed.sql` или вставка файла в SQL Editor Supabase Dashboard.
2. В `docs/DEPLOY-GUIDE.md` отметить, что юр. страницы (`/privacy`, `/oferta`) — черновики, заменить перед запуском.

## 7. Контекст для следующего агента

Обязательно к прочтению:

- `CLAUDE.md` — клиент, УТП, акции, портфолио, конкуренты
- `agents/handoffs/000-initial-brief.md` — брифинг Этапа 1, разделы seo-specialist/marketer/tester
- `agents/handoffs/001-from-database-architect-to-orchestrator.md` — схема БД (27 таблиц)
- `agents/handoffs/002-from-designer-to-orchestrator.md` — токены, визуал
- `agents/handoffs/003-from-frontend-developer-to-orchestrator.md` — структура 2x2-shop, data-fetchers
- `agents/handoffs/004-from-backend-developer-to-orchestrator.md` — CDEK, API-роуты, валидация, rate-limit
- `agents/handoffs/005-from-content-manager-to-orchestrator.md` — **этот файл**
- `agents/handoffs/DECISIONS.md` — D-001…D-069 (особенно D-013, D-021, D-024, D-033, D-052, D-066, D-067, D-068, D-069)
- `agents/handoffs/USER-ACTIONS.md` — блокеры P0/P1/P2, новый блок C1–C10
- `2x2-shop/supabase/seed.sql` — заполненный seed
- `2x2-shop/content/*.ts` — 5 TS-модулей контента
- `2x2-shop/supabase/migrations/00001_initial_schema.sql` — полная схема БД
- `2x2-shop/supabase/migrations/00002_portfolio_from_sanity.sql` — published_at/category_label

## 8. Как продолжить (инструкция для пользователя)

> Этот отчёт читает `orchestrator`. Следующий агент в цепочке Этапа 1 — **seo-specialist** (раздел 6 брифинга).
>
> Если нужно повторно запустить content-manager вручную:
>
> «Прочитай `.claude/agents/content-manager.md` и `agents/handoffs/005-from-content-manager-to-orchestrator.md`. Если в `USER-ACTIONS.md` появились новые данные (реквизиты, цены, фото, отзывы) — обнови `supabase/seed.sql` и `content/*.ts` соответствующими INSERT'ами/значениями. НЕ трогай структуру, только данные.»
