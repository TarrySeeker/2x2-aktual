# Задача 06: Ядро админ-панели — Layout, Auth, Роли, Дашборд

## Роль агента
Ты — fullstack-разработчик. Твоя задача — создать основу админ-панели: авторизацию, систему ролей, layout и дашборд.

## Контекст
Прочитай `CLAUDE.md`, `01-design-system.md`, `02-database-schema.md`.

**Дизайн админки:** Glassmorphism стиль (как MaketRewiew2). Тёмный фон, полупрозрачные карточки, backdrop-blur, glow-свечения. Анимации через Framer Motion.

## Что нужно сделать

### 1. Middleware (`src/middleware.ts`)

```typescript
import { createServerClient } from "@supabase/ssr";
import { NextResponse, type NextRequest } from "next/server";

export async function middleware(request: NextRequest) {
  const { pathname } = request.nextUrl;

  // Защита admin-роутов (кроме login)
  if (pathname.startsWith("/admin") && !pathname.startsWith("/admin/login")) {
    // Проверить Supabase auth
    // Если нет сессии → redirect на /admin/login
    // Проверить роль пользователя в profiles
    // content-менеджер: доступ только к /admin/blog, /admin/content
    // Если нет доступа → redirect на /admin/dashboard с toast
  }

  // Обработка SEO-редиректов (из таблицы redirects)
  // ...

  return NextResponse.next();
}

export const config = {
  matcher: ["/admin/:path*"],
};
```

### 2. Страница входа (`src/app/admin/login/page.tsx`)

- Отдельный layout (без Header/Footer магазина)
- По центру экрана: GlassCard
- Логотип магазина
- Форма: email + пароль
- React Hook Form + Zod
- Supabase Auth: `signInWithPassword`
- При успехе: redirect на /admin/dashboard
- При ошибке: toast "Неверный email или пароль"
- Анимация: scaleIn при загрузке

### 3. Admin Layout (`src/app/admin/layout.tsx`)

**Sidebar (левая панель, 280px):**
- Логотип магазина (маленький)
- Навигация с иконками (Lucide):
  - Дашборд (LayoutDashboard)
  - Заказы (ShoppingCart) + badge с количеством новых
  - Товары (Package)
  - Категории (FolderTree)
  - Клиенты (Users)
  - Отзывы (MessageSquare) + badge с pending
  - Промокоды (Ticket)
  - Блог (FileText)
  - Контент (Paintbrush)
  - SEO (Search)
  - Настройки (Settings)
- Активный пункт: layoutId анимация (Framer Motion spring)
- Иконка профиля + имя + роль внизу sidebar
- Кнопка "Выйти"
- ThemeToggle

**Фильтрация по ролям:**
- owner/manager: видят всё
- content: видят только Блог и Контент

**Mobile:**
- Sidebar скрыт, открывается через Sheet (burger)
- Top bar: burger + название текущей страницы + profile dropdown

**Основная область:**
- Полная ширина минус sidebar
- Padding
- Breadcrumbs для админки

### 4. Дашборд (`src/app/admin/dashboard/page.tsx`)

**Bento Grid макет:**

**Ряд 1 — Ключевые метрики (4 карточки):**
- Выручка сегодня (сумма total из orders WHERE paid_at >= today)
- Заказы сегодня (count orders WHERE created_at >= today)
- Средний чек (avg total)
- Новые заказы (count WHERE status = 'new')

Каждая: GlassCard, иконка, значение (крупно), сравнение с вчерашним днём (↑ зелёный / ↓ красный)

**Ряд 2:**
- **График выручки** (Recharts LineChart) — за последние 30 дней
  - Ось X: дни
  - Ось Y: выручка
  - Tooltip при наведении
  - Переключатель: 7д / 30д / 90д

- **Последние заказы** (таблица, 5 записей)
  - Номер, клиент, статус (badge с цветом), сумма, дата
  - Ссылка "Все заказы"

**Ряд 3:**
- **Топ товаров** (список, 5 записей)
  - Фото, название, продано штук, выручка
  - Данные из order_items GROUP BY product_id

- **Товары на исходе** (список)
  - Товары WHERE stock < 5 AND status = 'active'
  - Фото, название, остаток (красный badge)

