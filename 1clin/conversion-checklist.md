# Чеклист проверки экранов на конверсию — «2x2»

**Дата:** 2026-04-13 · обновлён 2026-04-15 (Stage 2 audit)
**Автор:** marketer (AI-агент)
**Использование:** Каждый экран перед финальной приёмкой проверяется по этому списку.

> ⚠️ **Важно (2026-04-15).** Проект перешёл на визуал **2x2-Yna** (`/c/Users/pup/Desktop/2x2/2x2-shop`). Большая часть пунктов ниже (HeroSlider, FeaturedProducts, PromoBannerSection, CatalogFilters, ProductGallery, OneClickModal, CalcRequestModal) относится к **старой My-версии** — на Yna-витрине их нет. Этап 1 (фундамент) в Yna включает только статический стек секций главной + публичные страницы (`/services`, `/portfolio`, `/faq`, `/about`, `/contacts`). Полный каталог/корзина/чекаут — **Этап 2+**. См. раздел «Yna — Этап 1 — текущий статус» в конце файла.

---

## Общие правила

- [ ] **CTA выше первого скролла** — главное действие видно без скролла на всех разрешениях
- [ ] **CTA контрастный** — оранжевый `#FF6600` на тёмном фоне (glow-brand-soft)
- [ ] **Один главный CTA** — не более двух кнопок рядом (primary + secondary)
- [ ] **Цена / стартовая цена видна** — «от X ₽» на карточках и в каталоге
- [ ] **Социальное доказательство** — хотя бы один элемент: отзыв, рейтинг, логотипы клиентов, счётчик
- [ ] **Множественные способы связи** — телефон + WhatsApp + форма (минимум 2 из 3)
- [ ] **Нет когнитивной перегрузки** — не более 7±2 элементов в поле зрения
- [ ] **Нет «тупиков»** — с любой страницы можно вернуться или перейти к CTA
- [ ] **Mobile: CTA в зоне большого пальца** — кнопки в нижней трети экрана

---

## Главная страница

- [x] Hero с CTA «Рассчитать стоимость» / «Каталог» — есть (HeroSlider.tsx)
- [ ] **Price hook под hero** — «Визитки от 1,7 ₽/шт. · Буквы от 150 ₽/см» — НЕТ, нужно добавить
- [ ] **Trust-bar с логотипами клиентов** — ВТБ, Брусника, ЮКИОР — НЕТ, нужно добавить
- [x] Категории услуг — есть (CategoriesSection)
- [x] Популярные товары с ценами — есть (FeaturedProducts)
- [x] Промо-баннер с акцией — есть (PromoBannerSection)
- [x] Преимущества — есть (Advantages)
- [x] Портфолио — есть (PortfolioSection)
- [x] Отзывы — есть (ReviewsSection)
- [x] CTA-секция «Заказать расчёт» — есть (CTASection)
- [ ] **Мини-калькулятор** — виджет для быстрого расчёта — НЕТ (nice-to-have)
- [ ] **Счётчик проектов** — «80+ реализованных объектов в Югре» — НЕТ, есть «200+ позиций»

---

## Каталог

- [x] Фильтры по категории, цене, статусу — есть (CatalogFilters)
- [x] Сортировка — есть (CatalogToolbar)
- [x] Карточки с ценой «от X ₽» — есть
- [x] Пагинация — есть
- [x] Breadcrumbs — есть
- [ ] **Instant search подсказки** — поиск в header, но без подсказок — P2
- [ ] **«Популярные запросы»** при пустом поиске — НЕТ, nice-to-have

---

## Карточка товара/услуги

- [x] Галерея с фото — есть (ProductGallery)
- [x] Цена в правильном формате по pricing_mode — есть (ProductInfo)
- [x] CTA «В корзину» / «1 клик» / «Заказать расчёт» — есть (ProductInfo, D-010)
- [x] Рейтинг и количество отзывов — есть
- [x] Описание, характеристики, FAQ — есть (ProductTabs)
- [x] Похожие товары — есть (RelatedProducts)
- [x] Информация о доставке — есть (glass-блок)
- [ ] **Trust badges** — «Гарантия», «Бесплатный макет», «Доставка СДЭК» — НЕТ
- [ ] **Калькулятор** для pricing_mode=calculator — ЗАГЛУШЕН (D-019)
- [ ] **Примеры работ** привязаны к услуге — НЕТ (портфолио отдельно)
- [ ] **Urgency** — «Осталось X мест» — НЕТ (nice-to-have)

