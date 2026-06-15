# Отчёт frontend-developer (fix iteration 1 — USER-FEEDBACK)

**От агента:** `frontend-developer`
**Кому:** `orchestrator`
**Дата:** 2026-04-13
**Режим:** Исправление по USER-FEEDBACK.md — итерация 1
**Входные данные:** USER-FEEDBACK.md (P0: моки каталога, калькулятор, акции, фото Unsplash), tester fix1, code-reviewer fix1

---

## 1. Что было сломано (входные задачи)

### Из USER-FEEDBACK.md (P0):
1. Каталог пустой/не работает — нужны моки 20+ товаров
2. Калькулятор не работает — нужны хардкод-формулы
3. Секция акций не работает — нужны 3 акции
4. Нет фотографий — заглушки SVG, нужны фото с Unsplash

### Из tester fix1 (P1):
5. ESLint не настроен — `pnpm lint` не работает

### Из code-reviewer fix1 (P1):
6. Контактная форма не подключена к API (вне зоны этой итерации — уже отмечено)

---

## 2. Что починил

### ✅ P0-1: Каталог — 24 мок-товара с Unsplash-фото

**Файл:** `src/features/home/demo-data.ts`

- Расширил с 8 до **24 товаров** по 8 категориям:
  - Полиграфия (5): визитки, листовки А5/А4, буклеты, каталоги
  - Наружная реклама (4): баннер литой, ламинированный, входная группа, оклейка транспорта
  - Световые буквы (2): лицевые и контражурные
  - Вывески (3): крышная, фасадная, консольная
  - Оформление (3): табличка, новогоднее, навигация
  - Фасады и МАФ (2): подсветка, вентфасад
  - Стелы (2): АЗС, навигационная
  - Сувениры (2): кружки, наклейки
  - Дорожные знаки (1)
- Каждый товар: id, slug, name, description, price_from, category, pricing_mode (fixed/calculator/quote), featured/new, Unsplash image
- Расширил до 8 категорий (было 6), добавил «Стелы» и «Сувениры и нанесение»
- Портфолио: 8 проектов с Unsplash-фото
- **Все SVG-заглушки заменены на реальные Unsplash URL**

### ✅ P0-2: Калькулятор — работающий компонент с реальными формулами

**Новые файлы:**
- `src/core/lib/mock/pricing-rules.ts` — 10 формул ценообразования
- `src/features/calculator/CalculatorWidget.tsx` — клиентский калькулятор
- `src/features/home/components/CalculatorSection.tsx` — секция на главной

**Формулы:**
| Услуга | Формула |
|--------|---------|
| Визитки | `1.7–2.5 ₽/шт × тираж × quality (standard 1.0 / premium 1.5)` |
| Листовки А5 | `2.0–4.0 ₽/шт × тираж × бумага (мелованная/офсетная)` |
| Листовки А4 | `3.0–6.0 ₽/шт × тираж × бумага` |
| Каталоги | `3.5 ₽/стр × тираж × переплёт (скрепка/КБС/пружина)` |
| Баннер литой | `450 ₽/м² × W × H × обработка` |
| Баннер ламинированный | `550 ₽/м² × W × H` |
| Световые буквы | `150 ₽/см × высота × кол-во × тип подсветки` |
| Буквы контражурные | `180 ₽/см × высота × кол-во` |
| Фасадная вывеска | `8000 ₽/м² × W × H × материал + 8000 (монтаж)` |
| Консольная вывеска | `15000 ₽/м² × W × H + 5000` |

**Как работает:**
1. Пользователь выбирает услугу и параметры
2. Клик «Рассчитать» → POST `/api/calculator` → ответ с ценой
3. API: пробует RPC → пробует calculator_configs → fallback на demo pricing-rules
4. Результат с анимацией, кнопка «Заказать» → модалка «Купить в 1 клик»
5. На карточке товара (pricing_mode=calculator) — tab «Калькулятор» открыт по умолчанию

**Изменённый файл:** `src/app/api/calculator/route.ts` — `getDemoPrice()` теперь использует pricing-rules

### ✅ P0-3: Секция акций — 3 карточки с дизайном

**Файл:** `src/features/home/components/PromoBannerSection.tsx` (переписан)

- 3 акции из mock-данных (`demoPromos` в demo-data.ts):
  1. «500 + 500 в подарок» — визитки/листовки, badge «×2»
  2. «Замеры в подарок» — вывески, badge «БЕСПЛАТНО»
  3. «Бесплатный фотомонтаж» — 3D-визуализация, badge «3D»
- Карточки с Unsplash-фото, градиентами, badges, анимацией
- Каждая ссылается на соответствующий товар

### ✅ P0-4: Unsplash фото — замена SVG-заглушек

**Файл:** `next.config.ts` — добавлен `plus.unsplash.com` в remotePatterns

**Где заменены фото:**
| Секция | Было | Стало |
|--------|------|-------|
| Hero (2 баннера) | `/demo/hero-1.svg`, `/demo/hero-2.svg` | Unsplash (tech/creative, neon) |
| 8 категорий | `/demo/cat-*.svg` | Unsplash (печать, вывески, буквы, декор...) |
| 24 товара | `/demo/product-*.svg` | Unsplash по теме каждого товара |
| 8 портфолио | `/demo/portfolio-*.svg` | Unsplash (архитектура, вывески, подсветка...) |
| 3 акции | `/demo/promo-banner.svg` | Unsplash по теме акции |

Все картинки через `next/image` с правильными `sizes`, `alt` на русском.

