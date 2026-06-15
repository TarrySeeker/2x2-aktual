# План выполнения цепочки

**Timestamp:** 20260415-124247
**Автор:** orchestrator
**Задача-источник:** `agents/tasks/CHAIN-INPUT.md`

## Задача пользователя

Пересадить визуальный язык и UI-компоненты из макета `/c/Users/pup/Desktop/2x2/2x2-Yna` (эталон дизайна от Яны — Next.js 16 + Framer Motion + Manrope/Rubik + бренд #FF6B00, только витрина) в production-проект `/c/Users/pup/Desktop/2x2/2x2-My` (Next.js 15, полноценный магазин с Supabase, СДЭК, CDEK Pay, Zustand, 41 API-роут), **сохранив весь бэкенд, бизнес-логику, БД-схему и BLACKLIST из CHAIN-INPUT**. На выходе: 2x2-My, визуально идентичный макету Yna (Hero с typewriter + blob'ы + parallax + fractal-noise, те же секции, шрифты, цвет), со всеми магазинными фичами.

## Декомпозиция

1. **Дизайн-система** — переосмыслить токены (цвет `#FF6B00`, шрифты Manrope + Rubik, spacing/radius/shadows в языке Yna), обновить `globals.css`, `core/config/tokens.ts`, переписать `design-system.md` под новый язык. Перечислить варианты для shadcn-компонентов (Button, Input, Card, Sheet, Dialog, Tabs, Accordion и т.д.) в стиле Yna.
2. **Ассеты** — скопировать из `2x2-Yna/public/*` (Logo.svg, images/, img/, port/*.png) в `2x2-My/public/`.
3. **Глобальные стили и шрифты** — подключить Manrope + Rubik через `next/font/google` в `src/app/layout.tsx`, прописать CSS-переменные `--font-manrope`/`--font-display`, перестроить tone-mapping Light/Dark (`#FFF9F5` / `#1A1A1A`), сохранить кастомный `.container` с safe-area.
4. **Shared UI (перестилизация shadcn)** — Button, Input, Card, Sheet, Dialog, Select, Tabs, Accordion, Tooltip, Form, Badge, GlassCard, PriceTag, QuantitySelector, Rating, Logo — визуал Yna на базе Radix/shadcn (НЕ сносить основу).
5. **Layout** — переписать `shared/layout/header.tsx` и `footer.tsx` по паттерну Yna (sticky 64→80, hamburger, тень при скролле), при этом органично оставить корзину, вишлист, поиск, ThemeToggle.
6. **Хуки и примитивы анимаций** — перенести `useTypewriterLoop`, InView-хелперы, fractal-noise SVG-фильтр, blob-утилиты. Lenis провайдер — сохранить.
7. **Главная страница** — пересадить все секции Yna (HeroSection → AboutPreview → FeaturesSection → ServicesPreview → PromotionsSection → PortfolioPreview → FaqPreviewSection → TestimonialsSection → CtaSection) в `src/features/home/` + `src/app/(shop)/page.tsx`, подключить данные из Supabase (`portfolio_items`, `reviews`, `banners`) и `core/content/homepage.ts`, заменив fallback.
8. **Каталог/Карточка/Корзина/Чекаут** — перестилизация без трогания логики (фильтры, калькулятор, one-click/calc-request модалки, server actions, API).
9. **Прочие страницы витрины** — `/wishlist`, `/search`, `/promo`, `/blog`, `/portfolio`, `/about`, `/contacts`, `/delivery`, `/offer`, `/privacy`, `/warranty` — применить паттерны Yna (AboutHero/AboutStory/PortfolioGallery/ContactForm-через-`/api/contact`).
10. **Тестирование** — `pnpm install`, `pnpm tsc --noEmit`, `pnpm lint`, `pnpm build`; проверка runtime-ошибок ключевых страниц, работа корзины, Lenis, тем Light/Dark.
11. **Code review** — BLACKLIST не тронут, типизация без `any`/`@ts-ignore`, безопасность, bundle size, lazy loading.

## Цепочка агентов

| # | Агент | Подзадача | Ожидаемый результат |
|---|-------|-----------|---------------------|
| 1 | `designer` | Переосмыслить дизайн-систему под язык Yna. Обновить `src/app/globals.css`, `src/core/config/tokens.ts`, подключить шрифты Manrope + Rubik в `src/app/layout.tsx`. Перестроить Light/Dark палитру (`#FFF9F5` / `#1A1A1A`, бренд `#FF6B00`). Задокументировать варианты для shadcn-компонентов (Button/Input/Card/Dialog/Sheet/Tabs/Accordion/Badge и др.) — токены, классы, shadow/radius/spacing. Написать новый `2x2-My/design-system.md` (краткий, практический). Использовать скиллы `.agents/skills/frontend-design` и `.agents/skills/ui-ux-pro-max`. **НЕ писать сами компоненты — только токены, стили и спецификацию.** | Обновлённые токены и globals.css; подключены новые шрифты; готовый spec дизайн-системы для frontend-developer; handoff №2 |
| 2 | `frontend-developer` | Главный исполнитель. Перенести ассеты, перестилизовать shared/ui (shadcn), переписать header/footer, перенести хуки/анимации (typewriter, blob, parallax, noise, InView), пересадить все секции главной и применить язык Yna ко всем страницам витрины. БД/API/middleware/stores НЕ трогать. Использовать скиллы `.agents/skills/frontend-design` и `.agents/skills/react`. Следить за BLACKLIST. | Визуально Yna-подобный 2x2-My; проект собирается; handoff №3 |
| 3 | `tester` | Статическая проверка: `pnpm install`, `pnpm tsc --noEmit`, `pnpm lint`, `pnpm build`. Ручной прогон ключевых страниц через `pnpm dev` (главная, /catalog, /product/[slug], /cart, /checkout, /portfolio, /about, /contacts) на runtime-ошибки, корзину (add/remove/persist), Lenis, темы Light/Dark. E2E не запускать. При ошибках — вернуть frontend-developer'у с подробным списком. | Зелёный статус всех команд + чеклист критериев приёмки; handoff №4 |
| 4 | `code-reviewer` | Финальный аудит: BLACKLIST (`api/**`, `lib/supabase/**`, `lib/cdek/**`, `middleware.ts`, `supabase/schema.sql`, `core/types/database.ts`, `store/**`, security-либы) не тронут; нет `any`/`@ts-ignore`; типизация чистая; bundle size разумный; lazy loading секций главной; a11y shadcn-компонентов не сломана. При нарушениях — вернуть frontend-developer'у. | Финальный отчёт о ревью; FINAL-REPORT.md |

## Риски / зависимости

- **Next.js 16 vs 15.** Yna написан под Next.js 16, в My стоит 15.0.3. При переносе компонентов не использовать API, которых нет в 15 (`unstable_after`, новые API роутинга). Framer Motion 12 в Yna vs 11 в My — синтаксис `motion.div` совместим, но `useScroll`/`useTransform` проверить.
- **shadcn vs «голый» Tailwind.** Yna не использует shadcn/Radix. Нельзя просто скопировать JSX Button'ов Yna — нужно перестилизовать существующие Radix-компоненты, иначе развалятся Dialog, Sheet, Popover, Form в каталоге/корзине/чекауте.
- **BLACKLIST.** Особый риск — случайно тронуть `src/core/lib/supabase/**`, `src/core/lib/cdek/**`, `src/middleware.ts`, `supabase/**`, `src/store/**`. frontend-developer и code-reviewer должны перепроверять git-diff.
- **next-themes tone-mapping.** Смена палитры с Neo-Print на Yna-язык — пересобрать обе темы согласованно, чтобы контраст AA не упал.
- **Lenis + Framer parallax.** Lenis уже подключён в My; при добавлении `useScroll` убедиться, что значения считаются по Lenis'овскому scroll, а не по window (иначе parallax поедет).
- **Шрифты Rubik 600–900.** Подключить именно эти вес-варианты через `next/font/google` и subset `latin`, `cyrillic`.
- **Данные портфолио.** `portfolio_items` уже есть в БД, но fallback `port/1..09.png` нужно сохранить на случай пустой таблицы.
- **Контактная форма.** Yna использует EmailJS — в My категорически использовать существующий `POST /api/contact`.
- **Бренд-цвет.** В `CLAUDE.md` значится `#FF6600`, в CHAIN-INPUT и Yna — `#FF6B00`. Финальное значение — **`#FF6B00`**, оно приоритетно.
- **Скиллы.** Обязательное чтение перед UI-работой: `.agents/skills/frontend-design/SKILL.md`, `.agents/skills/react/SKILL.md`. designer дополнительно смотрит `.agents/skills/ui-ux-pro-max/`.
- **Повторные циклы.** Если tester находит ошибки — возврат к frontend-developer. Если code-reviewer находит нарушения — тоже возврат. Орchestrator (следующий запуск) разрулит повторные итерации.