---

## Корзина

- [x] Slide-over корзина — реализована (StoreProvider)
- [ ] **Upsell** — «Добавьте ламинацию за +500 ₽» — НЕТ (P2)
- [ ] **Промокод** — поле для ввода — НУЖНО проверить в чекауте
- [ ] **Индикатор до бесплатной доставки** — «До бесплатной доставки осталось X ₽» — НЕТ (P2)

---

## Чекаут

- [x] 4-шаговый stepper (D-011) — реализован
- [x] Выбор доставки: самовывоз / СДЭК / монтаж
- [x] Оплата CDEK Pay — реализована (заглушка)
- [ ] **Индикатор безопасности** — замок + «Безопасная оплата» — НЕТ
- [ ] **Итоговая сумма sticky** — постоянно видна на десктопе — НУЖНО проверить
- [ ] **Гарантия возврата** — текст гарантии — НЕТ

---

## Контакты

- [x] Адрес, телефон, email — есть
- [x] Форма обратной связи — есть
- [x] WhatsApp кнопка — есть
- [x] Карта — заглушка (ожидает Yandex Maps API)
- [ ] **Форма не подключена к API** — отправка формы не работает
- [ ] **Telegram** — ссылка пустая

---

## Футер

- [x] Контакты: адрес, телефон, email, часы работы — есть
- [x] WhatsApp и Telegram кнопки — есть
- [x] Каталог + Клиентам + Компания — 3 колонки — есть
- [x] Подписка на email — есть (форма)
- [x] Юридическая информация — есть (заглушки реквизитов)
- [ ] **Подписка не подключена к API** — форма не работает
- [ ] **Telegram** — пустая ссылка `""`

---

## Header

- [x] Sticky header с glassmorphism — есть
- [x] Навигация (desktop) — 6 пунктов — есть
- [x] Поиск (desktop) — есть
- [x] Телефон (xl) — есть
- [x] Корзина, избранное, аккаунт — есть
- [x] Мобильное меню с CTA «Заказать расчёт» — есть
- [ ] **Корзина: счётчик = 0 hardcoded** — не подключён к store — ПРОВЕРИТЬ
- [ ] **Мобильный sticky bottom bar** (WhatsApp + Phone) — НЕТ

---

## Mobile-specific

- [ ] **Sticky bottom bar** — WhatsApp + Phone после скролла — НЕТ
- [x] Mobile menu с CTA — есть
- [x] Телефон в мобильном меню — есть
- [ ] **CTA в зоне большого пальца** — на карточке товара кнопки сверху — ПРОВЕРИТЬ
- [ ] **Каталог — одноколоночный по умолчанию на mobile** — ПРОВЕРИТЬ

---

## Общий вердикт

| Область | Статус | Критичность |
|---|---|---|
| Hero + CTA | 85% — нет price hooks, нет trust bar | Средняя |
| Каталог | 90% — основной функционал есть | Низкая |
| Карточка товара | 80% — нет калькулятора, нет trust badges | Высокая |
| Чекаут | 75% — нет safety indicators | Средняя |
| Мобильная версия | 70% — нет sticky bottom bar | Высокая |
| Формы связи | 60% — формы не подключены к API | Высокая |
| Trust-элементы | 50% — нет логотипов клиентов | Высокая |

**Средний показатель конверсионной готовности: ~73%**

Для MVP-запуска этого достаточно. Критичные доработки (trust bar, sticky mobile, подключение форм) — в следующих итерациях.

---

*Чеклист обновляется после каждого крупного релиза frontend-developer'ом.*

---

## Yna — Этап 1 — текущий статус (2026-04-15)

Проверено против `/c/Users/pup/Desktop/2x2/2x2-shop` после цепочки seo-specialist.

### Главная (`app/page.tsx` + `components/sections/*`)

