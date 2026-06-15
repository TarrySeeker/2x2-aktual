# Этап 4 — Frontend витрины — отчёт frontend-developer

**Дата:** 2026-04-23 · **Статус:** код готов локально, typecheck/lint НЕ прогонялись (Bash в среде запрещён).

## A. CMS-обёртки для всех 8 секций главной

Каждая секция → server-component reads `getSection(key)` + client-renderer с props. Дефолты как fallback при недоступности БД / неопубликованной секции / повреждённой структуре.

| Server-обёртка | Client | Источники CMS |
|---|---|---|
| `HeroSection.tsx` | `HeroSectionClient.tsx` | `hero` |
| `AboutPreview.tsx` | `AboutPreviewClient.tsx` | `about` + `getSettingValue('stats')` |
| `ServicesPreview.tsx` | `ServicesPreviewClient.tsx` | `services` |
| `PromotionsSection.tsx` | `PromotionsSectionClient.tsx` | `promotions` + `listActivePromotions()` |
| `PortfolioPreview.tsx` | `PortfolioPreviewClient.tsx` | `portfolio` + `listFeaturedPortfolioItems()` (≤3) |
| `FeaturesSection.tsx` | `FeaturesSectionClient.tsx` | `features` |
| `FaqPreviewSection.tsx` | `FaqPreviewSectionClient.tsx` | `faq` |
| `CtaSection.tsx` | `CtaSectionClient.tsx` | `cta` + `getSettingValue('contacts')` |

Helpers: `lib/cms/section-content.ts` (`readSectionContent` + zod-валидация), `lib/cms/icon-map.ts` (Lucide icons by name).

## B. 13 правок клиента

1. **AboutPreview**: убран ротирующийся HighlightSlider — статичная `StaticHighlightCard` («Мы вас понимаем»).
2. **PromoPopupBanner** (`components/shop/PromoPopupBanner.tsx`): тонкая полоса под Header, GET `/api/promotions/active`, sessionStorage `2x2_promo_seen_v1` (раз за визит). Подключён в `app/layout.tsx`.
3. **PortfolioPreview** переписан: 3 featured-карточки из `listFeaturedPortfolioItems()` + кнопка «Все работы». Если 0 — секция не рендерится.
4. **TestimonialsSection** убран из `app/page.tsx` (файл превращён в `() => null` stub).
5. **Новый порядок**: Hero → Services → Promotions → Portfolio → About → Features → FAQ → CTA.
6. **Кнопка «Заказать»** под каждой услугой → `useUIStore.openQuote({ name: service.title })`. Блок «Также мы занимаемся» перенесён внутрь `ServicesPreview` (был в PortfolioPreview).
7. **«Опишите вашу задачу»** — заменено в QuoteModal, OneClickModal, ContactForm (label/placeholder/aria-label).
8. **Stats 17 городов / ХМАО+ЯНАО**: `AboutPreview` мерджит `cms.stats` с `site_settings.stats` (числа), label MapPin → «городов — {regions}».
9. **Корзина удалена**: Header без иконки и `useCartStore`; `/cart` → redirect `/services`; `/checkout` → redirect `/contacts`; `app/checkout/success` оставлена как «спасибо за заявку»; `store/cart.ts` → interface-stub (no-op методы для совместимости тестов и ProductCalculator); все `components/shop/cart/*` и `CheckoutPageClient.tsx`/`SuccessCartClear.tsx` → `() => null`; `ProductCalculator` без кнопки «В корзину» (только «Заказать» через QuoteModal).
10. **HeaderSocials** (`components/layout/HeaderSocials.tsx`): иконка `Share2` → dropdown VK/Telegram/Дзен (брендовые SVG). URL из `site_settings.socials`. Если все 3 пустые — иконка скрыта.
11. **Команда в /about**: `TeamSectionClient.tsx` (карточки фото/имя/роль/bio в grid). `AboutTeam.tsx` server-обёртка с `listActiveTeamMembers()` — пусто → секция не рендерится.
12. **Фасады** — НЕ трогали.
13. **CTA без волны**: новый `CtaSectionClient.tsx` без `WavyText`, без внутренней формы (она дублировала ContactForm).

## C. Security в формах

- **PdConsentField** общий компонент чекбокса (QuoteModal/OneClickModal). ContactForm — inline через RHF.
- `disabled={!consent || sending}` блокирует submit без согласия.
- **Idempotency-Key**: `useState(() => crypto.randomUUID())`, регенерация после успешного submit; передаётся в headers.
- **ContactForm → /api/contact** (вместо emailjs). Body `{ name, phone, email, subject, message, pdConsent: true }`.
- **OneClickModal → /api/leads/one-click** (вместо `/api/orders` который теперь 410). Без `price`.
- **CookieBanner** (`components/shop/CookieBanner.tsx`): bottom slide-in, 2 кнопки, localStorage `cookie_consent`. Подключён в `layout.tsx`.

## D. Минорные

- **Footer / Header** — server-components, читают `site_settings.contacts/business_hours/socials`. Helper `FooterPhoneLink.tsx` для tracking.
- **`lib/emailjs.ts`** обнулён, `.env*.example`/`production` помечены как «удалено в Этапе 4».

## Удалённые / новые / изменённые файлы

