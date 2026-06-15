# Отчёт о передаче работ

**От агента:** `marketer`
**Кому:** `orchestrator` → `tester` (звено 006 Этапа 2)
**Дата:** 2026-04-15
**Этап проекта:** `Этап 2 — Каталог / Карточка / Калькулятор (звено 006 — маркетинговый аудит)`

---

## 1. Что сделано

1. **Проведён конверсионный аудит Stage 2** UI (каталог, карточка товара, модалки, калькулятор, блог, `/privacy`, `/calculator` hub) против кода в `C:\Users\pup\Desktop\2x2\2x2-shop\`. Реально прочитан код: `app/page.tsx`, `HeroSection.tsx`, `app/product/[slug]/page.tsx`, `ProductInfo.tsx`, `ProductCalculator.tsx`, `StickyMobileBar.tsx`, `ProductCard.tsx`, `OneClickModal.tsx`.
2. **Найдены 4 критичные дыры (H1–H4)** — две блокируют запуск:
   - **H1 (🔴 P0):** На desktop `/product/[slug]` для `pricing_mode='fixed'` и `quote` **нет ни одной CTA-кнопки**. `ProductInfo.tsx` рендерит только badges, заголовок, описание, rating и price-card. `StickyMobileBar` = только `<lg`. Desktop-пользователь видит цену и не может ничего заказать.
   - **H2 (🟡 P1):** `/` hero — нет price-hook и trust-bar. CTA «Обсудить проект» слабее «Рассчитать стоимость» для SEO-трафика.
   - **H3 (🟡 P1):** `StickyMobileBar` для `calculator`-режима кладёт в корзину **стартовую** цену вместо рассчитанной (`ProductCalculator.total`). Две истины → ошибки в заказе.
   - **H4 (🔴 P0):** `trackEvent()` не дёргается нигде в Stage 2 UI. KPI воронки (G1–G6, M1–M12) измерять нечем. Запуск Я.Директа без этого = деньги в мусор.
3. **Найдены 6 средних проблем (M1–M6):** слабый CTA-label `Подробнее` в `ProductCard` для fixed, нет CTA внутри `ProductTabs`, нет inline-CTA в блоге, `/calculator` hub без social proof, нет countdown в акциях, `/contacts` форма без API/трекинга.
4. **Отмечены 8 хорошо сделанных элементов** Stage 2 (модалки, калькулятор, breadcrumbs, /privacy, dynamic OG и т.д.).
5. **Обновлён `conversion-checklist.md`** — добавлен раздел «Yna — Этап 2 — конверсионный аудит (2026-04-15, marketer)» с детальными рекомендациями для frontend-developer и designer'а по каждой дыре. Обновлена сводная таблица (средний показатель по Этапу 2 сейчас ~62%, после fix H1+H4 ожидаем ≥80%).
6. **Обновлён `marketing-strategy.md`** — добавлен «Addendum — Этап 2» с ключевыми выводами, матрицей приоритетов (P0/P1/P2), обновлёнными A/B-тестами T1–T6, новыми гипотезами по каналам и пересмотренными KPI с учётом реальности Stage 2.
7. **Обновлён `metrics.md`** — добавлен «Addendum — Этап 2» с картой из 20+ точек вызова `trackEvent()` (список файлов + событий + параметров), 6 новыми KPI (CR calculator → lead, CR blog → lead, % лидов из калькулятора и т.д.) и примером purchase-события для e-commerce dataLayer.
8. **Добавлено 6 решений D-111..D-116** в `DECISIONS.md` (hero-CTA, ProductInfo CTA fix, StickyMobileBar fix, analytics обязательна перед запуском, hero price-hook, TrustBar).
9. **Добавлено 14 пунктов M-E2-1..M-E2-14** в `USER-ACTIONS.md` (блок «Marketing — добавлено marketer'ом (Этап 2, 2026-04-15)») — P0/P1/P2 приоритеты.

---

## 2. Артефакты (созданные/изменённые файлы)

Все пути относительно `C:\Users\pup\Desktop\WORK\1clin\`. Код в `2x2-shop` **не трогал** — только документацию и рекомендации в md-файлах.

### Изменённые файлы

| Файл | Что изменено |
|------|-----------|
| `conversion-checklist.md` | Добавлен раздел «Yna — Этап 2 — конверсионный аудит (2026-04-15, marketer)» (≈150 строк): критичные дыры H1–H4, средние M1–M6, сводная таблица, Definition of Done. |
| `marketing-strategy.md` | Добавлен «Addendum — Этап 2» (≈80 строк): ключевые выводы, матрица приоритетов P0/P1/P2, пересмотренные A/B-тесты T1–T6, новые каналы-гипотезы, обновлённые KPI, launch-чеклист. Обновлена дата в шапке. |
| `metrics.md` | Добавлен «Addendum — Этап 2» (≈70 строк): карта `trackEvent()` для Stage 2 UI (20+ точек), новые KPI (CR calculator→lead и т.д.), e-commerce purchase-событие. |
| `agents/handoffs/DECISIONS.md` | +D-111, D-112, D-113, D-114, D-115, D-116 (блок «Stage 2 — Marketing audit»). |
| `agents/handoffs/USER-ACTIONS.md` | +блок «Marketing — добавлено marketer'ом (Этап 2, 2026-04-15)» с M-E2-1..M-E2-14. |
| `agents/handoffs/006-from-marketer-to-orchestrator.md` | Этот отчёт. |

### НЕ трогал

- Весь код в `C:\Users\pup\Desktop\2x2\2x2-shop\` — не моя зона. Мой вывод — рекомендации frontend-developer'у.
- `seo-report.md`, `CLAUDE.md`, `instruction.md`, `01-..11-*.md` — только читал.
- Никакие `*.ts`/`*.tsx`/`*.sql`/`*.json` файлы.

---

## 3. Ключевые решения

Полные обоснования — в `DECISIONS.md` D-111..D-116. Краткий свод:

- **D-111:** Primary hero-CTA меняется с `Обсудить проект → /contacts` на `Рассчитать стоимость → /calculator`.
  **Почему:** холодный SEO-трафик ищет «сколько стоит», калькулятор — главный дифференциатор (D-110 seo-specialist). Вести пользователя надо в калькулятор, а не в контакты.

- **D-112 (P0):** `ProductInfo.tsx` desktop обязан иметь свой CTA-блок (1–2 кнопки по `pricing_mode`). Это не нарушение D-091 — тот был про `ProductCard`, не про `ProductInfo`.
  **Почему:** сейчас desktop для fixed/quote — без кнопок вообще. Это катастрофа по CR.

- **D-113:** `StickyMobileBar` для `calculator` — только якорь цены, без primary CTA (либо scroll к `#calculator`).
  **Почему:** текущая реализация шлёт в корзину `product.price`, игнорируя `ProductCalculator.total`. Один источник истины.

