# Метрики и цели аналитики — «2x2»

**Дата:** 2026-04-13 · обновлено 2026-04-15 (Этап 2)
**Автор:** marketer (AI-агент)
**Для:** seo-specialist (настройка в Метрике/GA4), devops-engineer (установка счётчиков), frontend-developer (вызов `trackEvent()`)

---

## 1. Цели в Яндекс.Метрике

### 1.1 Макро-конверсии (ключевые)

| # | Цель | Тип | Условие | Ценность |
|---|---|---|---|---|
| G1 | **Успешная оплата** | JS-событие | `purchase_complete` | Динамическая (сумма заказа) |
| G2 | **Отправка «Заказать расчёт»** | JS-событие | `calc_request_submit` | 500 ₽ |
| G3 | **Отправка «Купить в 1 клик»** | JS-событие | `one_click_submit` | 300 ₽ |
| G4 | **Отправка формы контактов** | JS-событие | `contact_form_submit` | 200 ₽ |
| G5 | **Звонок (клик по tel:)** | JS-событие | `phone_click` | 200 ₽ |
| G6 | **WhatsApp (клик по wa.me)** | JS-событие | `whatsapp_click` | 150 ₽ |

### 1.2 Микро-конверсии (промежуточные)

| # | Цель | Тип | Условие |
|---|---|---|---|
| M1 | Открытие карточки услуги | Посещение URL | `/product/*` |
| M2 | Запуск калькулятора | JS-событие | `calculator_start` |
| M3 | Получение результата калькулятора | JS-событие | `calculator_result` |
| M4 | Добавление в корзину | JS-событие | `add_to_cart` |
| M5 | Начало чекаута (шаг 1) | JS-событие | `checkout_start` |
| M6 | Выбор доставки (шаг 2) | JS-событие | `checkout_delivery` |
| M7 | Начало оплаты (шаг 3) | JS-событие | `checkout_payment` |
| M8 | Подписка на email | JS-событие | `email_subscribe` |
| M9 | Просмотр портфолио | Посещение URL | `/portfolio` |
| M10 | Просмотр ≥3 страниц | Условие | Глубина >= 3 |
| M11 | Время на сайте >2 мин | Условие | Время >= 120 сек |
| M12 | Клик по Telegram | JS-событие | `telegram_click` |

---

## 2. E-commerce в Яндекс.Метрике

### Обязательные dataLayer-события

```javascript
// Просмотр карточки товара
window.dataLayer.push({
  ecommerce: {
    detail: {
      products: [{
        id: "vizitki",
        name: "Визитки двусторонние",
        price: 1700,
        brand: "2x2",
        category: "Полиграфия",
      }]
    }
  }
});

// Добавление в корзину
window.dataLayer.push({
  ecommerce: {
    add: {
      products: [{
        id: "vizitki",
        name: "Визитки двусторонние",
        price: 1700,
        quantity: 1,
        brand: "2x2",
        category: "Полиграфия",
      }]
    }
  }
});

// Покупка
window.dataLayer.push({
  ecommerce: {
    purchase: {
      actionField: {
        id: "order-123",
        revenue: 5400,
        shipping: 300,
        coupon: "FIRST5",
      },
      products: [/* ... */]
    }
  }
});
```

---

## 3. UTM-шаблоны

### Яндекс.Директ
```
utm_source=yandex
utm_medium=cpc
utm_campaign={campaign_name}
utm_content={ad_id}
utm_term={keyword}
```

### 2ГИС
```
utm_source=2gis
utm_medium=referral
utm_campaign=profile
```

### VK
```
utm_source=vk
utm_medium=social
utm_campaign={post_type}
```

### Email
```
utm_source=email
utm_medium=newsletter
utm_campaign={email_name}_{date}
```

### Telegram
```
utm_source=telegram
utm_medium=social
utm_campaign={post_type}
```

---

## 4. KPI после запуска

### 4.1 Первый месяц (baseline)

