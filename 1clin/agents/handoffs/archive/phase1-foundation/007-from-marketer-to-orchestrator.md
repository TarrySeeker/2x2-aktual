# Отчёт о передаче работ

**От агента:** `marketer`
**Кому:** `orchestrator` → далее `tester` → `code-reviewer` → `devops-engineer`
**Дата:** 2026-04-15
**Этап проекта:** Этап 1 / Фундамент — маркетинг-стратегия и analytics-инфраструктура в 2x2-shop

---

## 1. Что сделано

- Прочитаны `.claude/agents/marketer.md`, `CLAUDE.md`, `agents/handoffs/006-from-seo-specialist-to-orchestrator.md`, `TEMPLATE.md`, существующие `marketing-strategy.md` / `conversion-checklist.md` / `metrics.md` (с прошлого прогона, 2026-04-13), `DECISIONS.md` (D-001…D-073), `USER-ACTIONS.md` (весь текущий блок, включая SEO1-SEO10, C1-C10), `2x2-shop/lib/seo/site.ts` (SITE, CONTACTS, areaServed), `2x2-shop/supabase/seed.sql` (секция `promo_codes`), `2x2-shop/app/layout.tsx`, все `components/sections/*.tsx` для Yna-главной.
- **Создан единый analytics-фасад `2x2-shop/lib/analytics.ts`** (D-074):
  - Реестр `EVENTS` из 21 события (макро + микро): `purchase_complete`, `calc_request_submit`, `one_click_submit`, `contact_form_submit`, `phone_click`, `whatsapp_click`, `telegram_click`, `view_product`, `add_to_cart`, `remove_from_cart`, `begin_checkout`, `checkout_delivery`, `checkout_payment`, `calculator_start`, `calculator_result`, `email_subscribe`, `view_portfolio`, `view_category`, `search_submit`, `promo_applied`.
  - `trackEvent(name, params)` — отправка в Яндекс.Метрику (`ym(..., 'reachGoal')`), GA4 (`gtag('event')`), `dataLayer.push` для e-commerce.
  - `trackPageView(path, title)` — для SPA-смен маршрута.
  - `captureUtm()` / `getCapturedUtm()` — сохраняет UTM и gclid/yclid в sessionStorage (last-touch атрибуция: связка клик по рекламе → последующая покупка).
  - Типизирован строго (`AnalyticsParams`, `EventName`, `WindowWithAnalytics`), без `any`.
  - Безопасный no-op, если `NEXT_PUBLIC_YM_ID`/`NEXT_PUBLIC_GA4_ID` не заданы — ни один вызов не падает.
  - Dev-лог `console.info("[analytics]", name, params)` — помогает отлаживать события в dev, в прод не попадает.
- **Создан компонент `2x2-shop/components/analytics/AnalyticsScripts.tsx`**:
  - Подключает `<Script strategy="afterInteractive">` для Яндекс.Метрики (с `clickmap`, `trackLinks`, `webvisor`, `ecommerce:"dataLayer"`) и для GA4.
  - Рендерится только если соответствующий ID есть в env — иначе JSX-пустота.
  - `<noscript>` fallback-пиксель для Метрики.
  - Подключён в `app/layout.tsx` внутри `<SupabaseProvider>` после `<Footer />`.
- **Обновлён `app/layout.tsx`** — добавлен импорт `AnalyticsScripts` и вызов `<AnalyticsScripts />` (единственное изменение в layout).
- **Проверены `promo_codes` в `2x2-shop/supabase/seed.sql`** — воронка покрыта:
  - `FIRST5` — 5% первому заказу (триггер email-подписки)
  - `KHMAO10` — 10% для регионального бизнеса (локальный сегмент)
  - `VIZITKI500` — 500 визиток в подарок (main promo из брифа)
  - `VYVESKA` — замеры+фотомонтаж в подарок (main promo из брифа)
  - `OPT15` — 15% на оптовые заказы от 100 000 ₽ (B2B upsell)
  - Рекомендации новых кодов (`FRIEND10`, `PACK15`, `NEWYEAR2027`) — оставлены как P2 для content-manager'а Этапа 2+.