- **D-114 (P0):** `trackEvent()` обязателен перед запуском. 20+ точек вызова — в `metrics.md` addendum.
  **Почему:** без аналитики KPI воронки измерять нечем, ROI Я.Директа посчитать нельзя. Это не nice-to-have.

- **D-115:** Hero price-hook — строка с 3 якорными ценами (визитки 1,7 ₽/шт · буквы 150 ₽/см · вывески 5 000 ₽).
  **Почему:** главный дифференциатор «цены публичны» должен быть видимым ДО клика в каталог.

- **D-116:** TrustBar — новая секция между Hero и AboutPreview. Пока нет лого (C8) — текстовый fallback.
  **Почему:** B2B-покупатель смотрит «кому продавали» до заполнения формы. Социальное доказательство выше fold = выше CR.

**Не-решения** (просто рекомендации без новой D-записи):

- `ProductCard` label `Подробнее` для fixed → `Заказать` — в бэклог P2, не критично.
- `ProductTabs` inline-CTA — P2, требует нового компонента `InlineContactCta`.
- Countdown в акциях — P2, требует поля `valid_until` в БД.

---

## 4. Проблемы и риски

- ⚠️ **Я не имею возможности проверить, как реально ведёт себя desktop fixed-товар** — нет возможности запустить dev-сервер. Вывод по H1 сделан чтением кода `ProductInfo.tsx` (нет Button-импорта, нет handleOneClick). Риск: если где-то глубже в дереве компонентов есть скрытая CTA — моя оценка завышена. **Tester должен подтвердить через реальный запуск.**

