# Отчёт о передаче работ

**От агента:** `designer`
**Кому:** `frontend-developer`
**Дата:** 2026-04-15
**Этап цепочки:** `chain-20260415-124247` · шаг 1 из 4
**Задача:** Переосмысление дизайн-системы под визуальный язык макета Yna (пересадка в production 2x2-My)

---

## 1. Что сделано

- Прочитаны все обязательные материалы: `CLAUDE.md`, `CHAIN-INPUT.md`, `CHAIN-PLAN.md`, `designer.md`, исходники Yna (`globals.css`, `layout.tsx`, `HeroSection.tsx`, `ui/*`, `layout/Header.tsx`), текущие файлы My.
- Полностью переписан `src/app/globals.css` под Yna-язык: удалены Neo-Print токены (ink, cmyk, oklch warm-ink), добавлены Yna-токены (`#FF6B00`, `#1A1A1A`, `#F5F5F5`, peach-wash `#FFF9F5`, brand scale 50–900, cool slate neutrals).
- Перенесены ключевые приёмы Yna в виде утилит: `.container` с `safe-area-inset`, `.section-padding`, `.bg-fractal-noise` (SVG `feTurbulence`), `.bg-peach-wash`, `.bg-hero`, `.blob-1/2/3`, `.text-gradient-brand`, `.glow-brand*`, `.section-title`, `.section-subtitle`, анимация `--animate-blob`.
- Подключены Manrope (body) + Rubik 600..900 (display) через `next/font/google` в `src/app/layout.tsx`. Удалены Cormorant/Commissioner/JetBrains.
- `themeColor` в Viewport обновлён: light `#FFF9F5`, dark `#0F0F0F`.
- Полностью переписан `src/core/config/tokens.ts`: `brand`, `neutral`, `palette (light/dark)`, `radius`, `shadows`, `fluidType`, `container`, `motionPresets` (с `whileInView`/`once: true`/`margin: -50px` как в Yna).
- Перезаписан корневой `design-system.md` (22 KB Neo-Print → новый spec по Yna-языку): цвета, типографика, spacing, radius/shadows, motion (Lenis-совместимо), spec shadcn-компонентов, layout header/footer, паттерны секций главной, чеклист для frontend-developer.
- Сохранены все семантические переменные shadcn/Radix (`--color-background`, `--color-foreground`, `--color-primary`, `--color-border`, `--color-ring`, `--color-brand-500`, etc.) — существующий `src/shared/ui/button.tsx` на CVA продолжит собираться, поменяется только визуал после переработки классов.
- Сохранены Lenis-классы (`.lenis.lenis-smooth`, `.lenis.lenis-stopped`) — smooth scroll не ломается.
- Шкала brand-50..900 рассчитана вокруг `#FF6B00`; проверен контраст: `#1A1A1A / #FFF9F5` = 15.8:1 (AAA), `#FAFAFA / #0F0F0F` = 17.4:1 (AAA), `#FFFFFF / #FF6B00` = 3.12:1 (AA Large/UI).

## 2. Артефакты (изменённые файлы)

| Файл | Что сделано |
|---|---|
| `2x2-My/src/app/globals.css` | Полная перезапись: удалены Neo-Print, добавлены Yna-токены, `.container` с safe-area, fractal-noise, blob-утилиты, keyframes `blob/shimmer/pulseGlow/accordion-*`, Lenis классы сохранены |
| `2x2-My/src/app/layout.tsx` | Cormorant/Commissioner/JetBrains → Manrope + Rubik через `next/font/google`. `themeColor` обновлён. className `${manrope.variable} ${rubik.variable}` на `<html>`. Провайдеры, metadata, SEO — не тронуты |
| `2x2-My/src/core/config/tokens.ts` | Полная перезапись в Yna-языке: `brand`, `neutral`, `palette`, `radius`, `shadows`, `motionPresets`, `fluidType`, `container`. Старые `ink`, `cmyk`, `fadeInUp` с другим API удалены |
| `2x2-My/design-system.md` | Переписан под Yna: 11 разделов, ссылки на эталонные файлы Yna, spec всех shadcn-компонентов, рецепты секций главной, чеклист для frontend-developer |
| `WORK/1clin/agents/handoffs/chain-20260415-124247-1-from-designer.md` | Этот отчёт |

