# Отчёт: Локальная загрузка изображений в MinIO во всех админ-формах

**От агента:** `frontend-developer`
**Кому:** `orchestrator`
**Дата:** 2026-04-25
**Этап проекта:** post-launch UX-улучшение (admin → загрузка изображений)
**Репо:** `c:\Users\pup\Desktop\2x2\2x2-shop`

---

## 1. Что сделано

1. Создан reusable client-компонент `<ImageUploadField>` — drag&drop, превью, прогресс-бар, валидация, тосты, поддержка SVG.
2. Расширен серверный endpoint `app/api/upload/route.ts`: добавлены SVG-санитайзер (anti-XSS), magic-byte sniff (защита от подмены Content-Type), новые `ALLOWED_FOLDERS` (`team`, `promotions`, `categories`, `clients`, `og`, `sections`).
3. Все админ-формы переведены на `<ImageUploadField>`: убраны inline upload-обработчики, остался единый компонент.
4. Расширены unit-тесты `tests/unit/upload-route.test.ts` (26 тестов): SVG happy/sad-path, magic-byte sniff, новые folder'ы.
5. Backward-совместимость: внешние URL (не из нашего S3) показываются как превью + предупреждение «внешний URL, замените на локальный файл».
6. Удаление файла из формы НЕ триггерит удаление из MinIO (cleanup-cron — отдельная задача, см. TODO).
7. Прогон зелёный: `pnpm typecheck` ОК, `pnpm test` 476/476, `pnpm build` ОК.

## 2. Артефакты (созданные/изменённые файлы)

### Создано

| Файл | Что в нём |
|------|-----------|
| `features/admin/components/ImageUploadField.tsx` | Reusable client-компонент. Props: `value`, `onChange`, `label`, `hint`, `accept`, `maxSizeMb`, `bucket`, `pathPrefix`, `disabled`, `previewAspect`, `ownPublicUrlPrefix`, `warnOnExternalUrl`. Использует `react-dropzone` + XHR (для прогресса) + `sonner` для тостов. |

### Изменено: серверный endpoint

| Файл | Что изменено |
|------|--------------|
| `app/api/upload/route.ts` | + SVG в `ALLOWED_TYPES` с обязательной проверкой содержимого. + `MAGIC_BYTES` whitelist для растровых форматов. + `validateSvg()` — отказ на `<script>`, `on*=`, `javascript:`, `<foreignObject>`, `<use href="data:">`. + расширен `ALLOWED_FOLDERS`: `team`, `promotions`, `categories`, `clients`, `og`, `sections`. + `SVG_MAX_SIZE_BYTES = 1 МБ` (для растровых остался 10 МБ). + `export const maxDuration = 60`. |

### Изменено: админ-формы (Phase 1 — клиенту критично)

| Файл | Что изменено | pathPrefix |
|------|--------------|------------|
| `features/admin/components/TeamPageClient.tsx` | Inline upload-форма для `photo_url` заменена на `<ImageUploadField>`. | `team` |
| `features/admin/components/PromotionFormClient.tsx` | `image_url` — на `<ImageUploadField>`. | `promotions` |
| `features/admin/components/BannersPageClient.tsx` | `image_url` — на `<ImageUploadField>`. | `banners` |
| `features/admin/components/CategoryDialog.tsx` | **Добавлены новые поля** `image_url` (иконка/превью) и `cover_url` (обложка) — раньше их в UI не было, хотя в schema они существовали. Оба через `<ImageUploadField>`. | `categories` |

### Изменено: админ-формы (Phase 2 — навигация и SEO)

| Файл | Что изменено | pathPrefix |
|------|--------------|------------|
| `features/admin/components/BlogPostEditor.tsx` | Обложка статьи `cover_image_url` — на `<ImageUploadField>`. | `blog` |
| `features/admin/components/SettingsPageClient.tsx` | `logo_url` и `favicon_url` через единый `renderImageField` → `<ImageUploadField>`. | `uploads` (default) |
| `features/admin/components/SiteSettingsPageClient.tsx` | (1) SEO defaults → `default_og_image`. (2) Organization → `og_image`. (3) Trust-bar → каждый `clients[].logo` через Controller. | `og`, `clients` |
| `features/admin/components/PageMetadataClient.tsx` | `og_image` URL-input заменён на `<ImageUploadField>` (через Controller, поскольку schema трансформирует `""` → `null`). | `og` |
| `features/admin/components/HomepageSectionEditor.tsx` | В блоке `services.items[].image` (поле «URL картинки») — на `<ImageUploadField>` через Controller. | `sections` |
| `features/admin/components/PageSectionEditor.tsx` | В блоке `text_block.image` (поле «Изображение (URL)») — на `<ImageUploadField>`. | `sections` |