| Элемент | Где | Статус | Что осталось |
|---|---|---|---|
| Hero с типовым CTA | `HeroSection.tsx` | ✅ есть (typewriter + 2 кнопки) | Проверить, что primary CTA ведёт на `/services` или `#contact`, а не на «#» |
| Price hook под hero | — | ❌ нет | Добавить бегущую строку «Визитки от 1,7 ₽/шт · Буквы от 150 ₽/см · Вывески от 5 000 ₽» — Этап 2 |
| Trust-bar с логотипами клиентов | — | ❌ нет (C8 — нет файлов SVG) | Добавить блок `components/sections/TrustBar.tsx` после HeroSection, когда будут лого ВТБ/Брусника/ЮКИОР |
| Services preview | `ServicesPreview.tsx` | ✅ есть | — |
| Portfolio preview | `PortfolioPreview.tsx` | ✅ есть | — |
| Promotions (акции) | `PromotionsSection.tsx` | ✅ есть | Подтвердить действие акций (C7) |
| Features | `FeaturesSection.tsx` | ✅ есть | — |
| Testimonials | `TestimonialsSection.tsx` | ⚠ заглушки | Требуются реальные отзывы (C5/SEO7) |
| FAQ preview | `FaqPreviewSection.tsx` | ✅ есть | — |
| CTA секция | `CtaSection.tsx` | ✅ есть | Проверить, что кнопки `phone:` и `wa.me/` с аналитикой `phone_click`/`whatsapp_click` — **TODO для frontend-developer Этапа 2** |
| About preview | `AboutPreview.tsx` | ✅ есть | — |

### Публичные страницы

| Страница | Ключевой CTA | Статус |
|---|---|---|
| `/services` | «Рассчитать стоимость» / карточки услуг | ✅ есть (`services/ServicesCards.tsx`), требует подключения аналитики |
| `/portfolio` | Галерея + контактная кнопка | ✅ есть (`portfolio/PortfolioGallery.tsx`) |
| `/about` | Hero/Story/Team/Values + CTA в футере | ✅ есть |
| `/contacts` | Форма + карта + WhatsApp + Телефон | ⚠ форма в `ContactForm.tsx`, отправка не подключена (C-handled будет позже) |
| `/faq` | Аккордеон | ✅ есть |

### Sticky mobile bar (WhatsApp + Phone)

- ❌ НЕТ. Добавить `components/layout/StickyMobileBar.tsx`, появление после 300px скролла, скрытие на `/checkout` когда он появится. **TODO Этап 2.**

### Трекинг событий

- ❌ Ни одно событие пока не шлётся. `lib/analytics.ts` создан (этот прогон), интеграция счётчиков в `AnalyticsScripts.tsx` добавлена. Подключение `trackEvent()` к кликам — зона frontend-developer Этапа 2. См. список мест в `metrics.md` §7.

### Вердикт для Этапа 1

Этап 1 = инфраструктура (SEO + аналитика) + статика. Без каталога и корзины конверсионный чеклист покрывается ~55% (только презентационный слой). Критичные доработки **Этапа 2**:
1. Подключить `trackEvent()` к кнопкам `tel:` / `wa.me` / `t.me` / формам
2. Sticky mobile bottom bar
3. Price hooks в hero
4. Trust-bar (когда будут лого — C8)
5. Подключение форм `/contacts` и footer-подписки к API (`/api/contact`, `/api/newsletter`)

---

## Yna — Этап 2 — конверсионный аудит (2026-04-15, marketer)

Проверено против `/c/Users/pup/Desktop/2x2/2x2-shop` после цепочки frontend-developer → backend-developer → content-manager → seo-specialist (звенья 003→005 Этапа 2).

### 🔴 Критичные дыры (блокируют конверсию)

#### H1. На desktop `/product/[slug]` нет ни одной CTA-кнопки для `fixed` и `quote` режимов
**Где:** `components/shop/product/ProductInfo.tsx`
**Проблема:** `ProductInfo` выводит только badges, заголовок, описание, рейтинг и блок `PriceTag`. Никакого `<Button>` нет. `StickyMobileBar` — только `<lg`. `ProductCalculator` рендерится только для `pricing_mode='calculator'` (или если есть `calculator.fields`). Итого: **на desktop для визиток/листовок/вывесок (fixed/quote) пользователь видит цену и не видит ни одной кнопки «В корзину»/«1 клик»/«Заказать расчёт»**. Единственный путь — скрипт рукой кликает в мобильной версии. Это катастрофа по CR.
**Рекомендация frontend-developer'у (P0 для Этапа 2.5):**
- В `ProductInfo.tsx` добавить блок `<div className="flex flex-col gap-2 sm:flex-row">` под `PriceTag` с 1–2 кнопками, зависящими от `pricing_mode`:
  - `fixed` → primary `Купить в 1 клик` (открывает `openOneClick`), secondary `В корзину` (`addItem`)
  - `quote` → primary `Заказать расчёт` (открывает `openQuote`), secondary `Позвонить +7 932 424-77-40` (`tel:`)
  - `calculator` — кнопки уже есть в `ProductCalculator`, но дублировать price+CTA над fold не помешает (если калькулятор длинный и уехал вниз)