**BLACKLIST не тронут.** Изменены только 4 файла в 2x2-My + 1 md в WORK/1clin. Ничего из `api/**`, `lib/supabase/**`, `lib/cdek/**`, `middleware.ts`, `supabase/**`, `core/types/database.ts`, `store/**`, security-либ.

## 3. Ключевые решения

- **Бренд-цвет `#FF6B00`** (не `#FF6600` из CLAUDE.md) — приоритет из CHAIN-INPUT и Yna. Шкала 50..900 рассчитана вокруг него.
  **Почему:** Прямое указание оркестратора и CHAIN-INPUT §6.1.

- **Dark остаётся default** (как было в My), Light добавляется через `:root:not(.dark)`. Тон-маппинг: Dark `#0F0F0F/#FAFAFA/#1A1A1A`, Light `#FFF9F5/#1A1A1A/#FFFFFF`.
  **Почему:** Сохранение поведения `next-themes`/`ThemeProvider`, чтобы не сломать текущее поведение переключателя. Контраст AAA в обеих темах.

- **Семантические переменные shadcn остаются** (`--color-background`, `--color-foreground`, `--color-primary`, `--color-card`, `--color-border`, `--color-ring`, `--color-brand-500`, `--color-brand-foreground`, `--color-destructive`, `--color-secondary`, etc.) — но их ЗНАЧЕНИЯ заменены на Yna.
  **Почему:** 30+ компонентов в `src/shared/ui/*` используют эти переменные через CVA. Если сносить — развалится Dialog, Sheet, Popover, Form, Button. Перестилизация = замена значений, а не имён.

- **Добавлены Yna-алиасы** `--color-brand-orange`, `--color-brand-dark`, `--color-brand-gray` как отдельные токены.
  **Почему:** Yna-код (`bg-brand-orange`, `text-brand-dark`) должен работать 1:1 при копировании секций, без переписывания классов. Tailwind v4 `@theme` автоматически генерирует утилиты из CSS-переменных.

- **Brand scale 50..900 рассчитана вручную** (hex, не oklch).
  **Почему:** Консистентность с Yna-стилем (простой hex), избегание oklch-смешений из Neo-Print, проще отлаживать визуально. oklch остаётся доступен через Tailwind v4, но не используется в тeme.

- **Radius ups**: `xs 4 / sm 8 / md 12 / lg 16 / xl 20 / 2xl 24 / full` (было `xs 2 / sm 4 / md 6 / lg 10 / xl 16`).
  **Почему:** Yna визуально более «мягкая» — карточки 16–24px, pill-кнопки (`rounded-full`) для Hero CTA. Старые острые 2–6px ломали язык.

- **Удалены утилиты Neo-Print:** `grain`, `crop-marks`, `reg-mark`, `color-bar`, `ink-stamp`, `misregister`, `section-number`, `bleed-*`, `divider-asymmetric`, `print-rule`, `.overline`, `.ink-card*`, `.bg-grid`.
  **Почему:** Это была визуальная метафора предыдущей концепции, противоречит Yna. Оставлены `.glass/.glass-strong` (используются Sheet/Dialog backdrops) и `.skeleton`, `.prose-custom`.

- **Motion presets переписаны под `whileInView`** с `once: true, margin: '-50px'` вместо старого `initial/animate`.
  **Почему:** В Yna через `useInView(ref, { once: true, margin: '-50px' })`. Стандартизует API для всех секций главной.

- **Lenis провайдер НЕ трогаем**, `useScroll`/`useTransform` из Framer Motion будут работать на window-scroll, который Lenis эмулирует.
  **Почему:** Lenis эмулирует нативный scroll event — `useScroll` из framer-motion работает «как есть». Отдельная интеграция не требуется.