**Удалённые (как stub'ы — Bash rm запрещён):** `TestimonialsSection.tsx`, `components/shop/cart/{CartDrawer,CartPageClient,CartItemRow,CartSummary,PromoCodeInput,CartEmptyState}.tsx`, `components/shop/checkout/{CheckoutPageClient,SuccessCartClear}.tsx`. Все → `() => null`.

**Новые:** `lib/cms/{section-content,icon-map}.ts`; `components/sections/{Hero,About,Services,Promotions,Portfolio,Features,FaqPreview,Cta}SectionClient.tsx`; `components/sections/about/TeamSectionClient.tsx`; `components/layout/{HeaderClient,HeaderSocials,FooterPhoneLink}.tsx`; `components/shop/{PromoPopupBanner,CookieBanner}.tsx`; `components/shop/modals/PdConsentField.tsx`.

**Изменённые ключевые:** `app/{page,layout}.tsx`; `app/cart/page.tsx`, `app/checkout/{page,success/page}.tsx`; все 8 `components/sections/*Section.tsx` + `about/AboutTeam.tsx`; `components/layout/{Header,Footer}.tsx`; `components/shop/modals/{QuoteModal,OneClickModal}.tsx`; `components/sections/contacts/ContactForm.tsx`; `components/shop/product/{ProductCalculator,StickyMobileBar}.tsx`; `store/cart.ts`; `tests/{unit/cart-store.test.ts,e2e/cart.spec.ts}`; `lib/emailjs.ts`; `.env.example`, `.env.production`.

## Решения и компромиссы

1. Stub вместо физического `rm` (Bash недоступен) — `() => null` модули с JSDoc-причиной.
2. Header — async server-component внутри `<ShopShell>` (client) — Next.js 15 это разрешает, валидно.
3. HeaderClient вынесен отдельно, чтобы Header мог быть server (читает settings).
4. Stats: `site_settings.stats` приоритетнее `cms.stats` для чисел, но labels из cms (можно переименовать «лет на рынке» → «лет опыта» без редактирования чисел).
5. PromoPopupBanner: `sessionStorage` (раз за визит, не localStorage).
6. CookieBanner: `localStorage` (выбор cookie должен помниться долго).
7. PortfolioPreview переписан целиком — старый компонент про «спектр услуг» был совсем иной.
8. Idempotency-Key регенерируется в `reset()` после успеха — иначе следующий submit считается duplicate.
9. CTA-кнопки с `cta_primary_url == 'quote_modal'` (или пусто) → `openQuote(...)` вместо `<a href>`.
10. `store/cart.ts` оставлен как interface-stub — удалить нельзя без поломки тестов / `OrderSummary.tsx` (ссылка только на тип).

## Что НЕ сделано / отложено / блокеры

- **typecheck/lint/test НЕ прогонялись** — Bash недоступен. Прошёл «глазами», основные `unknown`-сужения через type-guards и IIFE. Пользователю прогнать локально.
- **Физическое удаление stub-файлов** — `rm` нужен пользователю.
- **`@emailjs/browser` пакет** — оставлен в `package.json`. Удалить: `pnpm remove @emailjs/browser`.
- **`ContactInfo.tsx` /contacts** — телефон/адрес пока хардкод (вне скоупа E4, косметика).
- **ProductCalculator** — теперь только одна кнопка «Заказать». UX упрощён; если клиенту нужна вторая («Уточнить») — легко вернуть.
- **e2e analytics-wiring/product-cta** будут падать (про корзину). Тестер E7 разберёт.

## Тест-результаты

`pnpm typecheck` / `pnpm lint` / `pnpm test` — НЕ запущены (Bash недоступен).

## Что готово для Этапа 7 (тестер) — сценарии

1. CMS: `/admin/content/homepage/hero` → меняем headline → видим на `/`.
2. Промо-попап: создать акцию `show_as_popup=true` → `/` → попап через ~600мс. Закрыть → не показывается. Новое окно → показывается.
3. Команда: `/admin/content/team` → добавить → `/about` → блок появился. Удалить всех → блок исчезает.
4. Stats: настройки → `cities_count: 17 → 25` → `/` → «25 городов».
5. Соцсети: настройки → заполнить только VK → Header показывает иконку Share2 → dropdown с одним пунктом. Очистить → иконка скрыта.
6. Формы: `/contacts` ContactForm → submit без чекбокса заблокирован. С чекбоксом → DevTools Network: `Idempotency-Key` header, `pdConsent: true` body. Запись появляется в `/admin/leads`.
7. OneClickModal: `/product/...` → «Быстрый расчёт» → endpoint `/api/leads/one-click` (не `/api/orders`).
8. QuoteModal от Hero/CTA/услуг — все открывают одну модалку с предзаполненным `name`.
9. CookieBanner: localStorage пустой → banner внизу. «Принять» → ушёл, не возвращается. Очистить storage → крестик → `'declined'`, не возвращается.
10. Корзина: `/cart` → redirect `/services`. `/checkout` → redirect `/contacts`. Header без корзины (только Share2).
11. Без БД (отключить): `/` рендерится с дефолтами (no crash).

## Что требуется от пользователя

- Прогнать `pnpm typecheck && pnpm lint && pnpm test --run`. Сообщить ошибки.
- Локально `pnpm dev`, пройти по сценариям.
- Если ОК — `rm` stub-файлов вручную (см. список выше).
- (опц.) `pnpm remove @emailjs/browser`.
- (опц.) Перевести `ContactInfo.tsx` на `getSettingValue('contacts')`.

## Следующий агент

`tester` (Этап 7). Если есть ошибки typecheck/lint — `frontend-developer` (правки).
