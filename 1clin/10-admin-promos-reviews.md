# Задача 10: Админка — Промокоды, Скидки, Отзывы

## Роль агента
Ты — fullstack-разработчик. Твоя задача — реализовать управление промокодами, скидками и отзывами в админ-панели.

## Контекст
Прочитай `CLAUDE.md`, `02-database-schema.md`, `06-admin-core.md`.

## Что нужно сделать

### 1. Промокоды (`src/app/admin/promos/page.tsx`)

**Заголовок:** "Промокоды" + кнопка "Создать промокод"

**Таблица:**
- Код (моноширинный шрифт, копирование по клику)
- Тип (фиксированная / процент)
- Значение (500 руб. или 10%)
- Мин. сумма заказа
- Использований (used_count / max_uses)
- Период действия (от — до)
- Статус (активен / неактивен / истёк)
- Действия: редактировать, деактивировать, удалить

**Фильтры:**
- Статус: все / активные / неактивные / истёкшие

**Диалог создания/редактирования:**
- Код промокода (input + кнопка "Сгенерировать случайный")
- Тип скидки: фиксированная сумма / процент (radio)
- Значение (число)
- Макс. скидка (для процентных, опционально)
- Минимальная сумма заказа (опционально)
- Макс. количество использований (опционально, 0 = безлимит)
- Период действия: дата начала — дата окончания (DatePicker)
- Активен (switch)
- Валидация:
  - Процент: 1-100
  - Код: уникальность (проверка при вводе)
  - Дата окончания > дата начала

**Генерация случайного кода:**
```typescript
function generatePromoCode(length = 8): string {
  const chars = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"; // без похожих символов
  return Array.from({ length }, () => chars[Math.floor(Math.random() * chars.length)]).join("");
}
```

### 2. Отзывы (`src/app/admin/reviews/page.tsx`)

**Заголовок:** "Отзывы" + badge с количеством на модерации

**Табы:**
- На модерации (pending) — badge
- Одобренные (approved)
- Отклонённые (rejected)

**Таблица/Карточки:**
- Рейтинг (звёзды)
- Автор (имя)
- Товар (название + фото, ссылка)
- Текст отзыва (обрезанный)
- Плюсы / Минусы
- Фото отзыва (thumbnails)
- Дата
- Действия: одобрить, отклонить, ответить, удалить

**Детальный просмотр отзыва (Dialog):**
- Полный текст
- Фото в увеличенном виде
- Рейтинг
- Плюсы / Минусы
- Информация о товаре (ссылка)
- Информация о заказе (если привязан)
- **Ответ администратора:** textarea для admin_reply
- Кнопки: одобрить, отклонить, удалить

**Модерация:**
- Одобрить → status = 'approved' → отзыв виден на витрине
- Отклонить → status = 'rejected' → комментарий причины (опционально)
- Ответ админа → admin_reply + admin_reply_at → виден на витрине под отзывом

**Быстрая модерация:**
- Кнопки одобрить/отклонить прямо в таблице (без открытия Dialog)
- Массовое одобрение (чекбоксы + кнопка)

### 3. Статистика отзывов

На странице отзывов сверху (перед таблицей):
- Общее количество отзывов
- Средний рейтинг (по всем товарам)
- Распределение по рейтингу (1★ — N, 2★ — N, ..., 5★ — N) — мини-бар чарт
- На модерации (число)

### 4. Серверные функции

`src/features/admin/api/promos.ts`:

```typescript
export async function getPromoCodes(filters: PromoFilters) {
  // Фильтр по статусу
  // Вычисление "истёк": valid_to < now()
  // Пагинация
}

export async function createPromoCode(data: PromoFormData) {
  // Проверка уникальности кода
  // INSERT
}

export async function updatePromoCode(id: number, data: PromoFormData) {}

export async function deletePromoCode(id: number) {}

export async function checkCodeUniqueness(code: string): Promise<boolean> {
  // Для real-time проверки при вводе
}
```

`src/features/admin/api/reviews.ts`:

```typescript
export async function getAdminReviews(filters: ReviewFilters) {
  // Фильтр по статусу
  // JOIN products (name, image)
  // Пагинация
}

export async function approveReview(id: number) {
  // UPDATE status = 'approved'
}

export async function rejectReview(id: number, reason?: string) {
  // UPDATE status = 'rejected'
}

export async function bulkApprove(ids: number[]) {}

export async function replyToReview(id: number, reply: string) {
  // UPDATE admin_reply, admin_reply_at = now()
}

export async function deleteReview(id: number) {}

export async function getReviewsStats() {
  // COUNT по статусам
  // AVG rating
  // Распределение по рейтингу
}

export async function getPendingReviewsCount() {
  // Для badge в sidebar
}
```

## Файлы к созданию

```
src/
  app/admin/
    promos/
      page.tsx                          # Список промокодов
    reviews/
      page.tsx                          # Список отзывов
  features/
    admin/
      api/
        promos.ts                       # CRUD промокодов
        reviews.ts                      # Модерация отзывов
      components/
        PromoDialog.tsx                 # Диалог промокода
        PromoTable.tsx                  # Таблица промокодов
        PromoCodeGenerator.tsx          # Генератор кода
        ReviewCard.tsx                  # Карточка отзыва
        ReviewDetailDialog.tsx          # Детальный просмотр
        ReviewReplyForm.tsx             # Форма ответа
        ReviewsStats.tsx                # Статистика отзывов
        ReviewsTable.tsx                # Таблица/список отзывов
        RatingDistribution.tsx          # Распределение рейтинга (бар чарт)
```

## Критерии готовности

- [ ] Промокоды: таблица с фильтрами
- [ ] Промокоды: создание (фиксированная/процент, период, лимиты)
- [ ] Промокоды: генерация случайного кода
- [ ] Промокоды: проверка уникальности при вводе
- [ ] Промокоды: валидация (процент 1-100, дата окончания > начала)
- [ ] Отзывы: табы (модерация / одобренные / отклонённые)
- [ ] Отзывы: быстрая модерация (одобрить/отклонить из таблицы)
- [ ] Отзывы: массовое одобрение
- [ ] Отзывы: детальный просмотр с фото
- [ ] Отзывы: ответ администратора
- [ ] Отзывы: статистика и распределение рейтинга
- [ ] Badge с количеством pending в sidebar
- [ ] Все формы с валидацией (Zod)

## Зависимости
- **Зависит от:** 01, 02, 06 (admin layout)
- **Блокирует:** нет
