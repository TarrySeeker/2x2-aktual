# Отчёт о передаче работ

**От агента:** `database-architect`
**Кому:** `frontend-developer` (для замены fallback-импортов `blogStarters` на запросы к БД)
**Дата:** 2026-04-24
**Этап проекта:** `seed/blog` — перенос стартового контента блога в БД

---

## 1. Что сделано

- Прочитал `content/blog-starters.ts` — 6 стартовых статей со структурой `{ slug, title, excerpt, categorySlug, seoTitle, seoDescription, seoKeywords, readTimeMin, coverUrl, content }`.
- Сверил со схемой `blog_posts` из `db/migrations/002_schema.sql` — структура совпала по основным полям, маппинг описан ниже.
- Изучил уже существующую миграцию `db/migrations/014_blog_post_6.sql` (от content-manager) — она вставляет 6-ю статью «Оперативная печать или офсет» и категорию `poligrafiya`. Не трогал её.
- Создал новую миграцию `db/migrations/015_blog_starters_seed.sql` со вставкой остальных 5 статей и двух недостающих категорий (`naruzhnaya-reklama`, `cases`).
- Все INSERT идемпотентны (`ON CONFLICT (slug) DO NOTHING`), миграция обёрнута в `BEGIN`/`COMMIT`.
- Запустил `pnpm typecheck` — чисто (миграция SQL ничего не ломает).
- Сгрепал все места импорта `blogStarters` — список в разделе 4.

## 2. Артефакты (созданные/изменённые файлы)

| Файл | Что в нём |
|------|-----------|
| `db/migrations/015_blog_starters_seed.sql` | **Новый.** 2 категории (`naruzhnaya-reklama`, `cases`) + 5 статей, идемпотентно через `ON CONFLICT (slug) DO NOTHING`. |

Изменений в существующих файлах нет (по требованию задачи: `content/blog-starters.ts` не удалял, `sitemap.ts`, `lib/data/blog.ts` не трогал, схему `blog_posts` не менял).

## 3. Ключевые решения

- **Решение:** Создал отдельную миграцию `015`, а не расширял `014`.
  **Почему:** `014_blog_post_6.sql` уже принят/прошёл ревью content-manager как самостоятельная единица «6-я статья». Объединять означало бы переписать чужой коммит и потерять историю. Семантически 015 = «5 оригинальных стартовых статей», 014 = «новая 6-я» — это согласуется с тем, что 014 был добавлен сегодня позже, чем планировался seed остальных.

- **Решение:** Категории создаю в той же миграции 015 (а не отдельной).
  **Почему:** `blog_categories` в seed.sql пока вообще пуст; миграция 014 завела `poligrafiya`, и логично, что 015 заводит две оставшиеся (`naruzhnaya-reklama`, `cases`). FK `category_id` в `blog_posts` — `ON DELETE SET NULL`, так что даже без категории статья останется консистентной, но семантически правильно — иметь все три.

- **Решение:** `published_at = NOW()` для всех 5 статей, `status = 'published'`.
  **Почему:** В `BlogStarter` нет поля даты публикации. Требование задачи: «published = true для всех». Решил не выдумывать «исторические» даты и проставить дату миграции — на проде и dev совпадёт с моментом первого применения.

- **Решение:** Хранить markdown-контент через `E'...\n...'` (escape-string).
  **Почему:** Исходный TS использует конкатенацию строк с `\n`. Самый безопасный вариант для SQL — escape-string с явными `\n`, без проблем с экранированием апострофов в кириллице (в текстах их нет) и без многострочных литералов, которые рискуют поломаться от перевода строк CRLF/LF в Windows-окружении (см. `git config core.autocrlf`).

- **Решение:** `tags` заполнил вручную из ключевых слов (`seoKeywords`) — в `BlogStarter` нет поля `tags`, но в БД оно есть (`TEXT[] NOT NULL DEFAULT '{}'`).
  **Почему:** GIN-индекс на `tags` уже создан, лучше дать осмысленные значения сразу, чтобы фронтенд мог показывать теги/связанные статьи без миграции данных потом.

- **Решение:** `author_name = 'Команда 2х2'` (как и в 014).
  **Почему:** Согласованность с уже существующей миграцией. `author_id` оставил NULL — нет привязки к users.

- **Решение:** `cover_image_url` берётся 1-в-1 из `coverUrl` в TS (Unsplash-плейсхолдеры).
  **Почему:** Реальные фото клиента не предоставлены — задача миграции лишь перенести данные as-is, замену плейсхолдеров отдельно сделает content-manager после получения фото от клиента.

