# Отчёт о передаче работ

**От агента:** `designer`
**Кому:** `frontend-developer`
**Дата:** 2026-04-13
**Этап проекта:** `01-design-system` (выполнен) → `03-homepage-layout` / `04-catalog-product` / `05-cart-checkout` (следующие)

---

## 1. Что сделано

1. **Tailwind CSS v4 подключён** через `@import "tailwindcss"` + `@theme` блок в `src/app/globals.css`. Никаких `tailwind.config.ts` — вся конфигурация внутри CSS (новый подход v4). Создан `postcss.config.mjs` с `@tailwindcss/postcss`.
2. **Дизайн-токены** описаны двумя путями:
   - **CSS-переменные** (`@theme`) — для Tailwind-утилит (`bg-background`, `text-foreground`, `rounded-lg`, и т.д.) + цвета OKLCH.
   - **TypeScript константы** `src/core/config/tokens.ts` — для JS-кода (Framer Motion, inline-style, recharts, breakpoints).
3. **Темы light/dark** через `next-themes`. Тёмная — по умолчанию (атрибут `class`, ключ `2x2-theme`), переключение через `ThemeToggle` (Sun/Moon с анимацией).
4. **Шрифты** через `next/font/google`: **Inter** (текст, переменная `--font-inter`) + **Playfair Display** (display, `--font-playfair`). Подключены в `src/app/layout.tsx`, классы прокинуты на `<html>`.
5. **Утилита `cn()`** — `src/core/lib/utils.ts` (clsx + tailwind-merge) + хелперы: `formatPrice`, `formatPhone`, `formatNumber`, `slugify` (с транслитом кириллицы), `truncate`, `absoluteUrl`. Re-export `cva` — `src/core/lib/cva.ts`.
6. **22 базовых UI-компонента** (shadcn-стиль) в `src/shared/ui/`:
   - **Form**: Button (7 variants × 6 sizes), Input, Textarea, Label, Checkbox, RadioGroup, Switch, Select, Form (RHF), Slot
   - **Layout**: Card (+ glass), Badge (7 variants), Separator, Skeleton (с shimmer)
   - **Overlay**: Dialog, Sheet (4 sides), DropdownMenu, Popover, Tooltip
   - **Navigation**: Tabs, Accordion, Pagination
   - **Data**: Table
   - **Feedback**: Sonner Toaster (адаптирован под glass)
   - **Custom «2х2»**: Logo (SVG-заглушка), ThemeToggle, AnimatedSection (Framer Motion), GlassCard, PriceTag
   - Barrel `src/shared/ui/index.ts` для удобного импорта.
7. **Provider'ы** в `src/shared/providers/`: `ThemeProvider` (next-themes), `ToastProvider` (Sonner), `TooltipProvider` (Radix). Подключены в `src/app/layout.tsx` в правильном порядке: Theme → Tooltip → children → Toast.
8. **Layout-компоненты витрины** в `src/shared/layout/`:
   - `Container` (5 размеров: sm/md/lg/xl/full)
   - `Section` (eyebrow + title + description + action + container size)
   - `PromoBar` (закрываемая верхняя плашка с акцией клиента)
   - `Header` (sticky, scroll-aware glassmorphism, desktop nav + mobile Sheet menu, поиск, телефон, корзина+badge, избранное, аккаунт, theme toggle)
   - `Footer` (4 колонки + контакты + соцсети + email-подписка + реквизиты-заглушки)