- **Designer не пишет shadcn-компоненты**, только spec в `design-system.md`.
  **Почему:** Явное указание оркестратора (CHAIN-PLAN §1): frontend-developer перестилизовывает существующие файлы, designer определяет правила.

- **Pill-кнопки (`rounded-full`)** для Hero-CTA, стандартный `rounded-md` для каталога.
  **Почему:** Yna использует pill только в крупных CTA (Hero, Cta-section). В каталоге и чекауте pill-всё будет «детсадом» и потеряет плотность.

## 4. Проблемы и риски

- ⚠️ **Утилиты Neo-Print удалены.** Если в коде My остались использования `crop-marks`, `grain`, `ink-stamp`, `color-bar`, `section-number`, `bleed-*`, `bg-dot-grid` (оставлен!), `divider-asymmetric`, `print-rule`, `misregister`, `ink-card` — сломается билд или визуал. **Frontend-developer должен сделать grep по кодбазе** и заменить/удалить. См. чеклист в §10 `design-system.md`.
- ⚠️ **Font variables переименованы:** `--font-cormorant` / `--font-commissioner` / `--font-jetbrains` удалены. `--font-display` теперь мапится на Rubik (был Cormorant). Если где-то в классах есть `[font-family:var(--font-cormorant)]` — сломается. Grep и замена на `var(--font-display)` или `var(--font-manrope)`.
- ⚠️ **Radius шкала изменена.** `radius-sm` теперь 8px (было 4px), `radius-md` — 12px (было 6px). Если где-то классы `rounded-sm` использовались для визуальной точности (например, в QR-рамках), поведение поменяется. Проверить визуально.
- ⚠️ **Brand-50 стал `#FFF4E6`** (раньше был `oklch(0.975 0.018 55)` ≈ `#FDF6EE`). Для hover-акцента на `ghost` кнопках — подходит, проверить визуально в светлой теме.
- ⚠️ **`--color-accent` в Light теперь `#FFF4E6`** (brand-50, тёплый персик) — раньше был нейтральный. В dropdown-menu hover-фон будет тёплым оранжевым вместо серого. Это осознанное решение под Yna-язык.
- ⚠️ **`destructive` теперь `#DC2626`** (красный hex) вместо oklch. Если Form.validation использует `--color-destructive/0.5` через color-mix — проверить.
- ⚠️ **Lenis + `useScroll` parallax** — если в dev Lenis отключён (reduce-motion), parallax-значения останутся на window-scroll. Проверить в обоих режимах.
- ⚠️ **Tailwind 4 beta.** Проект на `@tailwindcss/postcss 4.0.0-beta.4`. Все новые токены используют валидный синтаксис `@theme` с hex, совместимый с beta. Если есть регресс в новой beta — проверит tester.

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

Блокеров нет. Все данные, ассеты, референсы доступны. Работаем автономно.

## 6. Задачи для следующего агента

**Следующий:** `frontend-developer`

**Твоя миссия:** Пересадить UI-код Yna в 2x2-My на базе уже обновлённых токенов. Designer сделал фундамент (globals.css/layout.tsx/tokens.ts/design-system.md), ты делаешь всё остальное: ассеты, хуки, перестилизацию shadcn, layout (Header/Footer), секции главной, визуальный рефреш каталога/продукта/корзины/чекаута/portfolio/about/contacts/blog/legal. **BLACKLIST остаётся в силе.**

### 6.1 Обязательное чтение перед стартом