- ⚠️ **Лого клиентов (M-E2-1) — блокер для TrustBar**, но пользователь, скорее всего, не предоставит их сразу (C8 висит ещё с Этапа 1). Предлагаю frontend-developer'у сделать `TrustBar.tsx` уже сейчас с текстовым fallback — когда лого появятся, заменяем текст на `<Image>`.

- ⚠️ **А/Б-тесты T1–T6 требуют минимум 200+ уникальных/день** — в первый месяц запуска трафика не хватит. Запускать тесты только после 1-го месяца warm-up. Пересмотрел KPI 1-го месяца (CR 1.5% вместо 3%) — это реалистично для холодного старта.

- ⚠️ **H1 fix не проверен на конфликт с дизайн-системой Yna** — designer делал ProductInfo с акцентом «чистый layout, цена в карточке без кнопки». Добавление 2 кнопок может нарушить визуальный баланс. Рекомендую designer'у вернуться и согласовать с frontend-developer'ом стилистику блока (предлагаю: кнопки в том же `<div className="rounded-2xl border...">` что и `PriceTag`, но flex-col sm:flex-row).

- ⚠️ **Реальных отзывов нет** (M-E2-2) — `TestimonialsSection` на заглушках. Без настоящих отзывов с именами B2B-воронка недостроена. Это низко-висящий фрукт, но требует ручной работы клиента.

- ⚠️ **Я.Метрика не подключена** — пересекается с SEO-E2-6 и M-E2-4. Если пользователь не создаст счётчик и не пришлёт ID, даже после fix H4 `trackEvent()` будет делать `window.ym(undefined, ...)` — no-op.

- ⚠️ **UTM-шаблоны в `metrics.md` §3** не встроены в рекламу — это ручная работа клиента при создании кампаний в Я.Директ.

- ⚠️ **Маркетинговые рекомендации часто пересекаются с зоной content-manager'a** (тексты CTA, названия акций, slogan). Если content-manager в следующих звеньях решит, что мой «Рассчитать стоимость» звучит не по бренду — он может переписать. Я не блокирую.

---

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

Полный список в `USER-ACTIONS.md` секция **«Marketing — добавлено marketer'ом (Этап 2, 2026-04-15)»** — M-E2-1..M-E2-14. Свод по приоритетам:

### 🔴 P0 (нельзя запускать без этого)

- [ ] **M-E2-1** — Лого ВТБ/Брусника/ЮКИОР/Pirelli/АртСевер (SVG/PNG) + согласие на публикацию. **Пересекается с C8.**
- [ ] **M-E2-2** — 3–5 реальных отзывов с именами, городом, текстом (замена заглушек в `TestimonialsSection`).
- [ ] **M-E2-3** — Согласование KPI-таргетов (CR ≥3.5%, средний чек, % органики) и бюджета на Я.Директ.
- [ ] **M-E2-4** — Яндекс.Метрика + GA4 счётчики, ID в `.env` (`NEXT_PUBLIC_YANDEX_METRICA_ID`, `NEXT_PUBLIC_GA_ID`). **Пересекается с SEO-E2-6.**

### 🟡 P1 (важно в первый месяц)