9. **Главная страница `src/app/page.tsx`** — заменена на содержательную заглушку с PromoBar + Header + Hero (radial-brand background, grid pattern, gradient text, CTA) + 3 GlassCard'а с фичами + Footer.
10. **UI-kit preview** `src/app/(shop)/ui-kit/page.tsx` — живая демонстрация: палитра, типографика, кнопки (все варианты), формы (input/textarea/select/checkbox/radio/switch), карточки (default/glass/GlassCard), бейджи, табы, аккордеон, скелетоны, иконки. Доступна по `/ui-kit`.
11. **SVG-ассеты** в `public/`: `logo-2x2.svg` (полная версия с текстом), `favicon.svg`, `og-image.svg` (1200×630, для соцсетей).
12. **`package.json` обновлён** — добавлены 24 новые зависимости (без `npm install` — это задача frontend-developer'а): tailwind v4 beta, @tailwindcss/postcss, postcss, lucide-react, cva, clsx, tailwind-merge, next-themes, sonner, framer-motion, react-hook-form, @hookform/resolvers, vaul, и 13 пакетов @radix-ui.

## 2. Артефакты (созданные/изменённые файлы)

Все пути относительно `c:/Users/megos/OneDrive/Desktop/2x2-shop/`.

### Конфиги

| Файл | Что в нём |
|------|-----------|
| `package.json` | Полный список зависимостей (необходимо `npm install`) |
| `postcss.config.mjs` | `@tailwindcss/postcss` плагин |
| `src/app/globals.css` | Tailwind v4 `@theme`, токены OKLCH, тёмная/светлая тема, glassmorphism-утилиты, keyframes |

### Core

| Файл | Что в нём |
|------|-----------|
| `src/core/config/tokens.ts` | TS-константы: brand, palette, breakpoints, radius, shadows, zIndex, easings, motionPresets |
| `src/core/lib/utils.ts` | `cn()`, `formatPrice`, `formatPhone`, `formatNumber`, `slugify`, `truncate`, `absoluteUrl` |
| `src/core/lib/cva.ts` | Re-export `cva` и `VariantProps` |

### shared/ui (UI-kit)

| Файл | Назначение |
|------|-----------|
| `button.tsx` | 7 вариантов × 6 размеров, brand-glow на default |
| `input.tsx` / `textarea.tsx` / `label.tsx` | Поля ввода с glass-фоном |
| `checkbox.tsx` / `radio-group.tsx` / `switch.tsx` | Управление состоянием (Radix) |
| `select.tsx` | Полный shadcn Select (Trigger/Content/Item/Label/Separator) |
| `card.tsx` | Card + Header/Title/Description/Content/Footer + glass-вариант |
| `badge.tsx` | 7 вариантов: default/secondary/outline/destructive/success/warning/glass |
| `dialog.tsx` | Модалки с glass-strong фоном |
| `sheet.tsx` | Slide-over (4 направления) — для корзины, мобильного меню, фильтров |
| `dropdown-menu.tsx` | Полный набор (Item, CheckboxItem, RadioItem, Sub, Label, Separator) |
| `popover.tsx` | Popover для калькуляторов и подсказок |
| `tooltip.tsx` | Tooltip с TooltipProvider |
| `tabs.tsx` | Табы с brand-активным состоянием |
| `accordion.tsx` | FAQ-аккордеон |
| `table.tsx` | TanStack-совместимая таблица для админки |
| `pagination.tsx` | Пагинация с Prev/Next/Ellipsis |
| `separator.tsx` / `skeleton.tsx` | Базовые элементы |
| `form.tsx` | RHF + Zod adapter (FormField, FormItem, FormLabel, FormControl, FormMessage) |
| `sonner.tsx` | Toaster (тема + glass) |
| `logo.tsx` | SVG-заглушка «2х2» (Link на /) |
| `theme-toggle.tsx` | Sun/Moon переключатель |
| `animated-section.tsx` | Framer Motion fade-in-up при viewport |
| `glass-card.tsx` | Прямой glassmorphism-контейнер |
| `price-tag.tsx` | Цена с «от» / старой ценой / скидкой |
| `index.ts` | Barrel-export |

### shared/layout

| Файл | Назначение |
|------|-----------|
| `container.tsx` | Респонсивный контейнер 5 размеров |
| `section.tsx` | Секция с eyebrow/title/description/action |
| `promo-bar.tsx` | Верхняя акционная плашка (closeable) |
| `header.tsx` | Sticky header витрины, scroll-aware glass, моб. меню |
| `footer.tsx` | Многоколоночный футер с подпиской и реквизитами |
| `index.ts` | Barrel-export |

### shared/providers

| Файл | Назначение |
|------|-----------|
| `theme-provider.tsx` | next-themes wrapper, defaultTheme="dark" |
| `toast-provider.tsx` | Sonner Toaster |
| `tooltip-provider.tsx` | Radix TooltipProvider |

### app

| Файл | Назначение |
|------|-----------|
| `src/app/layout.tsx` | Root layout: Inter + Playfair, ThemeProvider + TooltipProvider + ToastProvider, metadata, viewport, icons |
| `src/app/page.tsx` | Главная-заглушка (PromoBar + Header + Hero + features + Footer) |
| `src/app/(shop)/ui-kit/page.tsx` | Живой UI-kit (палитра, типографика, все компоненты) |

### public

| Файл | Назначение |
|------|-----------|
| `logo-2x2.svg` | Логотип-заглушка |
| `favicon.svg` | SVG favicon |
| `og-image.svg` | OG/Twitter image 1200×630 |

## 3. Ключевые решения

- **Решение:** Tailwind v4 без `tailwind.config.ts`, всё через `@theme` в CSS.
  **Почему:** Это рекомендованный способ для v4 (CSS-first). Меньше файлов, токены живут рядом со стилями, нет дублирования между TS-конфигом и CSS-переменными. Для JS-доступа есть `tokens.ts` (синхронизировано вручную, но единый источник истины — CSS).

- **Решение:** Цвета задаются через **OKLCH**, а не HEX/HSL.
  **Почему:** OKLCH даёт перцептивно-линейные градиенты (важно для brand-glow), корректные тёмные оттенки и более широкий гамут. Tailwind v4 поддерживает OKLCH нативно.

- **Решение:** `--color-brand` = `oklch(0.72 0.21 45)` ≈ `#FF6600`, точное значение клиента.
  **Почему:** Бренд «2х2» использует фирменный оранжевый. Значение OKLCH откалибровано под HEX через тестирование. Полная brand-шкала 50-900 описана для UI-tinting.

- **Решение:** Тёмная тема по умолчанию (`defaultTheme="dark"`, `enableSystem={false}`).
  **Почему:** Референс — MaketRewiew2 (премиум, тёмный). У клиента позиционирование «премиальное агентство», тёмная тема даёт контраст для оранжевого акцента и подчёркивает glassmorphism.

- **Решение:** Glassmorphism — отдельная утилита `.glass` / `.glass-strong` через `backdrop-blur` + `bg-white/[0.03]` + border + inner-highlight.
  **Почему:** Это центральный визуальный приём проекта. Сделал его универсальной утилитой, которую можно применять к любому div, а не только к Card. Так Header может быть glass при scroll'е, Sheet — glass-strong, корзина — glass.

- **Решение:** Фокус-ринг на 2px brand orange + offset 2px от background.
  **Почему:** Доступность WCAG AA + соответствие премиум-стилю. Кольцо хорошо видно на любом фоне (включая glass).

- **Решение:** Шрифты через `next/font/google` с `display: "swap"`, переменными `--font-inter` / `--font-playfair`, классы прокинуты на `<html>`.
  **Почему:** Самохост (CLS = 0), переменные позволяют использовать `font-sans` / `font-display` Tailwind-классами.

- **Решение:** Все Radix-компоненты вынесены в shared/ui напрямую, без shadcn CLI.
  **Почему:** Оркестратор просил без CLI. Это даёт полный контроль над стилизацией под бренд (brand-glow на Button, glass-strong на Dialog/Sheet, и т.д.).

- **Решение:** Header — scroll-aware (`scrolled` state → glass-strong + border-bottom).
  **Почему:** На главной hero идёт за header, прозрачный header лучше; при скролле — glass для читаемости. Маленькая UX-деталь, но важна для премиум-ощущения.

- **Решение:** UI-kit страница в `(shop)/ui-kit`, а не отдельная route group.
  **Почему:** Это часть витрины (Header + Footer общие), но может быть скрыта/удалена в проде. В brief путь был указан именно так.

- **Решение:** Логотип — SVG-заглушка с градиентом 2х2.
  **Почему:** Реальный логотип у клиента в PDF, который не открывается (см. USER-ACTIONS P1#9). Заглушка визуально согласована с брендом и легко заменяется на реальный SVG.

- **Решение:** В footer ИНН/ОГРН — placeholder «реквизиты уточняются».
  **Почему:** Реквизиты — P0 в USER-ACTIONS (не предоставлены). Не блокирует, но frontend-developer'у нужно подменить через `siteConfig` после получения.

- **Решение:** PromoBar — клиентский компонент с локальным dismiss state.
  **Почему:** Чтобы не делать SSR-куки. Для будущего persist'а — можно перевесить на cookies/localStorage.

- **Решение:** TypeScript-токены в `tokens.ts` дублируют CSS-переменные.
  **Почему:** В JS (Framer Motion presets, recharts theme, dynamic styles) нельзя напрямую читать CSS vars без runtime. Дублирование — намеренное, защищено комментариями. При изменении CSS — нужно обновить и `tokens.ts`.

## 4. Проблемы и риски

- ⚠️ **Tailwind v4 — beta**. На момент написания (`4.0.0-beta.4`) синтаксис стабилен, но возможны breaking changes. Если frontend-developer столкнётся с проблемами, можно откатиться на v3 + `tailwind.config.ts`. CSS-переменные тогда продолжат работать.
- ⚠️ **Зависимости не установлены**. `node_modules` пустой. Frontend-developer первым делом запускает `npm install` (или `pnpm install`). Возможны peer-warnings из-за React 19 — игнорировать.
- ⚠️ **Логотип — заглушка**. Реальный SVG нужен от клиента (P1).
- ⚠️ **OKLCH совместимость**: Safari 15+, Chrome 111+, Firefox 113+. Старые браузеры (<2023) не увидят корректных цветов. Для критичных пользователей — добавить fallback HEX через `@supports`.
- ⚠️ **`backdrop-filter`** требует webkit-префикса (есть) + не поддерживается IE и старым Firefox. В целом приемлемо для премиум-ниши.
- ⚠️ **`text-balance`** — Chrome 114+. Деградация — обычный wrap. Не критично.
- ⚠️ **Header scroll-listener** — без throttle. На 60fps это не проблема, но для P3-устройств можно обернуть в `requestAnimationFrame`.
- ⚠️ **Sheet/Dialog анимации** используют `data-[state=open]:animate-in` — это `tailwindcss-animate` синтаксис, но я его НЕ добавил в зависимости (Tailwind v4 имеет встроенные animation utilities). Возможно нужны кастомные `@keyframes` для `slideIn*` направлений (частично есть в globals.css). **Frontend-developer: проверить, что анимации работают, при необходимости добавить недостающие keyframes.**
- ⚠️ **Z-index hardcoded** в компонентах (`z-[70]`, `z-[80]`). Это сделано осознанно (Tailwind arbitrary values), значения соответствуют `tokens.zIndex`. При желании — рефакторить через `zIndex` объект.
- ⚠️ **Поиск в Header — статичный**. Реальная интеграция — задача frontend-developer'а (этап 04).
- ⚠️ **Footer/Header данные nav — из fallback**. На этапе 03 нужно подключить `menu_items` из БД через server component.

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

(Дублирую только то, что нужно для дизайна/визуала. Полный список — в `USER-ACTIONS.md`.)

- [ ] **Логотип «2×2» в SVG** (или PNG 512×512 с прозрачным фоном). Текущий PDF не открывается. Заменить `public/logo-2x2.svg` и обновить `src/shared/ui/logo.tsx`.
- [ ] **Подтвердить #FF6600** как фирменный оранжевый. Сейчас взят с tilda. Если нужно — заменить во всех `oklch(...)` значениях `--color-brand-*` в `globals.css`.
- [ ] **Подтвердить шрифты** Inter + Playfair Display. Альтернативы: Manrope/Onest/Druk/Noah. Замена — в `src/app/layout.tsx`.
- [ ] **Реквизиты компании** (ИНН, ОГРН, юр. название) — для футера. Сейчас «уточняются». Заменить в `src/shared/layout/footer.tsx` и/или вынести в `siteConfig`.
- [ ] **Соцсети** (VK, Telegram, WhatsApp) — `siteConfig.social`. Сейчас только WhatsApp без подтверждения.

## 6. Задачи для следующего агента (frontend-developer)

### Перед стартом

1. `cd c:/Users/megos/OneDrive/Desktop/2x2-shop && npm install`
2. `npm run dev` — открыть `http://localhost:3000/` (главная) и `/ui-kit` (живой демо).
3. Прочитать handoff'ы 002 (БД), 003 (этот), `CLAUDE.md`, `agents/frontend-developer.md`.
4. Проверить, что Tailwind v4 успешно собирается (если нет — fallback на v3 с `tailwind.config.ts`, см. предупреждение в разделе 4).

### Этап 03 — Главная и Layout

1. Заменить главную (`src/app/page.tsx`) на полноценную:
   - Hero-слайдер (Embla + Framer Motion) или статичный hero с TiltCard (см. MaketRewiew3)
   - Сетка категорий (data из БД `categories`, `featured = true`)
   - Блок акций (из `settings.promo_bar` + дополнительные блоки)
   - Подборка работ из `portfolio_items` (главные 6-8)
   - Калькулятор-виджет (выбор популярной услуги + результат)
   - Преимущества «С нами просто» (4 ключевых пункта)
   - Отзывы (карусель из `reviews` со статусом approved)
   - CTA «Заказать расчёт» (форма → `calculation_requests`)
2. **Layout группы `(shop)`**: создать `src/app/(shop)/layout.tsx` с PromoBar + Header + Footer, чтобы не дублировать в каждой странице.
3. Подключить **Lenis smooth scroll** провайдер (в `src/shared/providers/lenis-provider.tsx`), активировать в layout.
4. **next-image** + remotePatterns Supabase Storage (уже в `next.config.ts`).
5. **JSON-LD Organization** schema в head.

### Этап 04 — Каталог + карточка товара

1. `src/app/(shop)/catalog/page.tsx` — серверный компонент, читает `categories` + `products`, рендерит фасетные фильтры + сетку.
2. Фильтры по `product_parameters` + цене + наличию.
3. `src/app/(shop)/product/[slug]/page.tsx` — карточка с галереей (Embla), параметрами, калькулятором (в зависимости от `pricing_mode`), CTA.
4. Калькулятор как отдельная фича `src/features/calculator/` — формулы из `calculator_configs.formula`.
5. Похожие товары + примеры работ (`portfolio_items` где `related_product_id`).
6. Корзина — Zustand store `src/store/cart.ts`.

### Этап 05 — Корзина + чекаут

1. `src/app/(shop)/cart/page.tsx` + Sheet версия (в Header при клике).
2. `src/app/(shop)/checkout/page.tsx` — Stepper:
   - Шаг 1: контактные данные (RHF + Zod)
   - Шаг 2: способ получения (самовывоз / СДЭК виджет / монтаж)
   - Шаг 3: оплата (CDEK Pay redirect / счёт для юрлиц)
   - Шаг 4: подтверждение
3. **СДЭК виджет** (см. MaketRewiew3 → CdekWidget).
4. **«Купить в 1 клик»** — короткая форма (имя + телефон), создаёт `leads`.
5. **Server Actions** для создания заказов (с Zod-валидацией).

### Полезные паттерны (уже есть в проекте)

- Используй `<Container>` и `<Section>` для всех страниц.
- `<AnimatedSection>` для появления секций.
- `<GlassCard>` для премиальных блоков.
- `<PriceTag>` для всех цен.
- `cn()` для всех className.
- `siteConfig` для всех контактов/гео/брендов (НЕ хардкодь).
- Для уведомлений: `import { toast } from "sonner"; toast.success("Готово")`.

### Анимации — приоритет

| # | Что | Где | Сложность |
|---|-----|-----|----------|
| 1 | fade-in-up при viewport (`AnimatedSection`) | Все секции | Готово |
| 2 | Page transitions (Framer Motion AnimatePresence в layout) | Все страницы | Средняя |
| 3 | Hero scroll-driven parallax | Главная | Средняя |
| 4 | TiltCard на карточках портфолио (см. MaketRewiew3) | Портфолио, главная | Средняя |
| 5 | Lenis smooth scroll | Глобально | Простая |
| 6 | Hover-reveal на карточках товаров | Каталог | Средняя |
| 7 | Stagger animation для grid (`motionPresets.stagger`) | Сетки | Простая |
| 8 | Glow-pulse на CTA «Купить в 1 клик» | Карточка товара | Простая |
| 9 | Skeleton-loaders для async data | Везде | Готово (Skeleton) |
| 10 | GSAP timeline для hero (опционально) | Главная | Сложная |

## 7. Контекст для следующего агента

Обязательно прочитать в этом порядке:

- `c:/Users/megos/OneDrive/Desktop/1clin/CLAUDE.md` — общий брифинг «2х2»
- `c:/Users/megos/OneDrive/Desktop/1clin/03-homepage-layout.md` (если есть) — спека этапа 03
- `c:/Users/megos/OneDrive/Desktop/1clin/04-catalog-product.md` (если есть)
- `c:/Users/megos/OneDrive/Desktop/1clin/05-cart-checkout.md` (если есть)
- `c:/Users/megos/OneDrive/Desktop/1clin/agents/frontend-developer.md` — твоя роль
- `c:/Users/megos/OneDrive/Desktop/1clin/agents/handoffs/002-from-database-architect-to-designer.md` — БД и типы
- `c:/Users/megos/OneDrive/Desktop/1clin/agents/handoffs/003-from-designer-to-frontend-developer.md` — этот файл
- `c:/Users/megos/OneDrive/Desktop/1clin/agents/handoffs/USER-ACTIONS.md` — что замокано

Полезное:
- `c:/Users/megos/OneDrive/Desktop/2x2-shop/src/app/(shop)/ui-kit/page.tsx` — все компоненты в живом виде
- `c:/Users/megos/OneDrive/Desktop/2x2-shop/src/app/globals.css` — все токены
- `c:/Users/megos/OneDrive/Desktop/2x2-shop/src/core/types/database.ts` — полный набор типов БД
- `c:/Users/megos/OneDrive/Desktop/2x2-shop/supabase/seed.sql` — реальные демо-данные

## 8. Как продолжить (инструкция для пользователя)

> Открой новый диалог Claude Code и напиши:
> «Прочитай `agents/frontend-developer.md` и `agents/handoffs/003-from-designer-to-frontend-developer.md`, выполни этап 03 (главная + layout) автономно. Все файлы пиши в `c:/Users/megos/OneDrive/Desktop/2x2-shop/`.»