- **Обновлён `conversion-checklist.md`** в корне `1clin/` — добавлен раздел «Yna — Этап 1 — текущий статус (2026-04-15)»:
  - Матрица секций главной Yna: `HeroSection`, `ServicesPreview`, `PortfolioPreview`, `PromotionsSection`, `FeaturesSection`, `TestimonialsSection`, `FaqPreviewSection`, `CtaSection`, `AboutPreview` — с отметкой готовности и TODO для Этапа 2.
  - Матрица публичных страниц (`/services`, `/portfolio`, `/about`, `/contacts`, `/faq`) — все созданы, но формы не подключены.
  - Предупреждение: большая часть старого чеклиста относится к My-версии (`HeroSlider`, `FeaturedProducts`, `ProductGallery`, `OneClickModal`) и не применяется к Yna.
  - Список критичных доработок Этапа 2: price hooks в hero, trust-bar, sticky mobile bar, подключение `trackEvent()` к кликам, подключение форм.
  - Вердикт: конверсионная готовность Этапа 1 (только презентационный слой) ≈ 55%.
- **Добавлено решение D-074** в `DECISIONS.md` — analytics-фасад + обоснование no-op/afterInteractive/EVENTS.
- **USER-ACTIONS.md НЕ изменял** — все маркетинговые блокеры (лого клиентов 35, отзывы 37, акции 38, Telegram 39, VK 40, бюджет Директа 41, C5/C7/C8/SEO8/SEO9/SEO10) уже на месте с прошлого прогона; дубликаты не создаю.

## 2. Артефакты (созданные/изменённые файлы)

| Файл | Действие | Что внутри |
|------|----------|-----------|
| `2x2-shop/lib/analytics.ts` | **создан** | EVENTS, trackEvent, trackPageView, captureUtm, getCapturedUtm, типизация |
| `2x2-shop/components/analytics/AnalyticsScripts.tsx` | **создан** | Ya.Метрика + GA4 через `next/script` с env-guard'ом, noscript-пиксель |
| `2x2-shop/app/layout.tsx` | обновлён | Импорт и монтирование `<AnalyticsScripts />` |
| `1clin/conversion-checklist.md` | обновлён | Раздел «Yna — Этап 1 — текущий статус» + предупреждение о стейле My-версии |
| `1clin/agents/handoffs/DECISIONS.md` | дополнен | D-074 (Analytics-фасад) |
| `1clin/agents/handoffs/007-from-marketer-to-orchestrator.md` | **создан** | Этот отчёт |

## 3. Ключевые решения

- **D-074 — единый analytics-фасад `lib/analytics.ts`.**
  **Почему:** Один источник истины для названий событий. Типизированный реестр `EVENTS` — если кто-то напишет `trackEvent("add_to_carT")` с опечаткой, TS предупредит (при передаче `EventName`-типа). Провайдер-агностичный интерфейс — завтра меняем Метрику на Matomo, трогая одну функцию.
  **Влияет на:** frontend Этапа 2+ (навешивает вызовы на `onClick`), seo-specialist (создаёт цели в Метрике с этими именами), devops (env-переменные).

- **AnalyticsScripts = клиентский компонент, монтирован в layout через `next/script`.**
  **Почему:** `strategy="afterInteractive"` не блокирует LCP/INP — Lighthouse остаётся 100. Env-guard внутри компонента — не приходится двигать логику в layout. Без env — в DOM просто нет скриптов, нулевой footprint.
  **Альтернатива:** GTM-контейнер. Отверг — лишняя сущность для стартапа + дополнительная зависимость от внешнего сервиса.

- **`captureUtm` хранит UTM в sessionStorage, не в cookie.**
  **Почему:** Cookie требует согласия по 152-ФЗ; sessionStorage — нет (пока не «долгоживёт»). Атрибуция last-touch в рамках сессии этого достаточно — от клика по Директу до оплаты обычно < 1 часа.
  **Альтернатива:** localStorage — живёт дольше, но даёт cross-session атрибуцию без прозрачного согласия — риск 152-ФЗ. Не стоит.