**Ряд 4:**
- **Последние отзывы** (на модерации)
  - reviews WHERE status = 'pending', LIMIT 5
  - Кнопки: одобрить / отклонить прямо с дашборда

### 5. Серверные функции дашборда

`src/features/admin/api/dashboard.ts`:

```typescript
export async function getDashboardStats() {
  // Параллельные запросы:
  // - Выручка сегодня + вчера
  // - Заказы сегодня + вчера
  // - Средний чек
  // - Новые заказы (count)
}

export async function getRevenueChart(days: number) {
  // Группировка orders по дням, SUM(total)
  // WHERE payment_status = 'paid' AND paid_at >= now() - interval
}

export async function getLatestOrders(limit: number) {
  // orders ORDER BY created_at DESC, LIMIT
}

export async function getTopProducts(limit: number) {
  // order_items JOIN products, GROUP BY, SUM, ORDER BY revenue DESC
}

export async function getLowStockProducts() {
  // products WHERE stock < 5 AND status = 'active'
}

export async function getPendingReviews(limit: number) {
  // reviews WHERE status = 'pending', LIMIT
}
```

### 6. Управление профилями (только owner)

`src/app/admin/settings/users/page.tsx`:

- Таблица пользователей: имя, email, роль, статус, дата создания
- Добавление пользователя: email + роль → Supabase Auth invite
- Изменение роли
- Деактивация пользователя (is_active = false)
- Owner не может быть деактивирован

### 7. Компоненты админки

`src/features/admin/components/`:

- `AdminBreadcrumbs.tsx` — хлебные крошки для админки
- `StatCard.tsx` — карточка метрики (glassmorphism)
- `StatusBadge.tsx` — badge статуса заказа с цветом
- `AdminTable.tsx` — обёртка над TanStack Table для админки (сортировка, фильтры, пагинация)
- `AdminSearch.tsx` — строка поиска для таблиц
- `ConfirmDialog.tsx` — диалог подтверждения действий (удаление и т.д.)
- `AdminPageHeader.tsx` — заголовок страницы + кнопки действий

## Файлы к созданию

```
src/
  middleware.ts                         # Auth middleware
  app/admin/
    layout.tsx                          # Admin layout (sidebar)
    login/
      page.tsx                          # Страница входа
    dashboard/
      page.tsx                          # Дашборд
    settings/
      users/
        page.tsx                        # Управление пользователями
  features/
    auth/
      api.ts                            # signIn, signOut, getSession, getProfile
      components/
        LoginForm.tsx                   # Форма входа
    admin/
      api/
        dashboard.ts                    # Функции дашборда
      components/
        AdminSidebar.tsx                # Боковая панель
        AdminMobileNav.tsx              # Мобильная навигация
        AdminBreadcrumbs.tsx            # Хлебные крошки
        StatCard.tsx                    # Карточка метрики
        StatusBadge.tsx                 # Badge статуса
        AdminTable.tsx                  # Таблица с TanStack Table
        AdminSearch.tsx                 # Поиск
        ConfirmDialog.tsx               # Диалог подтверждения
        AdminPageHeader.tsx             # Заголовок страницы
        RevenueChart.tsx                # График выручки
        LatestOrdersTable.tsx           # Последние заказы
        TopProductsList.tsx             # Топ товаров
        LowStockList.tsx                # Товары на исходе
        PendingReviewsList.tsx          # Отзывы на модерации
```

## Критерии готовности

- [ ] Middleware: защита /admin/* роутов, проверка auth + роли
- [ ] Страница входа: email/пароль, Supabase Auth
- [ ] Admin layout: sidebar с навигацией, профиль, mobile sheet
- [ ] Sidebar: фильтрация пунктов по роли
- [ ] Активный пункт: layoutId анимация
- [ ] Дашборд: 4 метрики, график выручки, последние заказы, топ товаров, low stock, pending reviews
- [ ] StatCard: glassmorphism стиль, сравнение с предыдущим днём
- [ ] RevenueChart: Recharts, переключатель периода
- [ ] AdminTable: сортировка, фильтры, пагинация
- [ ] Управление пользователями: CRUD, роли
- [ ] Тёмная/светлая тема работает в админке
- [ ] Адаптивность: мобильная версия админки

## Зависимости
- **Зависит от:** 01, 02
- **Блокирует:** 07, 08, 09, 10
