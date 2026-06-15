# Техническая справка: СДЭК API v2 + CDEK Pay + СДЭК Widget

Справочный документ для агентов, работающих с интеграцией СДЭК.

## 1. CDEK API v2

### Среды

| Среда | Base URL |
|---|---|
| Тестовая | `https://api.edu.cdek.ru/v2` |
| Боевая | `https://api.cdek.ru/v2` |

### Аутентификация (OAuth 2.0)

**POST** `{base}/oauth/token`  
Content-Type: `application/x-www-form-urlencoded`

| Параметр | Значение |
|---|---|
| grant_type | client_credentials |
| client_id | Account ID |
| client_secret | Secret |

**Тестовые ключи:**
- client_id: `wqGwiQx0gg8mLtiEKsUinjVSICCjtTEP`
- client_secret: `RmAmgvSgSl1yirlz9QupbzOJVqhCxcP5`

**Ответ:**
```json
{
  "access_token": "eyJ...",
  "token_type": "bearer",
  "expires_in": 3599
}
```

Токен живёт 1 час. Использование: `Authorization: Bearer {token}`. Кэшировать и обновлять до истечения.

### Основные эндпоинты

#### Калькулятор

| Метод | Endpoint | Описание |
|---|---|---|
| POST | `/calculator/tariff` | Расчёт по коду тарифа |
| POST | `/calculator/tarifflist` | Расчёт по всем доступным тарифам |

**Тело запроса:**
```json
{
  "type": 1,
  "tariff_code": 136,
  "from_location": { "code": 270 },
  "to_location": { "code": 44 },
  "packages": [{ "weight": 1000, "length": 20, "width": 15, "height": 10 }]
}
```

**Ответ:**
```json
{
  "delivery_sum": 450.0,
  "period_min": 2,
  "period_max": 4,
  "total_sum": 450.0,
  "currency": "RUB"
}
```

**Поля Location:** `code` (код города СДЭК), `postal_code`, `country_code` (RU), `city`, `address`, `fias_guid`, `longitude`, `latitude`

#### Заказы

| Метод | Endpoint | Описание |
|---|---|---|
| POST | `/orders` | Создание заказа |
| GET | `/orders/{uuid}` | Информация по UUID |
| GET | `/orders?cdek_number={n}` | По номеру СДЭК |
| PATCH | `/orders` | Изменение |
| DELETE | `/orders/{uuid}` | Удаление |

**Создание заказа:**
```json
{
  "type": 1,
  "number": "ORDER-12345",
  "tariff_code": 136,
  "shipment_point": "NSK123",
  "delivery_point": "MSK456",
  "sender": {
    "name": "Магазин",
    "phones": [{ "number": "+79001234567" }]
  },
  "recipient": {
    "name": "Покупатель",
    "phones": [{ "number": "+79009876543" }]
  },
  "packages": [{
    "number": "PKG-001",
    "weight": 1000,
    "length": 20, "width": 15, "height": 10,
    "items": [{
      "name": "Товар",
      "ware_key": "ART-001",
      "payment": { "value": 0 },
      "cost": 1500,
      "amount": 1,
      "weight": 1000
    }]
  }]
}
```

- `type: 1` = интернет-магазин, `type: 2` = обычная доставка
- `shipment_point`/`delivery_point` — коды ПВЗ
- `from_location`/`to_location` — для курьерских тарифов

**Ответ:** `{ "entity": { "uuid": "..." }, "requests": [{ "state": "SUCCESSFUL" }] }`

#### Пункты выдачи (ПВЗ)

**GET** `/deliverypoints`

Параметры: `city_code`, `postal_code`, `type` (PVZ/POSTAMAT/ALL), `country_code`, `have_cashless`, `have_cash`, `allowed_cod`, `is_dressing_room`

#### Города

**GET** `/location/cities`

Параметры: `country_codes`, `city` (поиск по названию), `code`, `postal_code`, `size`, `page`

#### Вебхуки

**POST** `/webhooks` — подписка

```json
{ "url": "https://your-site.com/api/cdek/webhook", "type": "ORDER_STATUS" }
```

Типы: `ORDER_STATUS`, `PRINT_FORM`

**Payload вебхука:**
```json
{
  "type": "ORDER_STATUS",
  "uuid": "...",
  "attributes": {
    "cdek_number": "1106321645",
    "number": "ORDER-12345",
    "status_code": "3",
    "status_date_time": "2020-08-10T21:32:12+0700"
  }
}
```

### Тарифы для интернет-магазинов

| Код | Название | Режим |
|---|---|---|
| 136 | Посылка склад-склад | склад → ПВЗ |
| 137 | Посылка склад-дверь | склад → курьер |
| 138 | Посылка дверь-склад | курьер → ПВЗ |
| 139 | Посылка дверь-дверь | курьер → курьер |
| 233 | Экономичная склад-дверь | склад → курьер (дешевле) |
| 234 | Экономичная склад-склад | склад → ПВЗ (дешевле) |

### Статусы заказов

| Код | Статус |
|---|---|
| 1 | Создан |
| 2 | Удалён |
| 3 | Принят на склад отправителя |
| 6 | Выдан на отправку |
| 7 | Сдан перевозчику |
| 13 | Принят на склад получателя |
| 16 | Выдан на доставку |
| 18 | **Вручен** |
| 20 | Не вручен |

### Обработка ошибок

Формат: `{ "errors": [{ "code": "v2_invalid_tariff", "message": "..." }] }`

При `v2_unauthorized` — сбросить кэш токена и перезапросить.

---

## 2. CDEK Pay

### Что это
Интернет-эквайринг от СДЭК. Комиссия от 1%. Карты (Visa/MC/МИР), СБП, электронные кошельки.