### ✅ P1-5: ESLint настроен

**Новые файлы:**
- `eslint.config.mjs` — flat config для ESLint 9, extends `next/core-web-vitals`
- Установлены: `eslint@^9.0.0`, `@eslint/eslintrc`, `eslint-config-next`

**Результат:** `npx eslint src/` — 0 ошибок

### ✅ Калькулятор на главной

**Файл:** `src/app/(shop)/page.tsx` — добавлена `<CalculatorSection />` после `<Advantages />`

### ✅ Калькулятор на карточке товара

**Файл:** `src/features/product/components/ProductTabs.tsx`
- Для товаров с `pricing_mode: "calculator"` добавлен tab «Калькулятор»
- Таб открыт по умолчанию для таких товаров
- Использует `CalculatorWidget` с `productId`

---

## 3. Что НЕ починил (с причинами)

| Задача | Причина |
|--------|---------|
| Контактная форма `/contacts` не подключена к API | P1, нужен client-компонент ContactForm. Следующая итерация |
| `as never` × 50+ в Supabase типах (P1-4) | Нужна реальная БД для `supabase gen types` |
| `as Function` для rpc (P1-5) | Аналогично — нужны типы из реальной схемы |
| OG-image SVG → JPG/PNG (P2-3) | Нужен файл от клиента |
| Пустые ссылки соцсетей (B-008) | Нужны данные от клиента (Telegram, VK) |
| Дизайн не менялся | По инструкции: «НЕ переделывай дизайн» |

---

## 4. Новые проблемы (для следующих итераций)

| # | Проблема | Приоритет | Кто |
|---|----------|-----------|-----|
| 1 | Unsplash фото — конкретные photo IDs могут быть недоступны. Нужна визуальная верификация в браузере | P1 | tester |
| 2 | Калькулятор использует клиентский fetch → POST `/api/calculator`. При отключённом JS не работает | P2 | frontend-developer |
| 3 | Product page 210 kB First Load JS (было 205 kB) — добавлен CalculatorWidget. Рекомендация: dynamic import с ssr:false | P2 | frontend-developer |
| 4 | Pricing rules в demo-data — при подключении БД нужно мигрировать в calculator_configs | P2 | database-architect |
| 5 | Акции (demoPromos) захардкожены — при подключении БД нужно подтягивать из таблицы | P2 | backend-developer |

---

## 5. Команды для верификации

```bash
cd c:/Users/megos/OneDrive/Desktop/2x2-shop

# TypeScript — 0 ошибок
npx tsc --noEmit

# ESLint — 0 ошибок
npx eslint src/

# Unit-тесты — 152 passed
npx vitest run

# Build — 0 ошибок, 60 страниц
npx next build

# Production mode:
# npx next start
# Открыть: http://localhost:3000 → проверить:
#   - Главная: hero с фото, категории, товары, акции (3 шт), калькулятор, портфолио, отзывы
#   - /catalog → 24 товара с фото
#   - /catalog/poligraphia → фильтрация по категории
#   - /product/vizitki → карточка с фото, ценой
#   - /product/banner-litoy → калькулятор (вкладка «Калькулятор», можно рассчитать)
#   - /product/svetovye-bukvy-zakaz → калькулятор со световыми буквами
#   - /search?q=визитки → поиск работает
```

---

## 6. Итоговые результаты

| Проверка | Результат |
|----------|-----------|
| `tsc --noEmit` | ✅ 0 ошибок |
| `eslint src/` | ✅ 0 ошибок |
| `vitest run` | ✅ 152 passed |
| `next build` | ✅ 60 страниц, 0 ошибок, 0 warnings |
| Моки товаров | ✅ 24 товара, 8 категорий |
| Калькулятор | ✅ 10 формул, работает на главной и в карточке |
| Акции | ✅ 3 карточки с дизайном |
| Unsplash фото | ✅ Hero, категории, товары, портфолио, акции |

---

## 7. Файлы изменённые/созданные

### Проект: `c:/Users/megos/OneDrive/Desktop/2x2-shop`

**Изменённые файлы:**
- `next.config.ts` — добавлен `plus.unsplash.com` в remotePatterns
- `src/features/home/demo-data.ts` — 24 товара, 8 категорий, Unsplash URL, demoPromos
- `src/features/home/api.ts` — hero banners с Unsplash URL
- `src/features/home/components/PromoBannerSection.tsx` — переписан: 3 карточки акций
- `src/app/(shop)/page.tsx` — добавлена CalculatorSection
- `src/features/product/components/ProductTabs.tsx` — добавлен tab «Калькулятор»
- `src/app/api/calculator/route.ts` — getDemoPrice использует pricing-rules
- `package.json` — +eslint@^9, +@eslint/eslintrc, +eslint-config-next

**Созданные файлы:**
- `src/core/lib/mock/pricing-rules.ts` — 10 формул ценообразования
- `src/features/calculator/CalculatorWidget.tsx` — клиентский калькулятор
- `src/features/home/components/CalculatorSection.tsx` — секция калькулятора на главной
- `eslint.config.mjs` — ESLint flat config

---

## 8. Рекомендация

Следующие шаги:
1. **tester** — проверить в браузере (`pnpm start`): фото отображаются, калькулятор считает, акции видны
2. **tester** — Lighthouse на production build
3. **frontend-developer** — подключить контактную форму к API (P1, B-003)
4. **frontend-developer** — dynamic import для CalculatorWidget (P2, снизить bundle)
