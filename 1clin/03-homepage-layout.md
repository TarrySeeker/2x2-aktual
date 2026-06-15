# Задача 03: Главная страница и общий Layout

## Роль агента
Ты — frontend-разработчик. Твоя задача — создать общий layout сайта (Header, Footer, MobileNav) и главную страницу со всеми секциями.

## Контекст
Прочитай `CLAUDE.md` — полный контекст проекта. Прочитай `01-design-system.md` — дизайн-система и компоненты.

**Стиль дизайна:** Строгий премиальный, как MaketRewiew2. Glassmorphism, плавные анимации, тёмная/светлая тема.

## Что нужно сделать

### 1. Root Layout (`src/app/layout.tsx`)

- Подключить шрифты Inter + Playfair Display
- Обернуть в ThemeProvider + LenisProvider
- Подключить Sonner (Toaster)
- Meta-теги по умолчанию (заглушки)

### 2. Header (`src/shared/layout/Header.tsx`)

**Desktop (>1024px):**
- Промо-бар сверху (текст из settings, закрываемый)
- Логотип слева
- Навигация по центру (ссылки из menu_items с position='header')
- Справа: поиск (иконка → раскрывающееся поле), wishlist (иконка + badge), корзина (иконка + badge + сумма), ThemeToggle
- Sticky при скролле с backdrop-blur и уменьшением высоты
- Анимация появления: fadeInDown

**Мега-меню каталога:**
- При наведении на "Каталог" — выпадающая панель с категориями
- Категории загружаются из Supabase
- Изображения категорий

**Mobile (<1024px):**
- Логотип слева, burger справа
- Корзина (badge) рядом с burger
- Burger открывает Sheet (боковая панель)

### 3. MobileNav (`src/shared/layout/MobileNav.tsx`)

- Sheet (shadcn/ui) справа
- Навигационные ссылки
- Вложенные категории (аккордеон)
- Поиск
- Wishlist
- ThemeToggle
- Анимация slideInRight

### 4. Footer (`src/shared/layout/Footer.tsx`)

- 4 колонки: О магазине, Каталог, Информация, Контакты
- Логотип + краткое описание
- Ссылки из menu_items с position='footer'
- Контакты: телефон (кликабельный), email, адрес
- Соцсети: иконки из settings (VK, Telegram, WhatsApp)
- Реквизиты: ИНН, ОГРН из settings
- Логотипы платёжных систем
- Copy: "© 2026 {store_name}. Все права защищены."
- Ссылка на политику конфиденциальности

### 5. Breadcrumbs (`src/shared/layout/Breadcrumbs.tsx`)

- Компонент хлебных крошек
- JSON-LD структурированные данные (BreadcrumbList)
- Автоматическое построение из pathname

### 6. Главная страница (`src/app/(shop)/page.tsx`)

**Секция 1: Hero**
- Слайдер баннеров из таблицы `banners` (position='hero')
- Каждый слайд: изображение на весь экран, заголовок, подзаголовок, CTA-кнопка
- Автоплей (5 секунд), стрелки, точки-индикаторы
- Анимация fadeInUp для текста при смене слайда
- Адаптивные изображения (mobile_image_url для мобильных)
- Высота: 100vh на десктопе, 70vh на мобильных
- **Опционально:** 3D-элемент через Three.js с fallback на статичное изображение

**Секция 2: Категории**
- Горизонтальная полоса с карточками категорий
- Каждая: изображение + название
- Hover: масштабирование + overlay
- Swipe на мобильных (горизонтальный скролл)
- AnimatedSection при появлении

**Секция 3: Хиты продаж**
- Заголовок "Хиты продаж" (font-display)
- Сетка карточек товаров (4 колонки на десктопе, 2 на мобильных)
- Данные: products WHERE is_featured = true, LIMIT 8
- Карточка товара — переиспользуемый компонент `ProductCard`

**Секция 4: Промо-баннер**
- Баннер из `banners` (position='promo')
- Изображение + текст + CTA

**Секция 5: Новинки**
- Аналогично хитам, но products WHERE is_new = true

**Секция 6: Преимущества / УТП**
- 4 карточки с иконками (Lucide):
  - Бесплатная доставка от N руб.
  - Гарантия качества
  - Быстрая отправка
  - Поддержка 24/7