### URL

| Режим | Создание платежа | Проверка статуса |
|---|---|---|
| Боевой | POST `https://secure.cdekfin.ru/merchant_api/payment_orders` | GET `/merchant_api/payments` |
| Тестовый | POST `https://secure.cdekfin.ru/test_merchant_api/payment_orders` | GET `/test_merchant_api/payments` |

### Создание платежа

Параметры:
- Номер заказа
- Email пользователя
- Логин магазина
- Сумма (`amount`)
- Список товаров (`goods`)
- `success_url` — URL при успешной оплате
- `fail_url` — URL при неудаче
- **signature** — SHA256 подпись

**Формирование подписи:**
1. Конкатенация параметров по правилам
2. Добавить Secret key
3. SHA256 hash

**Ответ:**
```json
{
  "order_number": "CDEKPAY-123456",
  "payment_url": "https://secure.cdekfin.ru/pay/..."
}
```

Перенаправить пользователя на `payment_url`.

### Вебхук
CDEK Pay отправляет POST на указанный URL при изменении статуса. Данные подписаны тем же ключом. Проверять подпись!

---

## 3. СДЭК Widget

### Подключение

```html
<script src="https://cdn.jsdelivr.net/npm/@cdek-it/widget@3"></script>
<div id="cdek-map" style="height: 500px;"></div>
```

**Контейнер обязательно должен иметь height!**

### Зависимости
- Ключ Yandex Maps API
- Серверный прокси (API route в Next.js) для авторизации и расчётов

### Инициализация

```javascript
new window.CDEKWidget({
  apiKey: 'yandex-maps-key',
  root: 'cdek-map',
  servicePath: '/api/cdek/proxy',
  from: { country_code: 'RU', city: 'Город', code: 270 },
  defaultLocation: 'Москва',
  canChoose: true,
  lang: 'rus',
  currency: 'RUB',
  popup: true,
  goods: [{ width: 10, height: 10, length: 10, weight: 1000 }],
  tariffs: {
    office: [234, 136],
    door: [233, 137],
  },
  onReady: () => {},
  onCalculate: (tariffs, address) => {},
  onChoose: (mode, tariff, address) => {
    // mode: "door" | "office"
    // tariff: { tariff_code, tariff_name, period_min, period_max, delivery_sum }
    // address: { city_code, city, type, code, name, address, work_time, location }
  }
});
```

### Ключевые параметры

| Параметр | Описание |
|---|---|
| apiKey | Ключ Yandex Maps API |
| root | ID контейнера |
| servicePath | URL серверного прокси |
| from | Адрес отправки |
| defaultLocation | Начальное положение карты |
| popup | Режим модального окна |
| goods | Массив посылок {width, height, length, weight} |
| tariffs | { office: [...], door: [...] } — коды тарифов |

### Методы

- `widget.open()` / `widget.close()` — модальное окно
- `widget.addParcel(parcel)` — добавить посылку
- `widget.getParcels()` / `widget.resetParcels()`
- `widget.updateLocation(str|[lat,lng])`

---

## 4. Интеграция с Next.js

### Серверный прокси (`/api/cdek/proxy`)

Заменяет `service.php`. Задачи:
1. OAuth авторизация (кэширование токена)
2. Проксирование запросов виджета к СДЭК API
3. Действия: `offices` (список ПВЗ) и `calculate` (расчёт тарифов)

### React-компонент виджета

```typescript
'use client';
// CdekWidget.tsx
// Props: onSelect, goods
// useEffect → new window.CDEKWidget({...})
// onChoose → props.onSelect(mode, tariff, address)
```

Подключить скрипт виджета через `next/script` с strategy="beforeInteractive".

### Checkout Flow

```
1. Корзина → Чекаут
2. Контактные данные (имя, телефон)
3. СДЭК Widget → выбор ПВЗ/курьера
   → сохраняем: tariff_code, delivery_point, delivery_sum, period
4. Итого = товары + delivery_sum - скидка
5. Кнопка "Оплатить" → POST /api/orders (создание в БД)
   → POST /api/payment/create (CDEK Pay)
   → redirect на payment_url
6. Пользователь оплачивает
7. Webhook от CDEK Pay → /api/payment/webhook → обновляем payment_status
8. При success: POST /api/cdek/order → создаём заказ в СДЭК
9. Webhook от СДЭК → /api/cdek/webhook → обновляем статус доставки
```

### ENV-переменные

```env
CDEK_API_URL=https://api.edu.cdek.ru/v2
CDEK_CLIENT_ID=wqGwiQx0gg8mLtiEKsUinjVSICCjtTEP
CDEK_CLIENT_SECRET=RmAmgvSgSl1yirlz9QupbzOJVqhCxcP5
NEXT_PUBLIC_YANDEX_MAPS_API_KEY=
CDEK_PAY_SHOP_LOGIN=
CDEK_PAY_SECRET_KEY=
CDEK_PAY_BASE_URL=https://secure.cdekfin.ru
```

### Ссылки на документацию

- API v2: https://api-docs.cdek.ru/29923741.html
- Калькулятор: https://api-docs.cdek.ru/63345519.html
- Заказы: https://api-docs.cdek.ru/29923926.html
- ПВЗ: https://api-docs.cdek.ru/36990336.html
- Вебхуки: https://api-docs.cdek.ru/29924139.html
- Ошибки: https://api-docs.cdek.ru/63344418.html
- CDEK Pay: https://api.cdekfin.ru
- Widget Wiki: https://github.com/cdek-it/widget/wiki
- Widget для Next.js: https://github.com/disa4148/cdek-widget-3.0