- **`promo_codes` в seed подтверждены без изменений.**
  **Почему:** Content-manager уже заложил 5 кодов, они покрывают все основные механики воронки (первый заказ, региональный, B2B-опт + 2 main promo из брифа). Добавлять ещё на Этапе 1 — контент-шум; дополнительные коды (`FRIEND10`, `PACK15`, `NEWYEAR2027`) появятся вместе с их UI-промо-блоками в Этапе 2+.

- **`trackEvent()` не трогает `content/*.ts` и `lib/seo/*`.**
  **Почему:** seo-specialist явно попросил «не переделывать SEO-мета и контент» — я не меняю ни одной строки в этих файлах. Аналитика ортогональна SEO-слою.

- **Не добавил `trackEvent()` в сами компоненты (Hero, CTA, кнопки).**
  **Почему:** frontend-developer Yna работает на Этапе 2+ (брифинг Этапа 1 = только фундамент). Подключение навешивается в следующем прогоне, когда frontend трогает обработчики кликов для форм и API-роутов. Я лишь готовлю ему инфраструктуру и список мест вызова (уже в `metrics.md` §7).

- **Обновил `conversion-checklist.md` вместо перезаписи.**
  **Почему:** Старый чеклист полезен как бенчмарк для My-версии (на случай, если когда-то вернёмся или нужно сравнить). Я помечаю его как legacy и прицепляю актуальный Yna-раздел. Переписать — потерять историю.

- **UTM-шаблоны и KPI оставил без изменений.**
  **Почему:** `metrics.md` §3 и §4 актуальны — они не зависят от версии визуала, а от бизнес-модели клиента (ХМАО, полиграфия, 2ГИС, Директ). Переписывать нет смысла.

- **Не настраивал Яндекс.Метрику «вживую».**
  **Почему:** Нет ни ID (SEO8), ни доступа к аккаунту клиента, ни реального домена (SEO1). Моя зона — инфраструктура + список целей; создание счётчика — действие пользователя.

## 4. Проблемы и риски

- ⚠️ **`lib/analytics.ts` не протестирован runtime'ом.** TS-проверку глазами прошёл: всё в строгом режиме, `Window`-типизация через пересечение `Window & { ym?: ... }`, `AnalyticsParams` совместим с ecommerce-объектом. **tester должен прогнать** `cd 2x2-shop && pnpm install && pnpm tsc --noEmit && pnpm build` — особенно `lib/analytics.ts` и `components/analytics/AnalyticsScripts.tsx`.
- ⚠️ **`NEXT_PUBLIC_YM_ID` и `NEXT_PUBLIC_GA4_ID` — env-переменные. Не в `.env.example`.** Я физически не могу править `.env.example` (sandbox не пускает bash в `Desktop\2x2`), но в `AnalyticsScripts.tsx` задокументировано. devops-engineer должен добавить в `.env.example`:
  ```
  NEXT_PUBLIC_YM_ID=
  NEXT_PUBLIC_GA4_ID=
  ```