- [ ] **M-E2-5** — Бюджет Я.Директ на 3 месяца (рекомендация 30–50 тыс/мес)
- [ ] **M-E2-6** — Telegram-канал компании (имя, аватар, описание)
- [ ] **M-E2-7** — 2ГИС, Яндекс.Бизнес, Google Business Profile (локальный SEO)
- [ ] **M-E2-8** — Подтвердить промокоды `FIRST5`/`FRIEND10`/`PACK15`/`NEWYEAR2027`
- [ ] **M-E2-9** — SMTP/Resend/Brevo для email-триггеров
- [ ] **M-E2-10** — WhatsApp Business с быстрыми ответами

### 🟢 P2 (полировка 1–3 месяца)

- [ ] **M-E2-11** — Фото менеджера/владельца для `/about` (пересекается с SEO-E2-5, C6)
- [ ] **M-E2-12** — Согласие (NDA?) на публикацию кейсов ВТБ/Брусника/ЮКИОР
- [ ] **M-E2-13** — А/Б-тесты T1–T6 стартуют после 200+ уникальных/день
- [ ] **M-E2-14** — Подтвердить, что акция «500+500» всё ещё актуальна

**Блокеров P0 для следующего агента (`tester`) нет** — tester может работать на моках/заглушках. Но без fix H1+H4 нельзя закрывать Этап 2 как готовый к запуску.

---

## 6. Задачи для следующего агента (`tester`)

Следующий по цепочке Этапа 2 — `tester` (звено 007 Этапа 2, т.к. 006 забрал marketer).

### 6.1 Валидация маркетинговых находок

1. **Подтвердить H1 (desktop без CTA для fixed/quote):**
   - Запустить `pnpm dev`, открыть в браузере `/product/<slug-фиксированной-услуги>` (например, визитки).
   - Проверить viewport ≥1024px (desktop). Убедиться, что в правой колонке (`ProductInfo`) под `PriceTag` НЕТ кнопок «В корзину»/«1 клик»/«Заказать».
   - Если кнопки есть — значит H1 неверен, и моя рекомендация D-112 не нужна.
   - Аналогично для `quote`-товара (например, вывеска, крышная вывеска) — должно быть то же.

2. **Подтвердить H3 (StickyMobileBar для calculator):**
   - Mobile viewport (<1024px), `/product/<calculator-товар>`.
   - Крутануть калькулятор до суммы 12 500 ₽.
   - Нажать на StickyMobileBar primary-кнопку.
   - Проверить, что в корзину ушло именно **12 500 ₽**, а не `product.price` стартовой.
   - Если ушла стартовая — баг подтверждён.

3. **Подтвердить H4 (нет trackEvent):**
   - Открыть DevTools → Console.
   - Кликнуть по `tel:+79324247740` в хедере, wa.me в футере, `CtaSection` кнопкам.
   - Проверить, что в консоли **нет** логов `[analytics] trackEvent('phone_click', ...)` или подобных.
   - Alternatively: grep `lib/analytics.ts` → посмотреть, где используется `trackEvent` (`grep -r "trackEvent" components/ app/`).
   - Если ни в одном компоненте Stage 2 UI нет вызова — H4 подтверждён.

### 6.2 Стандартные задачи tester'а для Этапа 2

1. **`pnpm typecheck && pnpm build && pnpm lint`** — первое, что нужно прогнать. Особое внимание к:
   - `app/blog/[slug]/page.tsx` (async params, generateStaticParams, generateMetadata)
   - `app/opengraph-image.tsx`, `app/blog/[slug]/opengraph-image.tsx` (edge runtime, `next/og`)
   - `app/calculator/page.tsx` (lucide-react импорты, JSON-LD FAQPage)
   - `components/blog/SimpleMarkdown.tsx` (ReactNode типизация)
   - `app/privacy/page.tsx`
