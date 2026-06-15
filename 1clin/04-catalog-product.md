# Задача 04: Каталог и карточка товара

## Роль агента
Ты — frontend-разработчик. Твоя задача — реализовать страницу каталога с фильтрами/сортировкой и детальную карточку товара.

## Контекст
Прочитай `CLAUDE.md`, `01-design-system.md`, `02-database-schema.md`. Компонент `ProductCard` уже создан в задаче 03.

## Что нужно сделать

### 1. Страница каталога (`src/app/(shop)/catalog/page.tsx`)

**URL:** `/catalog?category=slug&min_price=0&max_price=10000&sort=popular&page=1`

**Layout:**
- Breadcrumbs: Главная → Каталог → [Категория]
- Заголовок h1: название категории или "Каталог"
- Панель фильтров (sidebar на десктопе, Sheet на мобильных)
- Сетка товаров (3-4 колонки десктоп, 2 мобильные)
- Toolbar сверху: количество товаров, сортировка, переключение вид (сетка/список)
- Пагинация внизу

### 2. Фильтры (`src/features/catalog/components/CatalogFilters.tsx`)

**Фасетные фильтры:**
- **Категории** — дерево категорий (чекбоксы или ссылки)
- **Цена** — range slider (shadcn/ui Slider), поля "от" и "до"
- **Бренд** — чекбоксы (если бренды есть у товаров)
- **Наличие** — чекбокс "Только в наличии"
- **Статус** — chips: "Хит продаж", "Новинки", "Со скидкой"

**Поведение:**
- Фильтры сохраняются в URL (searchParams) для SEO и шаринга
- Обновление без перезагрузки страницы (useRouter + shallow)
- Показ количества результатов для каждого фильтра
- Кнопка "Сбросить фильтры"
- На мобильных: кнопка "Фильтры" → Sheet снизу, кнопка "Показать N товаров"

### 3. Сортировка

- По популярности (views_count DESC) — по умолчанию
- По цене: дешевле / дороже
- По новизне (created_at DESC)
- По рейтингу (средний рейтинг из reviews)
- Dropdown (shadcn/ui Select)

### 4. Пагинация

- 24 товара на странице
- Компонент Pagination (shadcn/ui)
- SEO: `<link rel="prev/next">` meta-теги
- URL: `?page=2`

### 5. Instant Search (`src/features/catalog/components/SearchBar.tsx`)

**В Header и отдельная страница `/search`:**
- Input с debounce (300ms)
- Dropdown с результатами (Command от shadcn/ui)
- Показ: изображение, название, цена (до 5 результатов)
- "Показать все результаты" → переход на `/search?q=...`
- Поиск по: name, description, sku, brand
- Supabase textSearch или ilike

**Страница `/search`:**
- Такая же сетка как каталог
- Фильтры + сортировка
- Заголовок: "Результаты поиска: «{query}»" + количество
- При 0 результатов: "Ничего не найдено" + рекомендуемые товары

### 6. Страница категории (`src/app/(shop)/catalog/[slug]/page.tsx`)

- Та же страница каталога, но с предвыбранной категорией
- SEO: уникальные title/description из categories.seo_title/seo_description
- Описание категории (из categories.description) над товарами

### 7. Карточка товара (`src/app/(shop)/product/[slug]/page.tsx`)

**Layout — 2 колонки:**

**Левая колонка (sticky на десктопе): Галерея**
- Главное изображение с zoom при наведении (ImageZoom компонент)
- Thumbnails снизу (горизонтальный скролл)
- Lightbox при клике (Dialog fullscreen)
- Swipe на мобильных
- Индикатор фото (1/5)

**Правая колонка:**
- Breadcrumbs: Главная → Каталог → Категория → Товар
- Название (h1, font-display)
- Рейтинг (звёзды) + количество отзывов (ссылка к секции отзывов)
- Цена (PriceTag): текущая, старая, скидка %
- **Варианты** (если есть): выбор цвета (кружки), выбор размера (кнопки)
- Наличие: "В наличии" (зелёный) / "Нет в наличии" (красный, кнопка "Уведомить")
- QuantitySelector (+/-)
- Кнопка "Добавить в корзину" (основная, крупная)
- Кнопка "Купить в 1 клик" (вторичная)
- Кнопка wishlist (сердце)
- Краткое описание
- Доставка: "Расчёт при оформлении" или предварительный расчёт СДЭК

