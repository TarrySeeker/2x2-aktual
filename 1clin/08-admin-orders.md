# Задача 08: Админка — Управление заказами и клиентами

## Роль агента
Ты — fullstack-разработчик. Твоя задача — реализовать управление заказами и клиентами в админ-панели.

## Контекст
Прочитай `CLAUDE.md`, `02-database-schema.md`, `05-cart-checkout.md` (структура заказов), `06-admin-core.md` (компоненты админки), `cdek-reference.md` (статусы СДЭК).

## Что нужно сделать

### 1. Страница заказов (`src/app/admin/orders/page.tsx`)

**Заголовок:** "Заказы" + badge с количеством новых

**Табы-фильтры вверху:**
- Все заказы
- Новые (new) — badge с числом
- В обработке (confirmed + assembling)
- Отправленные (shipped)
- Доставленные (delivered + completed)
- Отменённые (cancelled)
- Заявки "1 клик" (type = 'one_click')

**Toolbar:**
- Поиск по номеру заказа, имени, телефону
- Фильтр по дате (от — до, DatePicker)
- Фильтр по способу оплаты
- Экспорт в Excel/CSV

**Таблица:**
- Номер заказа (ORD-000001)
- Тип (иконка: корзина или молния для "1 клик")
- Клиент (имя + телефон)
- Статус (StatusBadge с цветом)
- Оплата (paid/pending/failed — badge)
- Сумма
- Доставка (ПВЗ/Курьер + город)
- Дата создания
- Действия: просмотр, изменить статус

**Массовые действия:**
- Изменить статус
- Экспорт выбранных

### 2. Детальная карточка заказа (`src/app/admin/orders/[id]/page.tsx`)

**Layout — 2 колонки:**

**Левая колонка:**

**Блок "Состав заказа":**
- Таблица: фото, название, SKU, атрибуты, цена, кол-во, сумма
- Подытог, доставка, скидка (промокод), итого

**Блок "Клиент":**
- Имя, телефон (кликабельный), email
- История заказов клиента (по телефону/email)

**Блок "Доставка":**
- Способ: ПВЗ или Курьер
- Адрес доставки / ПВЗ
- Тариф СДЭК + сроки
- Стоимость доставки
- Трекинг СДЭК (ссылка, если есть cdek_tracking_url)
- Статус доставки от СДЭК

**Блок "Оплата":**
- Статус оплаты (badge)
- Номер платежа CDEK Pay
- Дата оплаты
- Сумма

**Правая колонка:**

**Блок "Статус заказа":**
- Текущий статус (крупно, цветной badge)
- Dropdown для смены статуса
- Workflow: визуальный степпер (Новый → Подтверждён → Собирается → Отправлен → Доставлен → Завершён)
- Кнопка "Изменить статус" → запись в order_status_history

**Блок "История статусов":**
- Timeline: дата + время, статус, кто изменил, комментарий
- Данные из order_status_history

**Блок "Комментарий менеджера":**
- Textarea для внутренних заметок
- Сохранение в orders.manager_comment

**Блок "Действия":**
- Назначить менеджера (Select из profiles)
- Печать накладной (генерация PDF или вызов СДЭК print API)
- Отменить заказ (с подтверждением)

### 3. Смена статуса заказа

`src/features/admin/api/orders.ts`:

```typescript
export async function updateOrderStatus(orderId: number, status: OrderStatus, comment?: string) {
  // 1. UPDATE orders SET status = ...
  // 2. INSERT into order_status_history
  // 3. Если status = 'shipped': создать заказ в СДЭК (если ещё не создан)
  // 4. TODO: отправить уведомление клиенту (email/sms)
}
```

**Workflow ограничения:**
- new → confirmed, cancelled
- confirmed → assembling, cancelled
- assembling → shipped, cancelled
- shipped → delivered, returned
- delivered → completed, returned
- cancelled/completed/returned — конечные статусы

### 4. Экспорт заказов

`src/features/admin/api/export.ts`:

```typescript
export async function exportOrdersToCSV(filters: OrderFilters) {
  // Сформировать CSV: номер, клиент, телефон, email, статус, сумма, дата, доставка
  // Вернуть Blob для скачивания
}
```

### 5. Страница клиентов (`src/app/admin/customers/page.tsx`)

**Таблица клиентов (агрегация из orders):**
- Имя
- Телефон
- Email
- Количество заказов
- Общая сумма покупок
- Последний заказ (дата)
- Действия: просмотр

**Данные:** GROUP BY customer_phone из orders

**Карточка клиента:**
- Контактные данные
- Список всех заказов
- Общая статистика: количество заказов, сумма, средний чек

### 6. Заявки "Купить в 1 клик"

Отдельная вкладка на странице заказов (type = 'one_click'):
- Таблица: имя, телефон, товар, цена, дата, статус
- Действия: перезвонить (отметить как confirmed), создать полный заказ, отклонить

### 7. Серверные функции

`src/features/admin/api/orders.ts`:

```typescript
export async function getAdminOrders(filters: AdminOrderFilters) {
  // Фильтры: status, type, date_from, date_to, search
  // JOIN: order_items (count, total)
  // Пагинация
}

export async function getOrderById(id: number) {
  // Order + items (JOIN products for images) + status_history + assigned profile
}

export async function updateOrderStatus(orderId: number, data: StatusUpdateData) {}
export async function assignOrder(orderId: number, profileId: string) {}
export async function addManagerComment(orderId: number, comment: string) {}

export async function getCustomers(filters: CustomerFilters) {
  // Агрегация из orders GROUP BY customer_phone
}

export async function getCustomerOrders(phone: string) {
  // Все заказы клиента
}

export async function getNewOrdersCount() {
  // Для badge в sidebar
}
```

## Файлы к созданию

```
src/
  app/admin/
    orders/
      page.tsx                          # Список заказов
      [id]/
        page.tsx                        # Детальная карточка заказа
    customers/
      page.tsx                          # Список клиентов
  features/
    admin/
      api/
        orders.ts                       # CRUD заказов
        customers.ts                    # Клиенты (агрегация)
        export.ts                       # Экспорт CSV
      components/
        OrdersTable.tsx                 # Таблица заказов
        OrderDetail.tsx                 # Детали заказа
        OrderItems.tsx                  # Состав заказа
        OrderStatusStepper.tsx          # Визуальный степпер статусов
        OrderStatusHistory.tsx          # Timeline истории
        OrderStatusChanger.tsx          # Dropdown смены статуса
        CustomerCard.tsx                # Карточка клиента
        CustomersTable.tsx              # Таблица клиентов
        ExportButton.tsx                # Кнопка экспорта
        OrderFilters.tsx                # Фильтры заказов
```

## Критерии готовности

- [ ] Список заказов: табы по статусу, поиск, фильтры, пагинация
- [ ] Детальная карточка заказа: состав, клиент, доставка, оплата
- [ ] Смена статуса: workflow ограничения, запись в историю
- [ ] Timeline истории статусов
- [ ] Степпер статуса (визуальный)
- [ ] Комментарий менеджера
- [ ] Назначение менеджера
- [ ] Заявки "Купить в 1 клик" как отдельный таб
- [ ] Экспорт заказов в CSV
- [ ] Страница клиентов: агрегация, статистика
- [ ] Карточка клиента с историей заказов
- [ ] Badge с количеством новых заказов в sidebar

## Зависимости
- **Зависит от:** 02, 05 (структура заказов), 06 (admin layout)
- **Блокирует:** нет
