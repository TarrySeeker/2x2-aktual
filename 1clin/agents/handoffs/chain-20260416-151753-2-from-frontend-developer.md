# Handoff: frontend-developer → tester
**Chain:** chain-20260416-151753  
**Step:** 2 of 4  
**Timestamp:** 2026-04-16T16:30:00  
**Status:** DONE  
**Typecheck:** 0 errors (pnpm typecheck clean)

---

## Что сделано

### Этап 08 — Заказы и клиенты (UI)

| Файл | Описание |
|------|----------|
| `features/admin/components/OrderStatusStepper.tsx` | Визуальный горизонтальный stepper статусов заказа (7 шагов + terminal badges для cancelled/returned) |
| `features/admin/components/OrdersPageClient.tsx` | Список заказов: STATUS_TABS (9 вкладок вкл. one_click), AdminSearch, фильтры по дате/оплате, TanStack Table (order_number, тип, клиент, статус, оплата, сумма, доставка, дата, действие), CSV-экспорт через Blob |
| `app/admin/orders/page.tsx` | Серверная страница, fetchOrdersAction через prop |
| `features/admin/components/OrderDetailClient.tsx` | 2-колоночный layout: items table, клиент (phone/email links), доставка (CDEK tracking), оплата / stepper, кнопки смены статуса (VALID_TRANSITIONS), timeline истории, комментарий менеджера, назначение менеджера |
| `app/admin/orders/[id]/page.tsx` | Серверная страница с getOrderById + getManagers (inline query) |
| `features/admin/actions/orders.ts` | Добавлен fetchOrdersAction |
| `features/admin/actions/customers.ts` | Новый: fetchCustomersAction, fetchCustomerOrdersAction |
| `features/admin/components/CustomersPageClient.tsx` | TanStack Table, поиск, AnimatePresence sheet с инфо + список заказов клиента |
| `app/admin/customers/page.tsx` | Обёртка |

### Этап 09 — Блог, CMS, SEO, Настройки (UI)

| Файл | Описание |
|------|----------|
| `features/admin/components/BlogPageClient.tsx` | Список постов: status tabs, TanStack Table, action menu, delete confirm |
| `app/admin/blog/page.tsx` | Обёртка |
| `features/admin/components/BlogPostEditor.tsx` | Полный редактор: title, auto-slug (транслитерация), cover image upload (bucket='blog'), excerpt, RichTextEditor, sidebar: status, category, SEO fields + SerpPreview |
| `app/admin/blog/new/page.tsx` | BlogPostEditor post=null |
| `app/admin/blog/[id]/page.tsx` | Серверная, загрузка по ID |
| `features/admin/components/BlogCategoriesClient.tsx` | DndContext с SortableContext, Dialog для CRUD, auto-slug |
| `app/admin/blog/categories/page.tsx` | Обёртка |
| `features/admin/actions/blog.ts` | Добавлены fetchBlogPostsAction, fetchBlogCategoriesAction |
| `features/admin/components/BannersPageClient.tsx` | Sortable banner list (drag-and-drop), Dialog с image upload, position select (hero/promo), is_active |
| `app/admin/content/banners/page.tsx` | Серверная с getBanners |
| `features/admin/components/PagesPageClient.tsx` | Список статических страниц, Dialog с RichTextEditor, SEO fields, is_active/show_in_footer |
| `app/admin/content/pages/page.tsx` | Серверная с getPages |
| `app/admin/content/page.tsx` | Redirect → /admin/content/banners |
| `features/admin/components/MenuPageClient.tsx` | Два раздела (header/footer), DndContext sortable, Dialog CRUD с title/url/is_active/open_in_new_tab |
| `app/admin/content/menu/page.tsx` | Серверная, header + footer items |
| `features/admin/components/SeoPageClient.tsx` | 3 вкладки: мета-теги (sub-tabs по типам), шаблоны (переменные), редиректы (CRUD Dialog), TanStack Tables |
| `app/admin/seo/page.tsx` | Серверная, 4 типа + redirects + templates параллельно |
| `features/admin/components/SettingsPageClient.tsx` | 5 вкладок (general/legal/branding/delivery/promo), отдельные react-hook-form + zodResolver, upload logo/favicon, promo-bar preview |
| `app/admin/settings/page.tsx` | Серверная с getSettings |

### Sidebar badge

| Файл | Описание |
|------|----------|
| `features/admin/components/AdminSidebar.tsx` | Добавлен `newOrdersCount` prop, badges map, оранжевый бэйдж рядом с "Заказы" |
| `app/admin/layout.tsx` | Вызов getNewOrdersCount(), передача в AdminSidebar |

---

## Ключевые решения

1. **VALID_TRANSITIONS дублирован** в OrderDetailClient.tsx (серверный модуль orders.ts — server-only, нельзя импортировать в client component)
2. **zodResolver `as any`** — известная проблема совместимости типов @hookform/resolvers + react-hook-form strict mode. Zod-валидация работает корректно в runtime
3. **DeliveryAddress** рендерится как составная строка (postal_code, city, street, д., кв.)
4. **CSV-экспорт** через server action → Blob → download (без прямого fetch)
5. **Managers query** в `app/admin/orders/[id]/page.tsx` — inline Supabase query для списка менеджеров (owner/manager)

---

## Что проверить (для tester)

### Заказы
- [ ] Список заказов загружается, табы статусов фильтруют
- [ ] Поиск по номеру/имени работает
- [ ] Фильтры по дате и оплате работают
- [ ] CSV-экспорт скачивает файл
- [ ] Переход на детальную страницу заказа
- [ ] OrderStatusStepper отображает текущий шаг
- [ ] Кнопки смены статуса: только разрешённые переходы видны
- [ ] Подтверждение при отмене заказа (ConfirmDialog)
- [ ] Комментарий менеджера сохраняется
- [ ] Назначение менеджера работает
- [ ] Sidebar badge показывает количество новых заказов

### Клиенты
- [ ] Список клиентов загружается, поиск работает
- [ ] Sheet с деталями клиента открывается
- [ ] История заказов клиента отображается

### Блог
- [ ] Список постов с табами статусов
- [ ] Создание нового поста (все поля + RichTextEditor + cover image)
- [ ] Auto-slug при вводе заголовка
- [ ] Редактирование существующего поста
- [ ] Удаление поста
- [ ] Категории: CRUD + drag-and-drop сортировка

### Контент
- [ ] Баннеры: drag-and-drop сортировка, CRUD диалог, upload изображения
- [ ] Статические страницы: CRUD с RichTextEditor
- [ ] Меню: header/footer разделы, drag-and-drop, CRUD

### SEO
- [ ] Мета-теги: sub-tabs по типам, inline-редактирование
- [ ] Шаблоны SEO: сохранение
- [ ] Редиректы: CRUD диалог, тип 301/302

### Настройки
- [ ] 5 вкладок переключаются
- [ ] Каждая форма сохраняет данные
- [ ] Upload логотипа/favicon
- [ ] Promo-bar preview отображается

---

## Известные ограничения

1. **VALID_TRANSITIONS** — дублирован в клиентском компоненте, при изменении серверного — синхронизировать вручную
2. **Banners** — после мутации используется `window.location.reload()` для обновления данных
3. **Blog categories** — аналогично reload после мутации
4. **Lucide icons** — не поддерживают `title` prop, используем `<span aria-label="...">` обёртку