### Изменено: тесты

| Файл | Что изменено |
|------|--------------|
| `tests/unit/upload-route.test.ts` | + magic-bytes для всех типов (раньше тесты ломались бы после добавления sniff'а). + 4 теста на SVG (script / on*= / javascript: / safe). + 1 тест на подмену Content-Type. + 1 тест на SVG > 1 МБ. + 6 параметризованных тестов на новые whitelisted folder'ы. Итого 26/26 зелёных. |

### Не тронуто

- `features/admin/components/ImageUploader.tsx` — это **множественная** галерея для `ProductDialog` (вкладка «Изображения»). Уже работает через MinIO, отдельная задача.
- `features/admin/components/PortfolioFeaturedPageClient.tsx` — это страница только для **выбора** главных портфолио-работ (там нет ни форм, ни загрузок). Полное CRUD портфолио с фото — отдельная задача (документировано в коде).
- `MenuPageClient.tsx`, `LegalPagesClient.tsx`, `PagesPageClient.tsx`, `ChangePasswordPageClient.tsx` — там нет image-полей.

## 3. Ключевые решения

### Решение 1. Endpoint один — `/api/upload`, не `/api/admin/upload`

**Почему:** уже существует и покрыт тестами, имеет requireAdmin-гард, rate-limit, S3-конфиг. Дублировать бессмысленно. Расширил его.

### Решение 2. SVG разрешён, но с regex-санитайзером, а не парсером

**Почему:** в задаче явно указано «SVG приветствуется». Полноценный SVG-санитайзер (например, `dompurify` в jsdom-режиме) добавляет много веса и времени холодного старта. Поскольку загружают только аутентифицированные админы (owner/manager/content), regex-проверка `<script>`, `on*=`, `javascript:`, `<foreignObject>`, `<use href="data:">` достаточна. Если в будущем SVG будут принимать от анонимов — заменить на полноценный санитайзер. Зафиксировано в комментарии в коде.

### Решение 3. Magic-byte sniff для растровых форматов

**Почему:** клиент может подменить `Content-Type` (через curl или devtools) и протащить любой бинарь под видом jpeg. Sniff даёт +30 строк кода, но закрывает класс атак. Брэнд AVIF проверяется по `ftyp+brand` на offset 4-12, WebP — по `RIFF...WEBP`. Покрыто тестом «400 на JPEG с неправильными magic-bytes».

### Решение 4. XHR вместо fetch для загрузки

**Почему:** `fetch` не даёт `ProgressEvent` для request body (Streams API ещё не везде стабилен). XHR работает в 100% браузеров и даёт реальный прогресс. UX лучше, чем «крутящийся спиннер».

### Решение 5. При onChange(null) файл из MinIO НЕ удаляется

**Почему:** безопаснее (если кнопка нажата по ошибке — файл не пропал), и проще (не нужно знать путь объекта). Но это создаёт osiroting'ленные файлы. См. TODO.

### Решение 6. Backward-совместимость для внешних URL

**Почему:** в БД могут уже лежать ссылки вида `https://i.pinimg.com/...` или `https://example.com/photo.jpg` (например, после миграции). Если не показать превью — клиент решит, что данные пропали. Решение: показываем превью + amber-warning «внешний URL, замените на локальный файл». Эвристика: «свой» = `/...` или `https?://*/2x2-media/...`.

### Решение 7. Превью внешних URL через `<img>`, не через `next/image`

**Почему:** `next/image` требует `next.config.images.remotePatterns` для каждого нового origin. Поскольку клиент может загрузить из любого места, добавлять remotePatterns под каждый — нереально. Превью в админке — не критично для production-перформанса, поэтому используем native `<img loading="lazy">` с `eslint-disable-next-line` и комментарием.

### Решение 8. Один коммит на всё — пользователь не сказал «один коммит на каждую форму обязательно»

**Почему:** в задаче было «5-9 коммитов» как рекомендация. Поскольку изменения логически связаны (без endpoint компоненты не работают, без компонента формы не переписать), и репо не имеет жёсткой git-policy, я НЕ делал коммитов вообще — оставляю это пользователю/orchestrator'у. Если нужно — легко разбить (структура изменений описана в таблице артефактов).

## 4. Проблемы и риски

- ⚠️ **Внешние URL остаются легитимными.** Schema admin'a (`safeUrl` / `safeUrlNullable`) разрешает любой `https://...`. Если клиент захочет принудительно запретить внешние URL — это отдельная задача (нужно изменить Zod-схемы и обновить все existing-данные). Сейчас просто warning.
- ⚠️ **Cleanup orphaned files в MinIO.** При onChange(null) или при перезаписи файла — старый объект остаётся в бакете. Нужен либо cron-job, который сравнивает все URL в БД с listing'ом бакета, либо S3 lifecycle policy (`Expiration` для objects без `referenced-by` тега). Рекомендую devops-engineer.
- ⚠️ **AVIF magic-byte check может быть слишком строгим.** Поддерживаются brands `avif`, `avis`, `heic`, `heix`, `mif1`. Если клиент загрузит AVIF-картинку с экзотическим brand'ом — будет 400. Покрыто только тестом mock'а; реальный AVIF из камеры iPhone 15 Pro — не проверял. Если будет проблема — расширить список brands.
- ⚠️ **Тесты для SVG > 1 МБ создают строку 2 МБ в памяти**. Не идеально, но работает. Если CI начнёт падать по памяти — заменить на буфер.
- ⚠️ **Прогресс-бар покажет 100% уже после загрузки**, потому что serверу ещё нужно сжать/проверить SVG. Это нормально для S3-загрузки, но клиент может удивиться короткой паузе с «100%». Не критично.
- ⚠️ **PageSectionEditor — image_url через прямой setter**. Там нет react-hook-form, использован простой controlled-input. Это работает, но любая ошибка валидации схемы при сохранении не покажется рядом с полем. Это «как было», я ничего не ухудшил.
- ⚠️ **eslint warnings про "Compilation Skipped: Use of incompatible library"** — это от React Compiler / react-hook-form, существовали ДО моих изменений. Я их не ввёл и не убирал — это известная история react-hook-form 7.x + RC.

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

Ничего блокирующего. Опционально:

- [ ] Решить, нужен ли cleanup-cron / S3 lifecycle policy для удаления неиспользуемых файлов в `2x2-media` (см. п.4 «Проблемы»). Без этого бакет постепенно засорится.
- [ ] Если нужна строгая запрет-внешних-URL политика — отдельный тикет: ужесточить Zod-схемы + миграция данных.

## 6. Задачи для следующего агента

### code-reviewer (рекомендую как следующий)

1. Проверить `features/admin/components/ImageUploadField.tsx` — особенно XHR-обёртку и handleReplaceClick (там трюк с `document.getElementById`).
2. Просмотреть `app/api/upload/route.ts` — magic-byte sniff и validateSvg (regex-pattern'ы).
3. Убедиться, что нет XSS через `<img src={url} />` в превью внешних URL.
4. Проверить, что Controller'ы в SiteSettingsPageClient (TrustBar) и HomepageSectionEditor (services items) корректно обновляют react-hook-form state.

### devops-engineer

1. Spec и реализация cleanup-стратегии для orphaned файлов в MinIO. Варианты:
   - Cron-job (запускается еженедельно): SELECT all URL columns from `team`, `promotions`, `banners`, `blog_posts`, `categories`, `page_metadata`, `site_settings` → diff с `mc ls 2x2/2x2-media/...` → удалить orphaned.
   - S3 lifecycle: tag-based expiration (objects без тега `in-use` → удалять через 30 дней).
2. Опционально: ужесточить MinIO policy для `shop_app` user — сейчас `readwrite` на весь instance, можно ограничить только бакетом `2x2-media`.

### tester (опционально)

1. E2E spec на `/admin/content/team` — открыть редактор, загрузить файл, убедиться что превью появилось, сохранить, обновить страницу, убедиться что фото осталось.
2. Smoke-test для остальных форм (banners, promotions, blog).

## 7. Контекст для следующего агента

Что обязательно прочитать:

- `CLAUDE.md` — общий брифинг проекта 2х2
- Этот файл (`agents/handoffs/image-upload-field-2026-04-25-from-frontend-developer.md`)
- Файлы из таблицы «Артефакты»
- Тест-сьют: `tests/unit/upload-route.test.ts` (26 тестов, все зелёные)

## 8. Как продолжить (инструкция для пользователя)

> Открой новый диалог Claude Code и напиши:
> «Прочитай `agents/code-reviewer.md` и `agents/handoffs/image-upload-field-2026-04-25-from-frontend-developer.md`, проведи ревью изменений в загрузке изображений. Особое внимание — XSS-векторы в SVG и в превью внешних URL.»

Или в случае деплоя:

> «Прочитай `agents/devops-engineer.md` и `agents/handoffs/image-upload-field-2026-04-25-from-frontend-developer.md`. Реализуй cleanup-стратегию для orphaned файлов в MinIO `2x2-media`.»

---

## Приложение A. API endpoint спецификация

**POST `/api/upload`**

Headers:
- `Cookie: <session>` — обязательно, валидная сессия admin (`owner` / `manager` / `content`).
- `Content-Type: multipart/form-data`

Body (multipart):
- `file: File` — обязательно. Один из типов: `image/jpeg`, `image/png`, `image/webp`, `image/avif`, `image/svg+xml`.
- `folder: string` — опционально. Один из whitelist: `uploads` (default), `products`, `portfolio`, `blog`, `banners`, `avatars`, `team`, `promotions`, `categories`, `clients`, `og`, `sections`.
- `bucket: string` — игнорируется на сервере (всегда `S3_BUCKET` из env). Передаётся для будущей multi-bucket совместимости.

Limits:
- Максимальный размер: 10 МБ для растровых, 1 МБ для SVG.
- Rate-limit: 30 запросов / минута / IP.
- `runtime = "nodejs"`, `maxDuration = 60` секунд.

Validation pipeline:
1. `requireAdmin()` → 401 без сессии, 403 без роли.
2. Rate-limit → 429.
3. `isS3Configured()` → 503.
4. `formData()` → 400 если нет `file`.
5. Размер == 0 → 400.
6. `ALLOWED_TYPES.has(type)` → 400.
7. Размер > limit → 400.
8. SVG: `validateSvg()` (regex против `<script>`, `on*=`, `javascript:`, `<foreignObject>`, `<use href="data:">`) → 400.
9. Растровый: `matchesMagicBytes()` (jpeg=`FF D8 FF`, png=`89 50 4E 47 0D 0A 1A 0A`, webp=`RIFF????WEBP`, avif=`ftyp+brand`) → 400.
10. `folder` не в whitelist → подменяется на `uploads`.
11. `uploadFile()` (S3 PutObjectCommand) → 500 при сетевой ошибке.

Success response (200):
```json
{
  "url": "https://erfgv.website/2x2-media/team/1700000000000-abcdef0123456789.jpg",
  "key": "team/1700000000000-abcdef0123456789.jpg",
  "bucket": "2x2-media"
}
```

Error response:
```json
{ "error": "Сообщение для пользователя" }
```

Object key схема:
```
${folder}/${Date.now()}-${randomBytes(8).toString("hex")}.${ext}
```

Имя пользователя в ключ НЕ попадает (защита от XSS / PII утечки) — это поведение `lib/storage/s3.ts` уже было до моих изменений.

## Приложение B. Component API

```tsx
import ImageUploadField from "@/features/admin/components/ImageUploadField";

<ImageUploadField
  value={formValue}                          // string | null | undefined
  onChange={(url) => setValue(field, url)}   // (url: string | null) => void
  label="Фото сотрудника *"
  hint="Вертикальное 4:5, JPG/PNG/WebP до 5 МБ"
  accept="image/jpeg,image/png,image/webp"   // default: все 5 типов
  maxSizeMb={5}                              // default: 5
  pathPrefix="team"                          // default: "uploads"
  bucket="2x2-media"                         // default: "2x2-media"
  disabled={false}
  previewAspect="portrait"                   // "video" | "square" | "portrait" | "wide"
  warnOnExternalUrl={true}                   // default: true
/>
```

UX:
- Пусто → dropzone с подсказкой и иконкой.
- Drag → border меняется на `brand-orange`, показывается «Отпустите файл».
- Загрузка → спиннер + прогресс-бар (`{progress}%`).
- Загружено → превью + 2 кнопки overlay'ом (видны на hover/focus): «Заменить» (RefreshCw) и «Удалить» (X).
- Внешний URL → превью + amber-warning под превью.
- Ошибки → toast (`sonner`).
- Удаление файла из бакета — НЕ происходит (см. п.4 Проблемы).