## 4. Проблемы и риски

- ⚠️ **Двойной источник истины пока сохраняется.** `content/blog-starters.ts` остаётся в кодовой базе и активно импортируется. После применения миграции в проде надо переключить frontend на запросы к БД (см. список ниже) и удалить файл — но это явно следующая задача frontend-developer'а.

- ⚠️ **Если `lib/data/blog.ts` уже умеет читать из БД и используется в `/blog`** — могут возникнуть дубликаты (статьи покажутся дважды: из БД и из starters). Стоит проверить, как `app/blog/page.tsx` сейчас рендерит — там видно прямой импорт `blogStarters`, значит, фронт ещё на fallback-режиме, конфликта нет.

- ⚠️ **`published_at = NOW()` означает, что после применения миграции «дата публикации» = дата миграции.** Если важна корректная хронология (например, для sitemap `lastmod`), content-manager может позже UPDATE'нуть даты на ретроспективные.

- ⚠️ Проверка реальной вставки в Postgres локально не делалась — нет локального инстанса БД (по `MEMORY.md` и инструкции «не применять миграцию на прод»). Синтаксис SQL валидирован визуально на основе схемы из `002_schema.sql`. Если найдётся ошибка при применении в стейджинге — поправлю в новой подзадаче.

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

Ничего блокирующего. Опционально:

- [ ] (потом, не сейчас) Подтвердить, можно ли удалить `content/blog-starters.ts` после релиза БД-версии блога.
- [ ] (потом) Прислать реальные фото обложек статей — заменить Unsplash-плейсхолдеры в `cover_image_url`.

## 6. Задачи для следующего агента

**Для devops-engineer / при следующем деплое:**

1. Применить миграцию: `psql $DATABASE_URL -f db/migrations/015_blog_starters_seed.sql` (или через `db/init/00_apply_migrations.sh` — он подхватит все `*.sql` в папке).
2. Проверить количество:
   ```sql
   SELECT count(*) FROM blog_posts WHERE status = 'published';  -- ожидается 6
   SELECT slug, title FROM blog_posts ORDER BY published_at DESC;
   SELECT slug, name FROM blog_categories ORDER BY sort_order;  -- ожидается минимум 3
   ```
3. Убедиться что `search_vector` заполнился автоматически (через триггер `tr_blog_search`):
   ```sql
   SELECT slug, length(search_vector::text) > 0 AS has_search FROM blog_posts;
   ```

**Для frontend-developer (отдельная подзадача, после применения миграции):**

1. Переписать `app/blog/page.tsx` и `app/blog/[slug]/page.tsx` на чтение из `lib/data/blog.ts` (которое уже бьёт в БД) вместо прямого импорта `blogStarters`.
2. Заменить импорт в `app/sitemap.ts` (там сейчас fallback на `blogStarters`) — оставить fallback на случай пустой БД, но приоритет дать БД.
3. Поправить `app/blog/[slug]/opengraph-image.tsx` — тоже импортирует `blogStarters`.
4. После того как все 4 файла переключены — можно удалить:
   - `content/blog-starters.ts`
   - запись `export * from './blog-starters'` из `content/index.ts`
   - комментарий-упоминание в `components/blog/SimpleMarkdown.tsx` (опционально).

## 7. Контекст для следующего агента

Что обязательно прочитать перед стартом:

- `CLAUDE.md` — общий брифинг
- `db/migrations/002_schema.sql` строки 573–614 — схема `blog_categories` и `blog_posts`
- `db/migrations/003_triggers_and_functions.sql` строки 184–201 — триггер автогенерации `search_vector`
- `db/migrations/014_blog_post_6.sql` — пример вставки 6-й статьи (стилевой образец)
- `db/migrations/015_blog_starters_seed.sql` — этот новый файл
- Этот отчёт (`agents/handoffs/blog-posts-seed-2026-04-24-from-database-architect.md`)

## 8. Как продолжить (инструкция для пользователя)

> Открой новый диалог Claude Code и напиши:
> «Прочитай `agents/frontend-developer.md` и `agents/handoffs/blog-posts-seed-2026-04-24-from-database-architect.md`. Переключи блог (`/blog`, `/blog/[slug]`, sitemap, opengraph-image) с fallback-импорта `blogStarters` на запросы к БД через существующий `lib/data/blog.ts`. После переключения можно удалить `content/blog-starters.ts`.»

---

## Приложение A. Маппинг `BlogStarter` → `blog_posts`