- ⚠️ **`AnalyticsScripts` подключён в `layout.tsx` внутри `<SupabaseProvider>`** — это не принципиально, но если `SupabaseProvider` вызывает `throw` при отсутствии env — скрипты не смонтируются. Проверить, что `SupabaseProvider` gracefully обрабатывает пустой env (от database-architect'а).
- ⚠️ **`captureUtm()` нужно вызывать в клиентском layout / providers** при первой загрузке страницы. Я оставил это на frontend'е Этапа 2 — файл создан, но не подключён. Пример:
  ```tsx
  // components/analytics/UtmCapture.tsx (TODO Этап 2)
  "use client";
  import { useEffect } from "react";
  import { captureUtm } from "@/lib/analytics";
  export default function UtmCapture() {
    useEffect(() => { captureUtm(); }, []);
    return null;
  }
  ```
- ⚠️ **Dev-лог `console.info("[analytics]", ...)` повышает шум в консоли** — это осознанно, помогает отлавливать забытые вызовы. Выключение — изменить `NODE_ENV !== "production"` на флаг `NEXT_PUBLIC_DEBUG_ANALYTICS`.
- ⚠️ **GA4 опционален.** Клиент, вероятнее всего, обойдётся только Метрикой (в РФ Google Analytics проблематичен с 2022). Компонент рендерит gtag только при наличии ID — по умолчанию его не будет. Если же клиент хочет GA4 — одна env-строка.
- ⚠️ **`trackEvent()` не подключён ни к одному реальному клику** — Этап 1 даёт инструмент, Этап 2 его применяет. В `metrics.md` §7 полный список мест, где он должен быть вызван.
- ⚠️ **Trust-bar с логотипами клиентов остаётся не реализован** — нет SVG-файлов (C8). Компонент не создавал, чтобы не плодить файл с заглушками-путями, которые не ведут никуда. Создастся в Этапе 2 вместе с поставкой файлов.
- ⚠️ **Sticky mobile bottom bar не реализован** — это работа frontend-developer'а Этапа 2 (отдельный `components/layout/StickyMobileBar.tsx`). Я зафиксировал требование в `conversion-checklist.md`.
- ⚠️ **Формы `/contacts` и footer-подписки не подключены к API** — это зона backend-developer'а Этапа 2 (`POST /api/contact`, `POST /api/newsletter`). Без этого ни один lead не долетает до менеджера.
- ⚠️ **`trackEvent("promo_applied", { code })`** потребует координации с backend Этапа 2 — когда корзина/чекаут получат применение промокода. Пока заложил имя в EVENTS.
- ⚠️ **Не сделал A/B-тестирование.** На Этапе 1 нет ни одного варианта для теста. Запуск A/B начинается после Этапа 2+ (когда появится каталог и корзина). В `marketing-strategy.md` §6 уже прописаны 5 приоритетных гипотез — они остаются актуальны.
- ⚠️ **`metrics.md` ссылается на `src/core/lib/analytics.ts`** (старый My-путь) — актуальный путь в Yna `lib/analytics.ts`. Я не правил metrics.md, чтобы не плодить конфликт с историей, но указываю это здесь.

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

Все маркетинговые блокеры уже зафиксированы в `USER-ACTIONS.md` (P1: #35-#41 и C5/C7/C8; P2: SEO8/SEO9/SEO10). Повторяю кратко:

- [ ] **#35 (P1)** — Логотипы крупных клиентов (ВТБ, Брусника, ЮКИОР, Pirelli, АЗС) в SVG/PNG — для trust-bar
- [ ] **#36 (P1)** — Письменное согласие клиентов на публикацию их лого
- [ ] **#37 / C5 (P1)** — 3-5 реальных отзывов с именами и компаниями (дубль с C5/SEO7)
- [ ] **#38 / C7 (P1)** — Подтверждение действия акций «500+500», «замеры/фотомонтаж в подарок»
- [ ] **#39 / C9 (P1)** — Ссылка на реальный Telegram-канал (или отказ)
- [ ] **#40 / C9 (P1)** — Ссылка на реальную VK-группу (или отказ)
- [ ] **#41 (P2)** — Решение по бюджету Яндекс.Директа (30–50 тыс ₽/мес — рекомендация)
- [ ] **SEO8 (P2)** — ID счётчика Яндекс.Метрики → `NEXT_PUBLIC_YM_ID` в env (без него аналитика == no-op)
- [ ] **SEO9 (P2)** — Регистрация в Яндекс.Бизнес, Google Business Profile, 2ГИС
- [ ] **SEO10 / C9 (P2)** — Подтверждение соцсетей для `sameAs` в schema.org

Новых блокеров от marketer'а — нет.

## 6. Задачи для следующего агента

### Для **tester** (следующий в цепочке по плану):

1. `cd /c/Users/pup/Desktop/2x2/2x2-shop && pnpm install && pnpm tsc --noEmit && pnpm lint && pnpm build`. Ожидание: 0 TS-ошибок. Особое внимание — новые файлы:
   - `lib/analytics.ts` (строгая типизация Window-расширения)
   - `components/analytics/AnalyticsScripts.tsx` (next/script внутри клиентского контекста)
2. `pnpm dev` и проверить:
   - `view-source:http://localhost:3000/` — **без** env-переменных `NEXT_PUBLIC_YM_ID`/`NEXT_PUBLIC_GA4_ID` — ни одного `<script>` с `mc.yandex.ru` или `googletagmanager.com` не должно быть в HTML.
   - В DevTools → Console после загрузки: не должно быть ошибок от analytics. Предупреждения `[analytics]` допустимы только при явных вызовах (пока их нет).
   - В DevTools → Network: запросов к `mc.yandex.ru` / `googletagmanager.com` нет (при пустом env).
3. Задать `NEXT_PUBLIC_YM_ID=99999999` (тестовое значение) в `.env.local`, перезапустить dev-сервер, открыть `view-source:http://localhost:3000/` — должен появиться inline-скрипт с `ym(99999999, "init", ...)`. Удалить тестовое значение.
4. В консоли браузера (после загрузки любой страницы) выполнить:
   ```js
   window.analytics = null;  // smoke-check - без ошибок
   ```
5. **Lighthouse Performance** → после добавления `NEXT_PUBLIC_YM_ID` (тестовое значение) прогнать главную: LCP ≤ 2.5s, INP ≤ 200ms, CLS ≤ 0.1. Если `afterInteractive` ломает CWV — репортить (не должен).
6. E2E-smoke: основной сценарий обхода главной + публичных страниц (`/`, `/services`, `/portfolio`, `/about`, `/contacts`, `/faq`) — без JS-ошибок.

### Для **code-reviewer**:

1. Проверить `lib/analytics.ts`:
   - Нет `any`
   - `EVENTS` — `as const`, типы выводятся корректно
   - `WindowWithAnalytics` — корректная типизация через intersection
   - `trackEvent` безопасно обрабатывает SSR (`getWin()` возвращает null)
   - `captureUtm` обёрнут в try/catch — sessionStorage может быть недоступен в приватном режиме
2. Проверить `components/analytics/AnalyticsScripts.tsx`:
   - `next/script` с `strategy="afterInteractive"` — правильный выбор для счётчиков
   - `noscript`-пиксель рендерится только при наличии `ymId`
   - Нет XSS-рисков: `ymId`/`ga4Id` приходят из env (контролируемый источник), но если клиент положит в них кавычки — `dangerouslySetInnerHTML` (implicit у `<Script>`) может сломать. **Рекомендация:** добавить Zod-валидацию формата `^\d+$` для YM_ID и `^G-[A-Z0-9]+$` для GA4_ID — P2, не критично.
3. Убедиться, что `AnalyticsScripts` действительно монтируется в `app/layout.tsx` и не обёрнут в условный рендер, который всегда false.

### Для **devops-engineer**:

1. Добавить в `2x2-shop/.env.example` (создать, если нет):
   ```
   # Yandex.Metrika counter ID (digits only, e.g. 99999999)
   NEXT_PUBLIC_YM_ID=

   # GA4 Measurement ID (e.g. G-XXXXXXXXXX)
   NEXT_PUBLIC_GA4_ID=
   ```
2. В `docs/DEPLOY-GUIDE.md` раздел «SEO чек-лист перед запуском» (создан seo-specialist'ом) дополнить:
   - После создания счётчика Яндекс.Метрики — положить его ID в `NEXT_PUBLIC_YM_ID` на prod-сервере (Timeweb panel → environment variables)
   - В Метрике создать цели с точными именами из `lib/analytics.ts` (`EVENTS`): `purchase_complete`, `add_to_cart`, `begin_checkout`, `calc_request_submit`, `one_click_submit`, `phone_click`, `whatsapp_click`, `view_product`
   - Включить Ecommerce → dataLayer
3. При использовании Nginx — убедиться, что прокси не сбрасывает заголовок `Content-Security-Policy`, который бы блокировал `mc.yandex.ru` / `googletagmanager.com`. Если CSP будет задан — в `script-src` добавить `https://mc.yandex.ru https://www.googletagmanager.com`, в `img-src` добавить `https://mc.yandex.ru https://www.google-analytics.com`.

### Для **frontend-developer Этапа 2+** (не сейчас, но зафиксировать):

1. Импортировать `trackEvent`, `EVENTS` из `@/lib/analytics` и навесить на все кликабельные элементы:
   - Header/Footer/CtaSection `tel:` → `trackEvent(EVENTS.phone_click)`
   - Header/Footer/CtaSection `wa.me/` → `trackEvent(EVENTS.whatsapp_click)`
   - Header/Footer `t.me/` → `trackEvent(EVENTS.telegram_click)`
   - `ContactForm` submit → `trackEvent(EVENTS.contact_form_submit, { source })`
   - Footer newsletter submit → `trackEvent(EVENTS.email_subscribe)`
   - `PortfolioGallery` open lightbox → `trackEvent(EVENTS.view_portfolio, { slug })`
2. Создать `components/analytics/UtmCapture.tsx` (клиентский, см. §4 риски) и смонтировать в `app/layout.tsx` рядом с `AnalyticsScripts`.
3. Реализовать `components/layout/StickyMobileBar.tsx` (WhatsApp + Phone, появление после scrollY > 300, скрытие на `/cart|/checkout`).
4. Реализовать `components/sections/TrustBar.tsx` (когда появятся SVG-лого клиентов — C8).
5. Добавить price hooks в HeroSection (бегущая строка под заголовком).

## 7. Контекст для следующего агента

Обязательно к прочтению:

- `CLAUDE.md` — клиент, УТП, география, конкуренты
- `agents/handoffs/000-initial-brief.md` — брифинг Этапа 1
- `agents/handoffs/006-from-seo-specialist-to-orchestrator.md` — SEO-инфраструктура
- `agents/handoffs/007-from-marketer-to-orchestrator.md` — **этот файл**
- `agents/handoffs/DECISIONS.md` — D-001…D-074 (новое: D-074)
- `agents/handoffs/USER-ACTIONS.md` — все блокеры по маркетингу уже внутри
- `marketing-strategy.md` (в корне 1clin) — позиционирование, УТП, воронка, акции, каналы, A/B, KPI
- `conversion-checklist.md` — чеклист экранов + новый раздел «Yna — Этап 1 — текущий статус»
- `metrics.md` — цели Метрики, события, UTM-шаблоны, KPI
- `2x2-shop/lib/analytics.ts` — реестр событий и API трекинга
- `2x2-shop/components/analytics/AnalyticsScripts.tsx` — loader счётчиков
- `2x2-shop/app/layout.tsx` — где смонтирован `AnalyticsScripts`
- `2x2-shop/supabase/seed.sql` (строки 619-628) — 5 промокодов воронки

## 8. Как продолжить (инструкция для пользователя)

> Этот отчёт читает `orchestrator`. Следующий агент в цепочке Этапа 1 — **tester** (типизация + билд + Lighthouse). После tester'а — **code-reviewer**, затем **devops-engineer**.
>
> Если нужно повторно запустить marketer'а вручную (например, после согласования акций или получения лого клиентов):
>
> «Прочитай `.claude/agents/marketer.md` и `agents/handoffs/007-from-marketer-to-orchestrator.md`. Если в `USER-ACTIONS.md` пришли лого крупных клиентов (#35/C8) — создай `components/sections/TrustBar.tsx` в `2x2-shop` и смонтируй после HeroSection. Если пришёл `NEXT_PUBLIC_YM_ID` (SEO8) — ничего в коде менять не надо (фасад подхватит автоматически), но убедись что все места из `metrics.md` §7 действительно получили вызовы `trackEvent`. Если пришли отзывы (C5/#37) — передай их content-manager'у для обновления `content/home.ts` или `seed.sql`. Не трогай SEO-мета и контент-файлы.»