- Эти кнопки должны отображаться выше fold на desktop (≥lg) — sticky-mobile они оставляют в покое.

#### H2. `/` hero — нет price hook и trust-bar
**Где:** `components/sections/HeroSection.tsx`
**Проблема:** Hero вываливает «Мы создаем рекламу, которую замечают» + типограф-subtitle + кнопки `Обсудить проект` / `Портфолио`. Нет ни одной цены, ни одного логотипа клиента. Посетитель из поиска не понимает: сколько стоит, кому вы уже продавали. «Обсудить проект» — расплывчатый CTA, уступает «Рассчитать стоимость» / «Смотреть каталог».
**Рекомендация designer + frontend-developer (P1):**
- Под subtitle `displayed` добавить строку `<p className="text-sm text-neutral-500">Визитки от 1,7 ₽/шт · Световые буквы от 150 ₽/см · Вывески от 5 000 ₽</p>`.
- Primary CTA изменить на «Рассчитать стоимость» → `/calculator`, secondary оставить «Портфолио».
- Между Hero и AboutPreview вставить **TrustBar** (`components/sections/TrustBar.tsx`): горизонтальная полоса с лого ВТБ/Брусника/ЮКИОР/Pirelli в grayscale → цвет при hover. Пока нет лого (блокер C8) — использовать текстовый fallback: «Нас выбрали ВТБ · Брусника · ЮКИОР · Pirelli · АЗС АртСевер — 80+ объектов в Югре».