| Метрика | Цель |
|---|---|
| Уникальные посетители | 500+ |
| CR посетитель → любая заявка | >= 2% |
| Количество заявок | 10+ |
| Средний чек (полиграфия) | 5 000 – 10 000 ₽ |
| Bounce rate | < 60% |
| Средняя глубина | >= 2.5 страниц |

### 4.2 Через 3 месяца

| Метрика | Цель |
|---|---|
| Уникальные посетители | 2 000+ |
| CR посетитель → заявка | >= 3% |
| Количество заявок | 50+ |
| CR заявка → договор | >= 25% |
| Позиции в ТОП-10 Яндекс | 10+ запросов |

### 4.3 Через 6 месяцев

| Метрика | Цель |
|---|---|
| Уникальные посетители | 5 000+ |
| CR посетитель → заявка | >= 3.5% |
| Количество заявок | 100+ |
| CR заявка → договор | >= 30% |
| Доля органического трафика | >= 50% |
| Повторные заказы | >= 15% клиентов |
| NPS | >= 50 |
| Позиции в ТОП-10 Яндекс | 20+ запросов |

---

## 5. Дашборд для владельца (предложение)

В админ-панели рекомендуется вывести виджеты:

| Виджет | Источник | Обновление |
|---|---|---|
| Заявки сегодня / неделя / месяц | БД orders + leads + calc_requests | Real-time |
| Выручка (оплаченные) | БД orders (status=paid) | Real-time |
| Средний чек | БД orders | Daily |
| Популярные услуги (ТОП-5) | БД order_items | Daily |
| Конверсия воронки | Я.Метрика API (P2) | Daily |
| Источники трафика | Я.Метрика API (P2) | Daily |

---

## 6. Инструменты

| Инструмент | Статус | Действие |
|---|---|---|
| Яндекс.Метрика | Не подключена | Создать счётчик, установить код |
| Google Analytics 4 | Решение клиента | Опционально |
| Яндекс.Вебмастер | Не подключен | Подтвердить домен, отправить sitemap |
| Google Search Console | Не подключен | Подтвердить домен, отправить sitemap |
| Hotjar / Вебвизор | В Метрике бесплатно | Включить запись сессий |

---

## 7. События для frontend-developer

Все события отправлять через единую функцию `trackEvent()`:

```typescript
// src/core/lib/analytics.ts

export function trackEvent(name: string, params?: Record<string, unknown>) {
  // Яндекс.Метрика
  if (typeof window !== "undefined" && window.ym) {
    window.ym(METRIKA_ID, "reachGoal", name, params);
  }
  
  // GA4 (если подключен)
  if (typeof window !== "undefined" && window.gtag) {
    window.gtag("event", name, params);
  }

  // dataLayer для e-commerce
  if (params?.ecommerce) {
    window.dataLayer?.push({ ecommerce: params.ecommerce });
  }
}
```

### Где вызывать

| Компонент | Событие | Когда |
|---|---|---|
| ProductInfo.tsx | `add_to_cart` | клик «В корзину» |
| OneClickModal.tsx | `one_click_submit` | отправка формы |
| CalcRequestModal.tsx | `calc_request_submit` | отправка формы |
| ContactsPage form | `contact_form_submit` | отправка формы |
| Header tel: link | `phone_click` | клик по телефону |
| Footer/CTA wa.me link | `whatsapp_click` | клик по WhatsApp |
| Calculator widget | `calculator_start`, `calculator_result` | открытие, получение результата |
| Checkout stepper | `checkout_start`, `checkout_delivery`, `checkout_payment` | переход на шаг |
| Footer email form | `email_subscribe` | отправка |
| Payment success | `purchase_complete` | callback от CDEK Pay |

---

*Документ передан seo-specialist'у для настройки и devops-engineer'у для установки счётчиков.*

---

## Addendum — Этап 2 (2026-04-15)

Stage 2 добавил 5 новых роутов и 8+ UI-точек. Обновлённая карта «где вызывать `trackEvent()`»:

| Компонент (2x2-Yna) | Событие | Когда | Параметры |
|---|---|---|---|
| `HeroSection.tsx` primary button | `hero_cta_click` | клик | `{ target: '/calculator' | '/contacts' }` |
| `HeroSection.tsx` secondary button | `hero_cta_click` | клик | `{ target: '/portfolio' }` |
| `ProductCard.tsx` Link (CTA) | `product_card_click` | клик | `{ product_id, pricing_mode, source: 'catalog' }` |
| `ProductInfo.tsx` «Купить в 1 клик» (после fix H1) | `one_click_open` | клик | `{ product_id, source: 'product_info' }` |
| `ProductInfo.tsx` «Заказать расчёт» | `quote_open` | клик | `{ product_id, source: 'product_info' }` |
| `ProductInfo.tsx` «В корзину» | `add_to_cart` | клик | `{ product_id, price, pricing_mode: 'fixed' }` |
| `ProductCalculator.tsx` initial render | `calculator_start` | mount | `{ product_id }` |
| `ProductCalculator.tsx` setResult | `calculator_result` | после расчёта, debounce 500ms | `{ product_id, total }` |
| `ProductCalculator.tsx` «В корзину» | `add_to_cart` | клик | `{ product_id, price: total, calculated: true }` |
| `ProductCalculator.tsx` «Уточнить у менеджера» | `quote_open` | клик | `{ product_id, source: 'calculator' }` |
| `StickyMobileBar.tsx` primary | `sticky_cta_click` | клик | `{ product_id, pricing_mode }` |
| `OneClickModal.tsx` `handleSubmit` | `one_click_submit` | success | `{ product_id, product_name }` |
| `QuoteModal.tsx` `handleSubmit` | `calc_request_submit` | success | `{ product_id, product_name, has_prefill }` |
| `blog/[slug]` related posts | `blog_related_click` | клик | `{ from_slug, to_slug }` |
| `blog/[slug]` CTA в теле (после fix M3) | `blog_cta_click` | клик | `{ slug, cta_type: 'calculator' | 'contact' }` |
| `calculator/page.tsx` карточки hub | `calculator_hub_click` | клик | `{ category_slug }` |
| Все `tel:+79324247740` | `phone_click` | клик | `{ source: 'header' | 'footer' | 'product' | 'contacts' | 'cta' }` |
| Все `wa.me/79324247740` | `whatsapp_click` | клик | `{ source }` |
| Все `t.me/...` | `telegram_click` | клик | `{ source }` |
| `newsletter` footer form | `email_subscribe` | success | `{ source: 'footer' }` |
| `ContactForm.tsx` `handleSubmit` | `contact_form_submit` | success | `{ source: 'contacts_page' }` |

### Новые KPI Этапа 2 (добавить в Я.Метрику)

| KPI | Формула | Цель |
|---|---|---|
| **CR calculator → lead** | `(calc_request_submit + add_to_cart с calculated=true) / calculator_start` | ≥15% к 6-му месяцу |
| **CR blog → lead** | `(calc_request_submit + one_click_submit) с source='blog' / visits /blog/*` | ≥3% к 6-му месяцу |
| **CR product_info_cta → lead** | `one_click_submit / product_card_click` | ≥8% к 3-му месяцу |
| **% лидов из калькулятора** | `calc_request_submit(source='calculator') / все лиды` | ≥25% к 6-му месяцу |
| **Bounce rate /product/[slug]** | стандартный | ≤50% к 3-му месяцу (после fix H1) |
| **Время на /blog/[slug]** | стандартный | ≥2:30 мин (признак, что читают) |

### Интеграция с бэкендом для e-commerce

Backend-developer должен при успехе `/api/orders/*` передавать `order_id`, `revenue`, `items[]` в client-callback → frontend вызывает:

```typescript
window.dataLayer?.push({
  ecommerce: {
    purchase: {
      actionField: { id: orderId, revenue, shipping, coupon },
      products: items.map(i => ({
        id: i.product_id, name: i.name, price: i.price, quantity: i.quantity,
        category: i.category_name
      }))
    }
  }
})
trackEvent('purchase_complete', { order_id: orderId, revenue })
```

Это событие — главный KPI (G1). Без него ROI по Я.Директу невозможно рассчитать.