| TS-поле               | SQL-колонка             | Примечание                                       |
|-----------------------|-------------------------|--------------------------------------------------|
| `slug`                | `slug`                  | UNIQUE, ключ конфликта                           |
| `title`               | `title`                 | NOT NULL                                          |
| `excerpt`             | `excerpt`               |                                                  |
| `content`             | `content`               | markdown, NOT NULL                                |
| `coverUrl`            | `cover_image_url`       |                                                  |
| `categorySlug`        | `category_id` (FK)      | через `(SELECT id FROM blog_categories WHERE slug = ?)` |
| `seoTitle`            | `seo_title`             |                                                  |
| `seoDescription`      | `seo_description`       |                                                  |
| `seoKeywords`         | `seo_keywords`          |                                                  |
| `readTimeMin`         | `reading_time`          | INT                                               |
| (нет в TS) `published_at` | `published_at`      | = `NOW()` при миграции                            |
| (нет в TS) `status`   | `status`                | = `'published'` (enum `post_status`)              |
| (нет в TS) `author_name` | `author_name`        | = `'Команда 2х2'`                                 |
| (нет в TS) `tags`     | `tags`                  | TEXT[], собрано из контекста статьи               |

Колонки, которые заполняются автоматически: `id` (BIGSERIAL), `created_at`, `updated_at` (DEFAULT now() + триггер `set_updated_at`), `search_vector` (триггер `tr_blog_search`), `views_count` (DEFAULT 0).

---

## Приложение B. Структура `blog_posts` (для frontend-developer)

```sql
CREATE TABLE blog_posts (
  id BIGSERIAL PRIMARY KEY,
  category_id BIGINT REFERENCES blog_categories(id) ON DELETE SET NULL,
  title TEXT NOT NULL,
  slug TEXT NOT NULL UNIQUE,
  excerpt TEXT,
  content TEXT NOT NULL,
  cover_image_url TEXT,
  author_id TEXT,                -- FK на users(id)
  author_name TEXT,
  status post_status NOT NULL DEFAULT 'draft',  -- 'draft' | 'published' | 'archived'
  published_at TIMESTAMPTZ,
  seo_title TEXT,
  seo_description TEXT,
  seo_keywords TEXT,
  reading_time INT,
  views_count INT NOT NULL DEFAULT 0,
  tags TEXT[] NOT NULL DEFAULT '{}',
  search_vector tsvector,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
```

Индексы: `slug`, `status`, `published_at DESC`, `category_id`, GIN на `search_vector`, GIN на `tags`.

```sql
CREATE TABLE blog_categories (
  id BIGSERIAL PRIMARY KEY,
  name TEXT NOT NULL,
  slug TEXT NOT NULL UNIQUE,
  description TEXT,
  sort_order INT NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
```

---

## Приложение C. Места импорта `blogStarters` (по grep)

```
content/index.ts:13                          export * from './blog-starters'
content/blog-starters.ts:25                  export const blogStarters
app/sitemap.ts:7                             import { blogStarters }
app/sitemap.ts:121,145                       fallback-цикл по blogStarters
app/blog/page.tsx:8,41,79                    список и Schema.org
app/blog/[slug]/page.tsx:14,21,25,86         страница статьи + related
app/blog/[slug]/opengraph-image.tsx:2,17     OG-картинка
components/blog/SimpleMarkdown.tsx:5         комментарий (нет фактического импорта)
```

Всего: **4 продакшн-файла** + 1 re-export + 1 комментарий.

---

## Приложение D. Команды для применения и проверки

```bash
# Применить миграцию
psql "$DATABASE_URL" -f db/migrations/015_blog_starters_seed.sql

# Или применить все миграции с нуля
bash db/init/00_apply_migrations.sh

# Проверка
psql "$DATABASE_URL" -c "SELECT count(*) AS published_posts FROM blog_posts WHERE status='published';"
# ожидается: 6

psql "$DATABASE_URL" -c "SELECT slug, name, sort_order FROM blog_categories ORDER BY sort_order;"
# ожидается минимум 3 строки: naruzhnaya-reklama (10), poligrafiya (20), cases (30)

psql "$DATABASE_URL" -c "SELECT slug, status, length(search_vector::text) > 0 AS has_search FROM blog_posts ORDER BY slug;"
# ожидается has_search = true для всех 6 строк

# Идемпотентность (повторный запуск не должен дублировать)
psql "$DATABASE_URL" -f db/migrations/015_blog_starters_seed.sql
psql "$DATABASE_URL" -c "SELECT count(*) FROM blog_posts;"  # всё ещё 6
```