#### H3. `StickyMobileBar` для `pricing_mode='calculator'` игнорирует результат калькулятора
**Где:** `components/shop/product/StickyMobileBar.tsx:38-49`
**Проблема:** Для `calculator` нажатие кнопки вызывает `addItem({price: product.price, ...})` — **стартовую** цену, без учёта того, что пользователь уже накрутил в `ProductCalculator`. Две цены на одной странице (расчёт + sticky) приводят к тому, что в корзину летит неверная сумма. Пользователь вернётся к поддержке, CR упадёт.
**Рекомендация frontend-developer'у (P1):**
- Либо скрыть primary-CTA в StickyMobileBar для `calculator`-режима (оставить только цену как якорь, кнопку увести в ProductCalculator's «В корзину»), либо прокинуть `total` из ProductCalculator в глобальный Zustand (`useProductState.calculatedTotal`) и читать его в StickyMobileBar. Второй путь сложнее, первый — надёжнее. Предлагаю первый: для `calculator` показывать в sticky только цену + кнопку-якорь `scrollIntoView` к `#calculator`.

#### H4. Analytics `trackEvent()` не подключён к Этап 2 UI
**Где:** `components/shop/modals/OneClickModal.tsx`, `QuoteModal.tsx`, `ProductCalculator.tsx`, `ProductCard.tsx`, `StickyMobileBar.tsx`, `components/sections/HeroSection.tsx`
**Проблема:** На Этапе 1 создан `lib/analytics.ts → trackEvent()`, но в новых компонентах Этапа 2 никто его не дёргает. Значит, после запуска мы не увидим ни одной метрики: ни `add_to_cart`, ни `one_click_submit`, ни `calculator_start`, ни `phone_click` с карточки товара. KPIs из `metrics.md` §4 невозможно измерить без этого.
**Рекомендация frontend-developer'у (P0 перед запуском):**
- `OneClickModal.handleSubmit`: `trackEvent('one_click_submit', { product_id, product_name })` на успехе.
- `QuoteModal.handleSubmit`: `trackEvent('calc_request_submit', { product_id, product_name, has_prefill })` на успехе.
- `ProductCalculator`: `trackEvent('calculator_start', { product_id })` на первом рендере, `trackEvent('calculator_result', { product_id, total })` при `setResult` (debounce 500ms).
- `ProductCalculator.handleAddToCart`: `trackEvent('add_to_cart', { product_id, price: total, calculated: true })`.
- `ProductCalculator.handleQuote`: `trackEvent('calc_request_open', { source: 'calculator' })`.
- `ProductCard`: `trackEvent('product_card_click', { product_id, pricing_mode, source: 'catalog' })` на клике CTA.
- `StickyMobileBar.handlePrimary`: `trackEvent('sticky_cta_click', { pricing_mode, product_id })`.
- `HeroSection` кнопки `Обсудить проект` / `Портфолио`: `trackEvent('hero_cta_click', { target })`.
- Все `tel:` / `wa.me` / `t.me` линки в хедере, футере, `CtaSection` — через `onClick={() => trackEvent('phone_click' | 'whatsapp_click' | 'telegram_click')}`.

### 🟡 Средние (снижают конверсию, но не ломают воронку)

#### M1. `ProductCard` CTA-label `Подробнее` для `fixed` — пассивный CTA
**Где:** `components/shop/catalog/ProductCard.tsx:21-25`
**Проблема:** Для визиток/листовок (`fixed`) ценник и цифра «от 1 700 ₽» на карточке, а кнопка «Подробнее» — пассивный призыв. Лучше `Заказать` / `Купить`.
**Рекомендация (P2):** Заменить `fixed: "Подробнее"` → `fixed: "Заказать"` (без «Купить» чтобы не путать с cart state на mobile). Решение D-091 одной кнопки на карточке сохраняется.

#### M2. `ProductTabs` — нет CTA внутри табов
**Где:** `components/shop/product/ProductTabs.tsx`
**Проблема:** Пользователь прокрутил, почитал описание/характеристики/FAQ/отзывы — и получил тупик. В конце каждой вкладки должен быть мини-CTA «Остались вопросы? Позвоните +7 932 424-77-40» или «Получить расчёт за 15 минут».
**Рекомендация content-manager + frontend-developer (P2):** Под каждую вкладку `ProductTabs` в конец JSX добавить компонент `<InlineContactCta />` с единым блоком: телефон + WhatsApp + кнопка «Заказать расчёт».

#### M3. `/blog/[slug]` — нет CTA в теле статьи и в конце
**Где:** `app/blog/[slug]/page.tsx`
**Проблема:** SEO-статьи «Сколько стоит вывеска» — это идеальная точка конверсии «холодного» SEO-трафика. Сейчас статья заканчивается `CtaSection` (общий футер), но внутри текста нет inline-CTA после таблиц цен. Пользователь прочитал про «световые буквы от 150 ₽/см» и не видит рядом кнопку «Рассчитать для своей вывески».
**Рекомендация frontend-developer + content-manager (P2):**
- Под H2 таблиц цен в `blog-starters.ts` добавить маркер `::CTA::` в тексте, и в `SimpleMarkdown` рендерить на этом месте блок `<InlineCalculatorCta />` со ссылкой на `/calculator` или на конкретный `/product/<slug>`.
- В конце статьи (над `related`) — `<BlogBottomCta title="Обсудим вашу вывеску" phone="+79324247740" />`.

#### M4. `/calculator` hub — карточки без цен и без социального доказательства
**Где:** `app/calculator/page.tsx`
**Проблема:** Посадка под ключ, но 6 карточек-ссылок на категории — холодные. Нет привязки к выгоде. Нет упоминания «Расчёт бесплатно · без регистрации · за 30 секунд».
**Рекомендация frontend-developer (P2):**
- В Hero страницы добавить trust-bullet: «Бесплатно · Без регистрации · Результат за 30 секунд».
- Под FAQ добавить блок `<Testimonial quote="Рассчитал вывеску за 2 минуты, заказал в тот же день. Всё понятно, без сюрпризов — ВТБ Ханты-Мансийск" />`.

#### M5. Нет countdown/urgency в промо-баннерах
**Где:** `components/sections/PromotionsSection.tsx`
**Проблема:** Акция «500+500» и «Замеры бесплатно» показаны как константы. Нет дедлайна → нет мотивации действовать сейчас.
**Рекомендация frontend-developer + content-manager (P2):**
- Добавить поле `valid_until: Date | null` в seed `promotions` (у database-architect). Если установлено — рендерить компонент `<Countdown targetDate={...} />` (реализовать на `setInterval` + Framer Motion).
- Текст: «До конца акции: 7 дней 14:22:05».

#### M6. `/contacts` форма не шлёт аналитику и не валидирует маску
**Где:** `app/contacts/page.tsx` + `components/contacts/ContactForm.tsx`
**Проблема:** Форма существует, не подключена к API (по handoff'ам Этапа 1), без маски телефона и без событий `contact_form_submit`. Пересекается с H4.
**Рекомендация frontend-developer (P1):** Подключить к `/api/contact` или `/api/leads/contact` + `trackEvent('contact_form_submit')`.

### 🟢 Хорошо сделано (Stage 2)

| Элемент | Где | Оценка |
|---|---|---|
| `OneClickModal` — SLA, privacy-link, silent fallback, маска не нужна (regex) | `components/shop/modals/OneClickModal.tsx` | ✅ |
| `QuoteModal` — 6 полей, prefillParams для калькулятора | `components/shop/modals/QuoteModal.tsx` | ✅ |
| `ProductCalculator` — универсальный компонент, читает `calculator_configs.fields[]`, live recalculate, breakdown | `components/shop/product/ProductCalculator.tsx` | ✅ |
| `ProductCard` — одна яркая brand-orange кнопка, фикс-высота 420px | `components/shop/catalog/ProductCard.tsx` | ✅ |
| `Breadcrumbs` + `CategoryChips` + `FilterSidebar` — чистый UX каталога | `components/shop/catalog/*` | ✅ |
| `/privacy` — legal-страница без броска (content-manager) | `app/privacy/page.tsx` | ✅ |
| Блог `/blog` + `/blog/[slug]` + dynamic OG | `app/blog/**` | ✅ |
| `/calculator` hub — FAQPage JSON-LD + карточки | `app/calculator/page.tsx` | ✅ |

### Обновлённая сводная таблица (Этап 2)

| Область | Статус | Критичность |
|---|---|---|
| Home — Hero / Trust / Price hook | 40% — нет price-хука, нет trust-bar | Средняя |
| Catalog (`/catalog` + `/catalog/[cat]`) | 85% — CTA-label «Подробнее» для fixed слабоват | Низкая |
| Product desktop (`fixed`/`quote`) | **35%** — нет CTA на ProductInfo | **КРИТИЧНАЯ** 🔴 |
| Product desktop (`calculator`) | 80% — CTA внутри ProductCalculator | Низкая |
| Product mobile (StickyMobileBar) | 70% — для calculator бьёт не ту цену | Средняя |
| Модалки (OneClick / Quote) | 95% — всё хорошо | ✅ |
| Blog list / post | 60% — нет inline-CTA в статье | Средняя |
| `/calculator` hub | 70% — нет социального доказательства | Низкая |
| `/privacy` | 90% — ждём юриста | ✅ |
| Analytics (trackEvent) в Stage 2 UI | **10%** — не подключено нигде | **КРИТИЧНАЯ** 🔴 |

**Средний показатель по Этапу 2: ~62% (до фикса H1 и H4)**
**После фикса H1 + H4: ожидаем ≥80%.**

### Definition of Done для Этапа 2 (marketer)

- [ ] **H1 fix** — `ProductInfo` получает CTA-блок (frontend-developer, P0)
- [ ] **H3 fix** — `StickyMobileBar` для `calculator` не ломает цену (frontend-developer, P1)
- [ ] **H4 fix** — `trackEvent()` дёргается в 8+ точках Stage 2 UI (frontend-developer, P0)
- [ ] **H2** — Hero price-hook + TrustBar (designer + frontend-developer, P1, лого блокированы C8)
- [ ] **M1** — `ProductCard` CTA-label «Заказать» для fixed (P2)
- [ ] **M2–M6** — в бэклог Этапа 2.5 / 3
- [ ] Метрики `phone_click`/`whatsapp_click`/`telegram_click` видны в Я.Метрике после подключения `NEXT_PUBLIC_YANDEX_METRICA_ID` (SEO-E2-6)