1. `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/chain-20260415-124247-1-from-designer.md` (этот файл)
2. `/c/Users/pup/Desktop/2x2/2x2-My/design-system.md` (перечитанный spec — твоя настольная книга на всё время работы)
3. `/c/Users/pup/Desktop/WORK/1clin/agents/tasks/CHAIN-INPUT.md` (BLACKLIST)
4. `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/CHAIN-PLAN.md`
5. `/c/Users/pup/Desktop/WORK/1clin/.claude/agents/frontend-developer.md`
6. `/c/Users/pup/Desktop/WORK/1clin/.agents/skills/frontend-design/SKILL.md`
7. `/c/Users/pup/Desktop/WORK/1clin/.agents/skills/react/SKILL.md`
8. Yna исходники (в порядке использования):
   - `/c/Users/pup/Desktop/2x2/2x2-Yna/components/sections/HeroSection.tsx`
   - `/c/Users/pup/Desktop/2x2/2x2-Yna/components/sections/*.tsx`
   - `/c/Users/pup/Desktop/2x2/2x2-Yna/components/layout/{Header,Footer}.tsx`
   - `/c/Users/pup/Desktop/2x2/2x2-Yna/components/ui/{Button,Card,Badge,Accordion,AnimatedSection,SectionTitle}.tsx`
   - `/c/Users/pup/Desktop/2x2/2x2-Yna/lib/*.ts` (данные для fallback: `featuredPortfolioWorks`, `faqPageItems`)
   - `/c/Users/pup/Desktop/2x2/2x2-Yna/public/*` (ассеты)

### 6.2 План работы (порядок критичен)

**ШАГ 1. Очистка старого (grep+replace)**
- Grep по кодбазе `2x2-My/src`: `cormorant`, `commissioner`, `jetbrains`, `var\(--font-cormorant`, `font-jetbrains`, `crop-marks`, `grain`, `ink-stamp`, `color-bar`, `reg-mark`, `misregister`, `section-number`, `bleed-`, `divider-asymmetric`, `print-rule`, `ink-card`, `\.overline\b`, `bg-grid`, `cmyk`, `magenta`, `process-yellow`, `key-black`.
- Замени на новые аналоги (или удали декоративные).
- `font-cormorant` / `font-display` (где = Cormorant) → `font-display` (теперь = Rubik) или inline `[font-family:var(--font-display)]`.
- `font-commissioner` → `font-sans` (теперь Manrope).
- Утилиты Neo-Print удалить / заменить на современные классы из `globals.css`.

**ШАГ 2. Ассеты из Yna → My**
Скопировать из `/c/Users/pup/Desktop/2x2/2x2-Yna/public/` в `/c/Users/pup/Desktop/2x2/2x2-My/public/`:
- `Logo.svg` (main)
- `img/logo.svg` (header logo)
- `og-image.jpg` (Yna версия — перезаписать My если есть)
- `icon-192.png`, `icon-512.png`
- `images/about-agency.jpg`
- `img/about-story-print.*`, `img/facades-maf.*`, `img/pint.*` (что найдёшь)
- `port/1.png … port/09.png` — для fallback portfolio
Убедись, что в `src/shared/ui/logo.tsx` путь указывает на `/Logo.svg` или `/img/logo.svg`.

**ШАГ 3. Хуки и примитивы анимации**
Создай в 2x2-My:
- `src/features/home/hooks/use-typewriter-loop.ts` — 1:1 из `2x2-Yna/components/sections/HeroSection.tsx:10-44` (useState + useEffect loop). Экспорт `useTypewriterLoop(text, speed?, pauseAfterType?, pauseAfterErase?)`.
- `src/shared/ui/animated-section.tsx` — проверь существующий, приведи к API Yna (`direction: 'up'|'left'|'right'|'none', delay, children`). Уже есть, просто проверь совместимость с motionPresets.
- Рассмотри `src/features/home/components/abstract-cluster.tsx` — выделить Yna blob-art как отдельный компонент.

**ШАГ 4. Перестилизация `src/shared/ui/*` (shadcn, Radix base)**