2. **Lighthouse ≥ 90** (SEO / Performance / A11y / Best Practices) на всех новых роутах: `/catalog`, `/catalog/[cat]`, `/product/[slug]`, `/blog`, `/blog/[slug]`, `/calculator`, `/privacy`.
3. **Rich Results Test** на `/`, `/blog`, `/blog/<slug>`, `/calculator`, `/product/<slug>` (список из handoff'a seo-specialist'a).
4. **Dynamic OG curl-проверка** — из SEO handoff'a.
5. **Sitemap + robots** — из SEO handoff'a.
6. **A11y через axe-core** — из SEO handoff'a.
7. **Mobile viewport 375/414** — из SEO handoff'a.
8. **Внутренняя перелинковка блога** — из SEO handoff'a.
9. **Конфликт OG-image на `/blog/<slug>`** — из SEO handoff'a.

### 6.3 E2E-сценарии (Playwright), приоритет для tester'a

- **E1 (P0):** Desktop `/product/vizitki-standart` → клик `Купить в 1 клик` → модалка → заполнение → submit → toast «Заявка принята». **Сейчас этот тест упадёт на шаге 2** (нет кнопки) — если упал, значит H1 подтверждён, и это блокер.
- **E2 (P0):** Mobile `/product/vizitki-standart` → StickyMobileBar → `Купить в 1 клик` → модалка → submit.
- **E3 (P1):** Desktop `/product/svetovye-bukvy` → ProductCalculator → накрутка параметров → клик `В корзину` → открыть корзину → проверить, что цена равна `total` из калькулятора.
- **E4 (P1):** `/catalog` → фильтры → `ProductCard` клик → `/product/[slug]` → back → filter state сохранён.
- **E5 (P2):** `/blog` → `/blog/<slug>` → related post → `/blog/<other-slug>`.

### 6.4 Не трогать

- Марктинговые md-файлы (`marketing-strategy.md`, `conversion-checklist.md`, `metrics.md`) — моя зона.
- JSON-LD билдеры в `lib/seo/*` — зона seo-specialist'а.
- API-роуты и Supabase — зона backend-developer'а.
- Тексты в `.tsx` и `blog-starters.ts` — зона content-manager'а.
- `DECISIONS.md` D-*, `USER-ACTIONS.md` — добавлять только свои пункты.

---

## 7. Контекст для следующего агента

Обязательное чтение (в порядке приоритета):

1. `CLAUDE.md` — общий брифинг
2. `agents/handoffs/000-initial-brief.md` — Этап 2 брифинг
3. `agents/handoffs/004-from-backend-developer-to-orchestrator.md` — API-контракты
4. `agents/handoffs/005-from-content-manager-to-orchestrator.md` — тексты и микрокопия
5. `agents/handoffs/005-from-seo-specialist-to-orchestrator.md` — SEO и blog/calculator роуты
6. **Этот файл** (`006-from-marketer-to-orchestrator.md`) — конверсионный аудит
7. `agents/handoffs/DECISIONS.md` — D-090..D-116
8. `agents/handoffs/USER-ACTIONS.md` — все блоки Stage 2
9. `agents/tester.md` — твоя роль
10. `conversion-checklist.md` — раздел «Yna — Этап 2»
11. `marketing-strategy.md` — Addendum Этап 2
12. `metrics.md` — Addendum Этап 2
13. Файлы для валидации H1–H4:
    - `C:\Users\pup\Desktop\2x2\2x2-shop\components\shop\product\ProductInfo.tsx`
    - `C:\Users\pup\Desktop\2x2\2x2-shop\components\shop\product\StickyMobileBar.tsx`
    - `C:\Users\pup\Desktop\2x2\2x2-shop\components\shop\product\ProductCalculator.tsx`
    - `C:\Users\pup\Desktop\2x2\2x2-shop\components\sections\HeroSection.tsx`
    - `C:\Users\pup\Desktop\2x2\2x2-shop\lib\analytics.ts` (если существует)

---

## 8. Как продолжить (инструкция для пользователя)

