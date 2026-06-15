# Задача 07: Админка — Управление товарами и категориями

## Роль агента
Ты — fullstack-разработчик. Твоя задача — реализовать полное управление товарами и категориями в админ-панели.

## Контекст
Прочитай `CLAUDE.md`, `02-database-schema.md`, `06-admin-core.md` (компоненты AdminTable, AdminPageHeader, ConfirmDialog и т.д.).

## Что нужно сделать

### 1. Страница товаров (`src/app/admin/products/page.tsx`)

**Заголовок:** "Товары" + кнопка "Добавить товар"

**Toolbar:**
- Поиск по названию/SKU
- Фильтры: статус (active/draft/archived), категория
- Переключатель вида: таблица / карточки

**Таблица (TanStack Table через AdminTable):**
- Чекбокс (массовые действия)
- Фото (thumbnail)
- Название (ссылка на редактирование)
- SKU
- Категория
- Цена / Старая цена
- Остаток (красный если < 5)
- Статус (badge: зелёный/жёлтый/серый)
- Дата создания
- Действия: редактировать, дублировать, архивировать, удалить

**Массовые действия:**
- Изменить статус
- Изменить категорию
- Удалить выбранные

**Пагинация:** 20 товаров на страницу

### 2. Диалог создания/редактирования товара

`src/features/admin/components/ProductDialog.tsx`

**Dialog (shadcn/ui) на весь экран или Sheet:**

**Табы:**

**Таб "Основное":**
- Название (обязательно)
- Slug (авто-генерация из названия, transliteration, можно редактировать)
- Категория (Select с деревом категорий)
- Статус (Select: active/draft/archived)
- Краткое описание (textarea)
- Описание (TipTap rich text editor):
  - Bold, Italic, Underline
  - Заголовки h2, h3
  - Списки (ul, ol)
  - Ссылки
  - Изображения (загрузка в Supabase Storage)
  - Выравнивание

**Таб "Цены и склад":**
- Цена (обязательно)
- Старая цена (для отображения скидки)
- Себестоимость
- SKU
- Штрихкод
- Остаток на складе (number input)
- Вес (граммы)
- Габариты: длина, ширина, высота (см)

**Таб "Изображения":**
- Drag-and-drop зона загрузки (react-dropzone)
- Мульти-загрузка (до 10 фото)
- Превью загруженных
- Drag-and-drop сортировка (dnd-kit)
- Отметка "Главное фото"
- Удаление
- Загрузка в Supabase Storage (bucket: products)
- Автоматическое сжатие на клиенте перед загрузкой

**Таб "Варианты":**
- Добавление вариантов (кнопка "+ Добавить вариант")
- Для каждого варианта:
  - Название (например: "Красный / XL")
  - SKU варианта
  - Цена (если отличается от основной)
  - Старая цена
  - Остаток
  - Атрибуты (JSONB): ключ-значение пары (color, size, material и т.д.)
  - Изображение
  - Активен/неактивен
- Drag-and-drop сортировка вариантов

**Таб "Характеристики":**
- Динамические ключ-значение пары для attributes JSONB
- Кнопка "+ Добавить характеристику"
- Ключ (input) + Значение (input) + кнопка удалить
- Предустановленные ключи из категории (если настроены)

**Таб "SEO":**
- SEO Title (с превью длины, макс 60 символов)
- SEO Description (с превью длины, макс 160 символов)
- SEO Keywords
- SERP Preview — как будет выглядеть в поисковике
- Авто-генерация из названия и описания (кнопка "Сгенерировать")

**Нижняя панель (sticky):**
- Кнопка "Сохранить" (primary)
- Кнопка "Сохранить и закрыть"
- Кнопка "Отмена"
- Кнопка "Удалить" (destructive, только при редактировании)

### 3. Функция транслитерации для slug

`src/core/lib/transliterate.ts`:

```typescript
export function transliterate(text: string): string {
  // Кириллица → латиница
  // Пробелы → дефисы
  // Убрать спецсимволы
  // toLowerCase
}
```

### 4. Страница категорий (`src/app/admin/categories/page.tsx`)

**Древовидный список:**
- Категории с вложенностью (parent_id)
- Drag-and-drop сортировка (dnd-kit)
- Для каждой: название, slug, количество товаров, статус
- Кнопки: редактировать, добавить подкатегорию, удалить