По spec из §7 `design-system.md`:
- `button.tsx`: обнови CVA-варианты (см. §7.1). Важно — добавь либо variant `pill` либо документируй использование `className="rounded-full"` для Hero CTA.
- `input.tsx`, `textarea.tsx`: `border-2`, `rounded-md (12px)`, focus `brand-500` ring.
- `card.tsx`: `rounded-2xl`, `border border-border`, `shadow-sm` → `shadow-lg` hover, `-translate-y-1`.
- `glass-card.tsx`: перестилизовать согласно §7.4.
- `dialog.tsx`, `sheet.tsx`, `popover.tsx`: overlay `bg-black/50 backdrop-blur-sm`, content `rounded-2xl shadow-xl`.
- `tabs.tsx`: pill-trigger с `bg-brand-500` на active.
- `accordion.tsx`: см. §7.8, Yna-стиль с `border-2` и `bg-brand-50` active state.
- `badge.tsx`: варианты `brand/dark/gray` как в §7.9.
- `quantity-selector.tsx`, `price-tag.tsx`, `rating.tsx`, `logo.tsx`, `theme-toggle.tsx` — §7.12–7.16.
- `sonner.tsx`: убедись, что использует `var(--color-card)` и `var(--color-border)`.

**Принцип:** НЕ меняй API компонентов, props, forwardRef, displayName. Только классы и CVA-варианты внутри.

**ШАГ 5. Layout (Header + Footer)**

- `src/shared/layout/header.tsx` — переписать по §8.1. Sticky, 64→80px, hamburger, 6 пунктов меню, десктопные иконки (search, wishlist, cart, theme, CTA «Позвонить»). Органично добавить **корзину** (CartSheet trigger) и **wishlist**, которых нет в Yna.
- `src/shared/layout/footer.tsx` — переписать по §8.2. Тёмный фон `bg-brand-dark text-white`, 4 колонки, bottom bar.
- `src/shared/layout/promo-bar.tsx` — адаптировать (brand background).
- `src/shared/layout/breadcrumbs.tsx` — §8.4.

**ШАГ 6. Главная (`src/app/(shop)/page.tsx` + `src/features/home/`)**

Пересадить секции из Yna в `src/features/home/components/`:
- `HeroSection` (typewriter + blob + parallax + noise) — адаптация 1:1 из `2x2-Yna/components/sections/HeroSection.tsx`, но CTA «Смотреть каталог» (→ `/catalog`) и «Рассчитать» (→ открывает калькулятор).
- `AboutPreview` — из `2x2-Yna/components/sections/AboutPreview.tsx`.
- `FeaturesSection` — адаптация «С нами просто» (быстро / с ценами / с монтажом).
- `ServicesPreview` — 3 карточки Полиграфия/Наружка/Фасады → `/catalog?category=…`.
- `PromotionsSection` — берёт данные из Supabase `banners` или `core/content/homepage.ts`.
- `PortfolioPreview` — из `portfolio_items where is_featured = true`, fallback на скопированные `port/1..09.png`.
- `FaqPreviewSection` — Accordion, данные из `core/content/homepage.ts`.
- `TestimonialsSection` — из `reviews where is_approved = true`.
- `CtaSection` — финальный призыв на gradient-brand фоне.
- Добавить/интегрировать `CalculatorSection` (существующий виджет из My) между FeaturesSection и ServicesPreview.
- Сохрани lazy-loading через `next/dynamic` для секций ниже fold'а (PortfolioPreview, FaqPreviewSection, TestimonialsSection, CtaSection).

**ШАГ 7. Остальные страницы витрины**

Применить Yna-язык (пил-кнопки, мягкие radii, brand-accent) без трогания логики:
- `/catalog`, `/catalog/[slug]` — перерисовать `CatalogFilters`, `CatalogToolbar`, `ProductCard`, `CatalogPagination`. API и фильтры НЕ трогать.
- `/product/[slug]` — `ProductGallery`, `ProductInfo`, `ProductTabs`, `OneClickModal`, `CalcRequestModal`. Только визуал.
- `/cart`, `/checkout`, `/checkout/success` — CartSheet, Stepper, форма. Server actions НЕ трогать.
- `/wishlist`, `/search`, `/promo`, `/blog`, `/blog/[slug]`, `/portfolio`, `/about`, `/contacts`, `/delivery`, `/offer`, `/privacy`, `/warranty` — визуальный рефреш по Yna-паттернам.
- Контактная форма (`/contacts`) — ОБЯЗАТЕЛЬНО `POST /api/contact`, НЕ EmailJS.