> Скрипт `./run-agents.sh` сам запустит следующего агента (`tester`). Если работаешь вручную — открой новый диалог Claude Code и напиши:
> «Прочитай `agents/tester.md`, `agents/handoffs/005-from-seo-specialist-to-orchestrator.md`, `agents/handoffs/006-from-marketer-to-orchestrator.md`, продолжи работу по Этапу 2 (звено 007). Особое внимание валидации H1–H4 из маркетингового аудита.»

---

## 9. Checklist самоконтроля marketer

- [x] Прочитан `CLAUDE.md`
- [x] Прочитан `marketer.md` (своя инструкция)
- [x] Прочитан входной handoff `005-from-seo-specialist-to-orchestrator.md`
- [x] Прочитан предыдущий `005-from-content-manager-to-orchestrator.md` для контекста
- [x] Прочитан `conversion-checklist.md` (текущее состояние)
- [x] Прочитан `marketing-strategy.md` (текущее состояние)
- [x] Прочитан `metrics.md` (текущее состояние)
- [x] Прочитан реальный код Stage 2: `ProductInfo.tsx`, `ProductCalculator.tsx`, `StickyMobileBar.tsx`, `ProductCard.tsx`, `OneClickModal.tsx`, `HeroSection.tsx`, `app/page.tsx`, `app/product/[slug]/page.tsx`
- [x] `conversion-checklist.md` — добавлен раздел «Yna — Этап 2 — конверсионный аудит»
- [x] `marketing-strategy.md` — добавлен «Addendum — Этап 2»
- [x] `metrics.md` — добавлен «Addendum — Этап 2» с картой `trackEvent()`
- [x] `DECISIONS.md` — +D-111..D-116
- [x] `USER-ACTIONS.md` — +M-E2-1..M-E2-14
- [x] Handoff сохранён (этот файл)
- [ ] Fix H1+H4 — **на frontend-developer Этапа 2.5**
- [ ] Лого клиентов + отзывы — **на пользователя** (M-E2-1, M-E2-2)
- [ ] Я.Метрика/GA4 подключены — **на пользователя** (M-E2-4)
- [ ] A/B-тесты T1–T6 — **после первого месяца** warm-up трафика

---

## 10. Краткое резюме для оркестратора

**Что сделано:** Полный конверсионный аудит Stage 2 UI. Найдено 2 критичных дыры (H1 — нет CTA на desktop product page для fixed/quote; H4 — нет `trackEvent()` в Stage 2 UI) и 2 средних (H2 — слабый hero, H3 — StickyMobileBar ломает цену калькулятора). Дана матрица приоритетов P0/P1/P2 с точными рекомендациями frontend-developer'у для каждого файла. Обновлены 3 маркетинговых md-файла (`conversion-checklist.md`, `marketing-strategy.md`, `metrics.md`). Добавлено 6 решений в `DECISIONS.md` и 14 пунктов в `USER-ACTIONS.md`.

**Рекомендованный следующий агент:** `tester` (звено 007) — проверить `pnpm build`, пройти стандартные E2E/Lighthouse/A11y проверки из SEO handoff'a, **валидировать H1–H4** (отдельный приоритетный блок E1–E3 в разделе 6.3).

**После tester'а:** если H1/H4 подтверждены как баги — нужен возврат к `frontend-developer` для Stage 2.5 fix (правки `ProductInfo.tsx`, `StickyMobileBar.tsx`, подключение `trackEvent()` в 20+ точках, Hero price-hook, TrustBar). Только после этого можно закрывать Этап 2 и переходить к `code-reviewer` + `devops-engineer`.

**Блокеры от пользователя (P0 перед запуском):** лого клиентов (C8 / M-E2-1), реальные отзывы (M-E2-2), ID Я.Метрики и GA4 (SEO-E2-6 / M-E2-4), согласование KPI и бюджета (M-E2-3, M-E2-5).