**Табы (ниже):**
- **Описание** — rich text из product.description
- **Характеристики** — таблица из product.attributes (ключ-значение)
- **Отзывы** — список отзывов + форма добавления (имя, email, рейтинг, текст, фото)
- **Доставка и оплата** — стандартный текст из pages

**Секции под табами:**
- "С этим товаром покупают" — товары из той же категории (LIMIT 4)
- "Вы недавно смотрели" — из localStorage

**Мобильная версия:**
- Галерея на полную ширину (свайп)
- Sticky кнопка "Добавить в корзину" внизу экрана
- Табы → аккордеон

### 8. Модальное окно "Купить в 1 клик"

`src/features/product/components/OneClickModal.tsx`:

- Dialog (shadcn/ui)
- Поля: Имя, Телефон (с маской +7)
- Название товара + цена (отображение)
- Кнопка "Отправить заявку"
- Создание заказа в orders с type='one_click'
- Toast "Заявка отправлена, мы перезвоним!"

### 9. SEO для карточки товара

- Динамические meta: title, description из seo_title/seo_description или авто-генерация
- JSON-LD: Product schema (name, image, price, availability, review, brand)
- JSON-LD: BreadcrumbList
- Open Graph: изображение товара
- Canonical URL

### 10. Серверные функции

`src/features/catalog/api.ts`:

```typescript
export async function getProducts(filters: ProductFilters) {
  // Построение запроса из фильтров
  // .textSearch или .ilike для поиска
  // .gte/.lte для цены
  // .eq для категории
  // .order для сортировки
  // .range для пагинации
  // Возврат { products, total, page, totalPages }
}

export async function getProductBySlug(slug: string) {
  // Product + images + variants + category
  // Инкремент views_count
}

export async function getProductReviews(productId: number) {
  // reviews WHERE product_id AND status = 'approved'
  // ORDER BY created_at DESC
}

export async function getRelatedProducts(categoryId: number, excludeId: number) {
  // Products в той же категории, LIMIT 4
}

export async function submitReview(data: ReviewFormData) {
  // INSERT в reviews со status 'pending'
}

export async function createOneClickOrder(data: OneClickData) {
  // INSERT в orders с type 'one_click'
}
```

## Файлы к созданию

```
src/
  app/(shop)/
    catalog/
      page.tsx                          # Каталог
      [slug]/
        page.tsx                        # Категория
    product/
      [slug]/
        page.tsx                        # Карточка товара
    search/
      page.tsx                          # Страница поиска
  features/
    catalog/
      api.ts                            # Серверные функции каталога
      components/
        ProductCard.tsx                  # (уже из задачи 03)
        CatalogFilters.tsx              # Фильтры
        CatalogToolbar.tsx              # Toolbar (сортировка, вид)
        CatalogGrid.tsx                 # Сетка товаров
        SearchBar.tsx                   # Instant search
        SearchResults.tsx               # Dropdown результатов
    product/
      api.ts                            # Серверные функции товара
      components/
        ProductGallery.tsx              # Галерея с zoom
        ProductInfo.tsx                 # Основная информация
        ProductVariants.tsx             # Выбор вариантов
        ProductTabs.tsx                 # Табы (описание, хар-ки, отзывы)
        ProductReviews.tsx              # Список отзывов
        ReviewForm.tsx                  # Форма отзыва
        OneClickModal.tsx               # Купить в 1 клик
        RelatedProducts.tsx             # Похожие товары
        RecentlyViewed.tsx              # Недавно просмотренные
  shared/
    ui/
      ImageZoom.tsx                     # Зум изображения
      QuantitySelector.tsx              # Селектор количества
      Rating.tsx                        # Звёзды рейтинга
```

## Критерии готовности

- [ ] Каталог: сетка товаров, загрузка из Supabase
- [ ] Фильтры: цена, категория, наличие, статус — работают через URL params
- [ ] Сортировка работает (4 варианта)
- [ ] Пагинация работает
- [ ] Мобильные фильтры через Sheet
- [ ] Instant search с dropdown результатов
- [ ] Страница поиска
- [ ] Карточка товара: галерея с zoom, варианты, цена, кнопки
- [ ] "Купить в 1 клик" — модальное окно, создание заявки
- [ ] Отзывы: отображение + форма добавления
- [ ] Связанные товары
- [ ] SEO: meta-теги, JSON-LD (Product, BreadcrumbList)
- [ ] Адаптивность: мобильная версия всех страниц
- [ ] Sticky кнопка на мобильных

## Зависимости
- **Зависит от:** 01, 02, 03 (layout + ProductCard)
- **Блокирует:** 05 (корзина использует данные товаров)