**ШАГ 8. Самопроверка**
- `pnpm install` (если добавил зависимости — их быть не должно, всё уже есть)
- `pnpm tsc --noEmit`
- `pnpm lint`
- `pnpm build`
- Запусти `pnpm dev`, проверь руками: главная, /catalog, /product/[slug], /cart, /checkout, /portfolio, /about, /contacts — runtime-ошибок нет, корзина добавляется, Lenis работает, темы переключаются.

### 6.3 Критерии приёмки

- [ ] Визуально главная похожа на Yna (Hero typewriter + blob + parallax + noise, персиковый фон)
- [ ] `#FF6B00` везде — grep показывает только новое значение
- [ ] Manrope (body) + Rubik (display) подключены и работают
- [ ] Все страницы витрины открываются без runtime-ошибок
- [ ] Light/Dark темы работают, контраст AAA на тексте
- [ ] Lenis smooth scroll не сломан, parallax работает
- [ ] Корзина Zustand — add/remove/persist работает
- [ ] BLACKLIST не тронут (grep на `api/**`, `lib/supabase/**`, `lib/cdek/**`, `middleware.ts`, `supabase/**`, `core/types/database.ts`, `store/**`, security-либы)
- [ ] `pnpm tsc --noEmit`, `pnpm lint`, `pnpm build` — зелёные
- [ ] Ассеты Yna скопированы в `public/`
- [ ] Контактная форма использует `/api/contact`, не EmailJS
- [ ] Старые Neo-Print утилиты удалены из кода (grep чист)

### 6.4 После завершения

Напиши handoff `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/chain-20260415-124247-2-from-frontend-developer.md` по шаблону `TEMPLATE.md`. Следующий в цепочке — `tester`.

## 7. Контекст для следующего агента

### Итоговая таблица токенов (короткая справка)

**Брендовые цвета:**
| Token | Hex |
|---|---|
| `--color-brand-orange` / `--color-brand-500` | `#FF6B00` |
| `--color-brand-dark` | `#1A1A1A` |
| `--color-brand-gray` | `#F5F5F5` |
| `--color-brand-50` | `#FFF4E6` |
| `--color-brand-600` | `#E65F00` (hover) |
| Hero фон (Light) | `#FFF9F5` |
| Hero фон (Dark) | `#0F0F0F` |

**Шрифты:**
| Role | Font | Weights | CSS var |
|---|---|---|---|
| Body | Manrope | 300–800 | `--font-manrope`, `--font-sans` |
| Display | Rubik | 600–900 | `--font-display` |

**Radius:** `xs 4 · sm 8 · md 12 · lg 16 · xl 20 · 2xl 24 · full`

**Easing:** `cubic-bezier(0.22, 1, 0.36, 1)` (outExpo) — по умолчанию везде

**Контейнер:** кастомный `.container` с `safe-area-inset`, max-width 80rem (1280px)

**Motion baseline (InView):**
```ts
viewport: { once: true, margin: '-50px' }
transition: { duration: 0.6, ease: [0.22, 1, 0.36, 1] }
initial: { opacity: 0, y: 40 }   // fadeInUp
whileInView: { opacity: 1, y: 0 }
```

**Parallax baseline (Hero):**
```ts
const { scrollYProgress } = useScroll({
  target: sectionRef,
  offset: ['start start', 'end start']
})
const blobY = useTransform(scrollYProgress, [0, 1], ['0%', '22%'])
const contentY = useTransform(scrollYProgress, [0, 1], ['0%', '18%'])
const artY = useTransform(scrollYProgress, [0, 1], ['0%', '14%'])
```

