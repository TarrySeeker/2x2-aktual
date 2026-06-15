# Задача 05: Корзина, Чекаут, СДЭК, Оплата

## Роль агента
Ты — frontend/fullstack-разработчик. Твоя задача — реализовать корзину, страницу оформления заказа с интеграцией СДЭК и CDEK Pay.

## Контекст
Прочитай `CLAUDE.md`, `02-database-schema.md`, `cdek-reference.md` (техническая справка по СДЭК API).

## Что нужно сделать

### 1. Zustand Store: Корзина (`src/store/cart.ts`)

```typescript
import { create } from "zustand";
import { persist } from "zustand/middleware";

interface CartItem {
  productId: number;
  variantId?: number;
  name: string;
  slug: string;
  price: number;
  oldPrice?: number;
  quantity: number;
  imageUrl: string;
  sku?: string;
  attributes?: Record<string, string>; // { color: "Красный", size: "XL" }
  maxStock: number;
}

interface CartStore {
  items: CartItem[];
  addItem: (item: Omit<CartItem, "quantity">) => void;
  removeItem: (productId: number, variantId?: number) => void;
  updateQuantity: (productId: number, variantId: number | undefined, quantity: number) => void;
  clearCart: () => void;
  getTotal: () => number;
  getItemsCount: () => number;
}
```

- **persist** в localStorage
- При добавлении: если товар/вариант уже есть — увеличить quantity
- Проверка maxStock при увеличении

### 2. Zustand Store: Wishlist (`src/store/wishlist.ts`)

```typescript
interface WishlistStore {
  items: number[]; // product IDs
  toggle: (productId: number) => void;
  has: (productId: number) => boolean;
  clear: () => void;
}
```

### 3. Slide-over корзина (`src/features/cart/components/CartSheet.tsx`)

- Sheet (shadcn/ui) справа, открывается при добавлении товара
- Список товаров: изображение, название, атрибуты, цена, QuantitySelector, удалить
- Итого
- Прогресс-бар до бесплатной доставки (порог из settings.free_delivery_threshold)
- Кнопка "Оформить заказ" → `/checkout`
- Кнопка "Продолжить покупки" → закрыть
- Анимация slideInRight
- Если пустая: "Корзина пуста" + кнопка "В каталог"

### 4. Страница корзины (`src/app/(shop)/cart/page.tsx`)

- Полная версия корзины (таблица на десктопе)
- Столбцы: фото, товар, цена, количество, сумма, удалить
- Поле промокода + кнопка "Применить"
- Блок итого: подытог, скидка (если промокод), доставка (расчёт при оформлении), итого
- Кнопка "Оформить заказ"
- Кнопка "Очистить корзину"

### 5. Применение промокода

`src/features/cart/api.ts`:

```typescript
export async function validatePromoCode(code: string, subtotal: number) {
  // Проверить: существует, is_active, дата валидности, лимит использований, min_order_amount
  // Вернуть: { valid: boolean, discount: number, error?: string }
}
```

### 6. Страница чекаута (`src/app/(shop)/checkout/page.tsx`)

**Одностраничный чекаут:**

**Левая колонка (форма):**

**Шаг 1: Контактные данные**
- Имя (обязательно)
- Телефон (обязательно, маска +7 (___) ___-__-__)
- Email (опционально)
- React Hook Form + Zod валидация

**Шаг 2: Доставка**
- Выбор способа: ПВЗ / Курьер
- **СДЭК Widget** — карта для выбора ПВЗ (см. cdek-reference.md)
  - Подключить через `<Script src="https://cdn.jsdelivr.net/npm/@cdek-it/widget@3">`
  - Серверный прокси: `/api/cdek/proxy`
  - Коллбэк `onChoose`: сохранить tariff_code, delivery_point, delivery_sum, period
- При выборе курьера: поле адреса
- Отображение: выбранный ПВЗ, стоимость доставки, сроки

**Шаг 3: Оплата**
- Подтверждение заказа
- Кнопка "Оплатить {total} руб." → создание заказа → редирект на CDEK Pay

**Правая колонка (sticky): Сводка заказа**
- Список товаров (миниатюра, название, кол-во, цена)
- Промокод (если применён)
- Подытог
- Доставка (обновляется при выборе ПВЗ)
- Скидка
- **Итого** (жирным, крупно)

### 7. API Routes

**`src/app/api/cdek/proxy/route.ts`** — прокси для СДЭК Widget:
- OAuth2 авторизация (кэширование токена)
- Проксирование запросов виджета к СДЭК API
- Действия: `offices` (ПВЗ), `calculate` (расчёт)

**`src/app/api/cdek/calculate/route.ts`** — расчёт доставки:
- POST: { from_code, to_code, packages }
- Вызов СДЭК API `/calculator/tarifflist`
- Возврат тарифов с ценами