**Диалог создания/редактирования категории:**
- Название
- Slug (авто-генерация)
- Родительская категория (Select с деревом)
- Описание (textarea)
- Изображение (загрузка)
- Активна/неактивна
- SEO title, SEO description

### 5. Серверные функции

`src/features/admin/api/products.ts`:

```typescript
export async function getAdminProducts(filters: AdminProductFilters) {
  // Список товаров с фильтрами, пагинацией
  // JOIN: images (first), category
}

export async function getProductById(id: number) {
  // Product + all images + all variants + category
}

export async function createProduct(data: ProductFormData) {
  // INSERT product
  // INSERT product_images (если есть)
  // INSERT product_variants (если есть)
}

export async function updateProduct(id: number, data: ProductFormData) {
  // UPDATE product
  // UPSERT images (delete removed, insert new, update order)
  // UPSERT variants
}

export async function deleteProduct(id: number) {
  // DELETE product (CASCADE удалит images, variants)
}

export async function duplicateProduct(id: number) {
  // Копировать товар с новым slug (+ "-copy")
}

export async function bulkUpdateStatus(ids: number[], status: ProductStatus) {}
export async function bulkDelete(ids: number[]) {}
```

`src/features/admin/api/categories.ts`:

```typescript
export async function getCategoriesTree() {
  // Все категории, построить дерево из parent_id
}

export async function createCategory(data: CategoryFormData) {}
export async function updateCategory(id: number, data: CategoryFormData) {}
export async function deleteCategory(id: number) {
  // Проверить: есть ли товары в категории? Если да — запросить подтверждение
}
export async function reorderCategories(items: { id: number; sort_order: number; parent_id: number | null }[]) {}
```

### 6. Загрузка изображений

`src/features/admin/api/upload.ts`:

```typescript
export async function uploadImage(file: File, bucket: string, path: string) {
  // Upload в Supabase Storage
  // Вернуть публичный URL
}

export async function deleteImage(path: string, bucket: string) {
  // Удалить из Storage
}
```

`src/app/api/upload/route.ts`:

```typescript
// API route для загрузки через FormData
// Валидация: тип файла (jpg, png, webp), размер (макс 5MB)
// Сжатие на сервере (sharp) — опционально
// Загрузка в Supabase Storage
// Возврат URL
```

## Файлы к созданию

```
src/
  app/admin/
    products/
      page.tsx                          # Список товаров
    categories/
      page.tsx                          # Категории (дерево)
  app/api/
    upload/
      route.ts                          # Загрузка изображений
  features/
    admin/
      api/
        products.ts                     # CRUD товаров
        categories.ts                   # CRUD категорий
        upload.ts                       # Загрузка файлов
      components/
        ProductDialog.tsx               # Диалог товара (полный)
        ProductForm.tsx                 # Форма товара (табы)
        ProductImagesTab.tsx            # Таб изображений
        ProductVariantsTab.tsx          # Таб вариантов
        ProductAttributesTab.tsx        # Таб характеристик
        ProductSeoTab.tsx               # Таб SEO
        CategoryDialog.tsx              # Диалог категории
        CategoryTree.tsx                # Дерево категорий (drag-and-drop)
        RichTextEditor.tsx              # TipTap editor обёртка
        ImageUploader.tsx               # Drag-and-drop загрузка
        SerpPreview.tsx                 # Превью SERP
  core/
    lib/
      transliterate.ts                  # Транслитерация для slug
```

## Критерии готовности

- [ ] Список товаров: таблица с поиском, фильтрами, пагинацией
- [ ] Создание товара: все табы (основное, цены, изображения, варианты, характеристики, SEO)
- [ ] Редактирование товара: данные загружаются, сохраняются
- [ ] Удаление товара с подтверждением
- [ ] Дублирование товара
- [ ] Массовые действия: статус, удаление
- [ ] Rich text editor (TipTap) работает
- [ ] Загрузка изображений в Supabase Storage
- [ ] Drag-and-drop сортировка изображений
- [ ] Варианты товара: CRUD
- [ ] Slug: авто-генерация + транслитерация
- [ ] Категории: дерево с вложенностью
- [ ] Категории: CRUD + drag-and-drop сортировка
- [ ] SERP Preview работает
- [ ] Валидация форм (Zod)

## Зависимости
- **Зависит от:** 01, 02, 06 (admin layout + компоненты)
- **Блокирует:** нет