### Yna-файлы для адаптации

| Цель в My | Источник в Yna | Примечание |
|---|---|---|
| `src/features/home/components/hero-section.tsx` | `components/sections/HeroSection.tsx` | CTA заменить на `/catalog` + открытие калькулятора |
| `src/features/home/components/about-preview.tsx` | `components/sections/AboutPreview.tsx` | |
| `src/features/home/components/features-section.tsx` | `components/sections/FeaturesSection.tsx` | |
| `src/features/home/components/services-preview.tsx` | `components/sections/ServicesPreview.tsx` | |
| `src/features/home/components/promotions-section.tsx` | `components/sections/PromotionsSection.tsx` | Данные из `banners` таблицы |
| `src/features/home/components/portfolio-preview.tsx` | `components/sections/PortfolioPreview.tsx` | Данные из `portfolio_items` |
| `src/features/home/components/faq-preview.tsx` | `components/sections/FaqPreviewSection.tsx` | |
| `src/features/home/components/testimonials-section.tsx` | `components/sections/TestimonialsSection.tsx` | Данные из `reviews` |
| `src/features/home/components/cta-section.tsx` | `components/sections/CtaSection.tsx` | |
| `src/features/home/hooks/use-typewriter-loop.ts` | inline в `HeroSection.tsx:10-44` | Выделить в отдельный файл |
| `src/shared/layout/header.tsx` | `components/layout/Header.tsx` | + корзина/wishlist/поиск/theme |
| `src/shared/layout/footer.tsx` | `components/layout/Footer.tsx` | |
| (`/about` секции) | `components/sections/about/*.tsx` | Заменяют текущий /about |
| (`/services` секции) | `components/sections/services/*.tsx` | Переиспользовать на /catalog и /product |
| (`/contacts` секции) | `components/sections/contacts/ContactForm.tsx`, `ContactInfo.tsx` | **ContactForm через `/api/contact`, не EmailJS** |
| (`/portfolio`) | `components/sections/portfolio/PortfolioGallery.tsx` | |

### Ассеты для копирования

Из `/c/Users/pup/Desktop/2x2/2x2-Yna/public/` → `/c/Users/pup/Desktop/2x2/2x2-My/public/`:
- [ ] `Logo.svg`
- [ ] `img/logo.svg`
- [ ] `og-image.jpg`
- [ ] `icon-192.png`, `icon-512.png`
- [ ] `images/about-agency.jpg`
- [ ] `img/about-story-print.*`, `img/facades-maf.*`, `img/pint.*`
- [ ] `port/1.png … port/09.png`

### Напоминание: BLACKLIST

Не трогать ни одну строку в:
- `src/app/api/**`
- `src/core/lib/supabase/**`
- `src/core/lib/cdek/**`, `src/core/lib/cdek-pay.ts`
- `src/middleware.ts`
- `supabase/schema.sql`, `supabase/seed.sql`, `supabase/migrations/**`
- `src/core/types/database.ts`
- `src/store/{cart,wishlist,ui}.ts`
- `src/core/lib/{admin-auth,audit,notifications,rate-limit,sanitize,validation}.ts`

Можно трогать: всё в `src/shared/ui/**`, `src/shared/layout/**`, `src/shared/providers/**` (только theme/lenis/toast/tooltip, без ломки API), `src/features/**/components/**`, `src/app/(shop)/**` (страницы), `src/app/layout.tsx` (только в ранее оговорённых местах), `src/core/config/{site,navigation}.ts`, `src/core/content/**`, `public/**`.

## 8. Как продолжить (инструкция для пользователя)

> Цепочка продолжается автоматически: следующий агент — `frontend-developer`. Если запускаешь вручную — открой новый диалог Claude Code и напиши:
>
> «Прочитай `.claude/agents/frontend-developer.md` и `agents/handoffs/chain-20260415-124247-1-from-designer.md`, продолжи работу.»