- GlassCard стиль
- AnimatedSection с поочерёдным delay

**Секция 7: О бренде** (опционально)
- Текст + изображение или статистика
- Данные из settings или pages

**Секция 8: Последние статьи блога**
- 3 карточки последних опубликованных статей
- Данные: blog_posts WHERE status = 'published', ORDER BY published_at DESC, LIMIT 3

### 7. Компонент ProductCard (`src/features/catalog/ProductCard.tsx`)

Переиспользуемая карточка товара для каталога и главной:

- Изображение (next/image, blur placeholder)
- Hover: второе изображение (swap) или масштабирование
- Кнопка "В корзину" при наведении (translateY анимация)
- Название товара
- PriceTag (цена, старая цена, скидка)
- Rating (средний рейтинг)
- Badge: "Хит", "Новинка", "Скидка" (если применимо)
- Кнопка wishlist (сердце) в углу
- TiltCard эффект (опционально)
- Ссылка на `/product/{slug}`

### 8. SEO для главной

- Динамические meta-теги из settings (store_name, store_description)
- JSON-LD: Organization, WebSite с SearchAction
- Open Graph image

### 9. Серверные функции для данных

Создать `src/features/home/api.ts`:

```typescript
import { createClient } from "@/core/lib/supabase/server";

export async function getHeroBanners() {
  const supabase = await createClient();
  const { data } = await supabase
    .from("banners")
    .select("*")
    .eq("position", "hero")
    .eq("is_active", true)
    .order("sort_order");
  return data ?? [];
}

export async function getFeaturedProducts() {
  const supabase = await createClient();
  const { data } = await supabase
    .from("products")
    .select("*, images:product_images(*), category:categories(name, slug)")
    .eq("status", "active")
    .eq("is_featured", true)
    .order("sort_order")
    .limit(8);
  return data ?? [];
}

export async function getNewProducts() { /* аналогично, is_new = true */ }
export async function getCategories() { /* categories WHERE is_active */ }
export async function getLatestPosts() { /* blog_posts, LIMIT 3 */ }
export async function getSettings() { /* settings */ }
export async function getMenuItems(position: string) { /* menu_items */ }
```

## Файлы к созданию

```
src/
  app/
    layout.tsx                          # Root layout
    (shop)/
      layout.tsx                        # Shop layout (Header + Footer)
      page.tsx                          # Главная страница
  shared/
    layout/
      Header.tsx                        # Header (desktop + mobile trigger)
      MobileNav.tsx                     # Мобильная навигация (Sheet)
      Footer.tsx                        # Footer
      Breadcrumbs.tsx                   # Хлебные крошки
      PromoBanner.tsx                   # Промо-бар сверху
  features/
    home/
      api.ts                            # Серверные функции данных
      components/
        HeroSlider.tsx                  # Hero-слайдер
        CategoriesSection.tsx           # Секция категорий
        FeaturedProducts.tsx            # Хиты продаж
        NewProducts.tsx                 # Новинки
        PromoBannerSection.tsx          # Промо-баннер
        Advantages.tsx                  # УТП/Преимущества
        LatestPosts.tsx                 # Последние статьи
    catalog/
      components/
        ProductCard.tsx                 # Карточка товара
```

## Критерии готовности

- [ ] Root layout с провайдерами работает
- [ ] Header: промо-бар, навигация, поиск, корзина, wishlist, theme toggle
- [ ] Header sticky при скролле с blur
- [ ] Мобильная навигация (Sheet) работает
- [ ] Footer: 4 колонки, контакты, соцсети, реквизиты
- [ ] Breadcrumbs с JSON-LD
- [ ] Главная: все 7-8 секций отображаются
- [ ] Hero-слайдер с автоплеем и анимациями
- [ ] ProductCard с hover-эффектами
- [ ] Данные загружаются из Supabase (Server Components)
- [ ] Адаптивность: корректное отображение на мобильных (320px+)
- [ ] Тёмная и светлая тема работают на всех компонентах
- [ ] Плавные анимации (AnimatedSection) при скролле
- [ ] Lenis smooth scroll работает

## Зависимости
- **Зависит от:** 01 (дизайн-система), 02 (БД + данные)
- **Блокирует:** 04 (каталог использует ProductCard), 05 (чекаут использует layout)