**`src/app/api/cdek/order/route.ts`** — создание заказа СДЭК:
- POST: данные заказа
- Вызов СДЭК API `POST /orders`
- Сохранение cdek_order_uuid в БД

**`src/app/api/cdek/webhook/route.ts`** — вебхук от СДЭК:
- POST: статус заказа
- Обновление статуса в orders
- Запись в order_status_history

**`src/app/api/payment/create/route.ts`** — создание платежа CDEK Pay:
- POST: order_id
- Формирование подписи SHA256
- Вызов CDEK Pay API
- Сохранение payment_order_number в orders
- Возврат payment_url для редиректа

**`src/app/api/payment/webhook/route.ts`** — вебхук от CDEK Pay:
- POST: статус платежа
- Верификация подписи
- Обновление payment_status в orders
- При успехе: создание заказа в СДЭК (вызов /api/cdek/order)

**`src/app/api/orders/route.ts`** — создание заказа в БД:
- POST: данные формы чекаута + товары корзины
- Валидация через Zod
- Создание order + order_items
- Обновление used_count промокода
- Возврат order_id

### 8. Страница успешного заказа (`src/app/(shop)/checkout/success/page.tsx`)

- "Спасибо за заказ!"
- Номер заказа
- Сводка: товары, доставка, итого
- Сроки доставки
- Кнопка "На главную"

### 9. CdekWidget компонент (`src/features/checkout/components/CdekWidget.tsx`)

```typescript
"use client";
// Обёртка над СДЭК Widget для React
// Props: onSelect, goods (вес/размеры из корзины)
// Инициализация виджета через useEffect
// Прокси через /api/cdek/proxy
// Коллбэки: onReady, onCalculate, onChoose
```

### 10. Wishlist страница (`src/app/(shop)/wishlist/page.tsx`)

- Сетка товаров из wishlist store
- Загрузка данных товаров по ID из Supabase
- Кнопка "Добавить в корзину"
- Кнопка "Удалить из избранного"
- Если пустой: "Избранное пусто" + кнопка "В каталог"

## Файлы к созданию

```
src/
  store/
    cart.ts                             # Zustand корзина
    wishlist.ts                         # Zustand избранное
  app/(shop)/
    cart/
      page.tsx                          # Страница корзины
    checkout/
      page.tsx                          # Чекаут
      success/
        page.tsx                        # Успешный заказ
    wishlist/
      page.tsx                          # Избранное
  app/api/
    cdek/
      proxy/route.ts                    # Прокси для виджета
      calculate/route.ts                # Расчёт доставки
      order/route.ts                    # Создание заказа СДЭК
      webhook/route.ts                  # Вебхук СДЭК
    payment/
      create/route.ts                   # Создание платежа CDEK Pay
      webhook/route.ts                  # Вебхук CDEK Pay
    orders/
      route.ts                          # Создание заказа в БД
  features/
    cart/
      api.ts                            # Промокоды, валидация
      components/
        CartSheet.tsx                   # Slide-over корзина
        CartItem.tsx                    # Элемент корзины
        CartSummary.tsx                 # Сводка (подытог, доставка, итого)
        PromoCodeInput.tsx              # Поле промокода
    checkout/
      components/
        CheckoutForm.tsx                # Форма чекаута
        ContactStep.tsx                 # Контактные данные
        DeliveryStep.tsx                # Выбор доставки
        CdekWidget.tsx                  # Обёртка СДЭК Widget
        OrderSummary.tsx                # Сводка заказа (sticky)
        PaymentButton.tsx               # Кнопка оплаты
```

## Критерии готовности

- [ ] Zustand: корзина с persist, добавление/удаление/количество
- [ ] Zustand: wishlist с persist
- [ ] CartSheet: slide-over, прогресс-бар, товары
- [ ] Страница корзины: таблица, промокод, итого
- [ ] Промокоды: валидация и применение скидки
- [ ] Чекаут: контактные данные с валидацией (Zod)
- [ ] СДЭК Widget: отображение карты, выбор ПВЗ/курьера
- [ ] API прокси для СДЭК работает (OAuth + проксирование)
- [ ] Расчёт доставки обновляет стоимость в чекауте
- [ ] Создание заказа в БД (orders + order_items)
- [ ] CDEK Pay: создание платежа, редирект, вебхук
- [ ] Вебхук СДЭК: обновление статуса доставки
- [ ] Страница успешного заказа
- [ ] Wishlist: отображение, добавление в корзину
- [ ] Адаптивная мобильная версия всех страниц

## Зависимости
- **Зависит от:** 01, 02, 03 (layout), 04 (ProductCard)
- **Блокирует:** 08 (управление заказами в админке зависит от структуры заказов)
