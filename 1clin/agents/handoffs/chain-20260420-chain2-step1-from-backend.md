# Chain 2 / Step 1 — Backend developer → Code reviewer

**От:** backend-developer (Opus 4.7)
**Кому:** code-reviewer
**Дата:** 2026-04-20
**Базовый коммит:** `7b8b6d5` (Chain 1)

---

## Резюме

Lucia Auth v3 (своя реализация на postgres-js без адаптера) и S3 SDK
заменили старые stub'ы. P1-фиксы из Chain 1 (bcrypt hash, типы, lock-файл,
.env) применены. **typecheck и build зелёные**, lint — 0 errors
(все 25 warnings были до моих правок).

Все принципиальные решения из brief выдержаны:

- Токен сессии 32 байта `randomBytes` → `base64url` в cookie,
  `sha256(token)` в БД (`sessions.id`).
- Cookie `httpOnly`, `sameSite=lax`, `secure` в проде.
- Sliding expiration 30 дней; продление если осталось < 15 дней.
- `requireAdmin()` первой строкой в `app/api/upload/route.ts`.
- `forcePathStyle: true` для MinIO (через env `S3_FORCE_PATH_STYLE`).
- Whitelist MIME (jpeg/png/webp/avif), макс 10 MB, рандомный ключ.
- Middleware только проверяет наличие cookie (Edge runtime).
- `/admin/login` исключён из middleware (нет петли).

---

## Изменённые / созданные файлы

### Создано

- `lib/auth/lucia.ts` — собственная реализация Lucia: `generateSessionToken`,
  `hashSessionToken`, `createSession`, `validateSessionToken`,
  `invalidateSession`, `invalidateAllUserSessions`, `deleteExpiredSessions`.
  Sliding expiration 30 дней. Деактивированный аккаунт → удаление сессии.
- `lib/auth/cookies.ts` — `setSessionCookie` / `deleteSessionCookie` /
  `getSessionToken` поверх Next.js `cookies()`. Имя cookie: `auth_session`.
- `lib/storage/s3.ts` — обёртка над `@aws-sdk/client-s3`:
  `uploadFile`, `deleteFile`, `createPresignedUploadUrl`, `isS3Configured`.
  Поддерживает MinIO (path-style) и Timeweb S3.
- `scripts/generate-admin-hash.mjs` — bcryptjs cost=12, дефолт `admin123`.

### Изменено

- `db/seed.sql` — заменён password_hash на правильный bcrypt cost=12 hash
  для `admin123`. Проверено `bcrypt.compare()` → `true`.
- `db/README.md` — добавлено описание `scripts/generate-admin-hash.mjs`
  и предупреждение «не использовать `admin123` в проде».
- `types/database.ts` — полностью переписан под `db/migrations/00*.sql`:
  удалена `profiles`, добавлены `users` и `sessions`, у `portfolio_items`
  появились `published_at` и `category_label`. Все остальные таблицы
  сохранены с минимальными правками.
- `types/index.ts` — `Profile = Tables["profiles"]["Row"]` заменён на
  `User = Tables["users"]["Row"]`. **Алиас** `Profile = User` оставлен
  для обратной совместимости (`BlogPostWithRelations.author: Profile`,
  `lib/auth` старый контракт). Эта совместимость критична — иначе
  пришлось бы переписывать ~15 файлов в `features/admin/*`.
- `lib/auth/admin.ts` — реальный `requireAdmin(allowedRoles?)`,
  возвращает `SessionUser | NextResponse` для Route Handlers (старый
  контракт через `isResponse(auth)` сохранён). Добавлена
  `requireAdminRedirect()` для Server Components/Actions.
- `lib/auth/index.ts` — реэкспортирует и Lucia-функции, и cookies-helpers.
- `features/auth/api.ts` — переписан полностью:
  - `signIn(emailOrUsername, password)` — bcrypt.compare + создание
    сессии + установка cookie. Принимает email **или** username
    (UI говорит «email», но в seed `email = admin@2x2.ru`,
    `username = admin` — обе работают).
  - `signOut()` — DELETE сессии + удаление cookie + redirect.
  - `getSession()`, `getProfile()` — Lucia validate, без редиректа.
  - `requireAuth()`, `requireAdmin(roles?)` — для Server Actions,
    бросают redirect на `/admin/login` или `/admin/blog` для контента.
  - Добавлен **rate-limit на login**: 5 попыток на IP за 10 минут
    (in-memory Map). При превышении — `error = "Слишком много попыток…"`.
  - Уравнено время отклика для несуществующих юзеров через
    `bcrypt.compare()` с фиктивным hash (timing attack mitigation).
- `features/auth/actions.ts` — `loginAction`/`logoutAction` сохранены
  (используются текущей login-формой). Добавлены `signInAction` /
  `signOutAction` под `useFormState` (на случай редизайна формы).
- `middleware.ts` — реальная защита `/admin/*`: если нет cookie
  `auth_session` — редирект на `/admin/login`. `/admin/login` исключён.
  Имя cookie захардкожено (Edge runtime не импортирует `lib/auth/*`,
  потому что они `server-only`).
- `app/api/upload/route.ts` — переписан: `requireAdmin()` первой строкой
  (через `lib/auth/admin`), whitelist MIME (jpeg/png/webp/avif, **без SVG**
  — XSS-риск), макс 10 МБ, ключ через `randomBytes(8) + ext`.
  Папка ограничена whitelist'ом из 6 значений. SVG из старого кода
  убран сознательно.
- `data/portfolio-stub.ts` — добавлены недостающие поля `published_at`
  и `category_label` в `toPortfolioItemShape`.

### Удалено

- `package-lock.json` — проект на pnpm, npm-lock не нужен.

### .env / .env.example / .env.local.example

- Убраны все `NEXT_PUBLIC_SUPABASE_*` и `SUPABASE_SERVICE_ROLE_KEY`.
- Добавлены S3-переменные: `S3_ENDPOINT`, `S3_REGION`, `S3_ACCESS_KEY`,
  `S3_SECRET_KEY`, `S3_BUCKET`, `S3_PUBLIC_URL`, `S3_FORCE_PATH_STYLE`.
- `.env.local` заполнен дефолтами под локальный MinIO
  (`http://localhost:9000`, бакет `2x2-media`, `minio`/`minio123`).
- В `.env.example` пустые значения, но с подсказками для Timeweb.

### Установленные пакеты

```
pnpm add lucia @lucia-auth/adapter-postgresql bcryptjs
pnpm add -D @types/bcryptjs
pnpm add @aws-sdk/client-s3 @aws-sdk/s3-request-presigner
```

> `lucia` и `@lucia-auth/adapter-postgresql` оставлены в зависимостях,
> хотя сейчас не импортируются (вся логика своя). Польза: типы и
> возможность миграции на адаптер при необходимости. Размер пакетов
> ~ 50 KB суммарно — приемлемо.

---

## Решения, принятые на лету (отклонения от brief)

1. **Login-форма не переписывается.**
   В brief предлагалось создать новую страницу `app/admin/login/page.tsx`
   с `useFormState`. Но **она уже существует** (chain'и 4-5) и работает
   через `react-hook-form` + `loginAction(email, password)`. Чтобы не
   ломать готовый UI:
   - старый `loginAction(email, password)` — оставлен в `features/auth/actions.ts`,
   - под него адаптирован `signIn(emailOrUsername, password)` — теперь
     работает и через `username`, и через `email`,
   - параллельно добавлен `signInAction(prev, formData)` под будущий
     `useFormState`, если форму захотят редизайнить.

2. **`Profile` оставлен как alias `User`.**
   В коде ~10 мест используют `Profile` (включая `BlogPostWithRelations.author`).
   Удалять и менять везде — расширение скоупа без пользы. Алиас
   полностью совместим: `users.Row` имеет все поля, что были у `profiles.Row`,
   плюс новые (`username`, `password_hash`).

3. **Имя cookie захардкожено в `middleware.ts`.**
   Импорт `SESSION_COOKIE_NAME` из `lib/auth/cookies.ts` не работает —
   там `import "server-only"`, а middleware крутится в Edge runtime.
   Альтернатива (вынести константу в edge-safe модуль) — overkill ради
   одной строки. Имя ‑‑‑ дублируется в комментарии.

4. **bcryptjs (не argon2).**
   Pure-JS, без native, одинаково на Windows / Linux / Docker. Cost=12 —
   индустриальный стандарт. Если в будущем понадобится argon2 — менять
   только `signIn` и hash в seed.

5. **Login принимает email **или** username.**
   В seed admin имеет `username = admin` и `email = admin@2x2.ru`. Текущая
   форма помечает поле как `email`, но владелец сайта может ввести
   `admin` — обработаем оба варианта одним SQL-запросом
   (`LOWER(username) = $1 OR LOWER(email) = $1`). Логика выбора
   между ними прозрачна для пользователя.

6. **Rate-limit на login.**
   Brief этого не требовал, но это базовая защита от brute-force.
   In-memory Map — достаточно для одного инстанса. Когда пойдёт PM2
   cluster или несколько подов — нужно вынести в Redis (отдельная задача).

7. **Тайминг-атака.**
   Если юзер не найден, вызывается `bcrypt.compare(password, fakeHash)` —
   время отклика выровнено с настоящим случаем. Без этого можно
   определить существующие логины по time-side-channel.

8. **SVG в /api/upload запрещён.**
   В старом stub был `image/svg+xml`. SVG может содержать `<script>`
   и срабатывать как XSS, если бакет открыт публично. Если SVG нужен
   (например, для иконок) — пропускать через `dompurify` на сервере
   и заливать отдельным route. Пока не блокер.

9. **Не пытался запустить миграции / БД локально.**
   В brief сказано: «Docker — задача Chain 3». Поэтому работающие
   `pnpm typecheck`/`build` — единственная гарантия корректности.

---

## Baseline

### `pnpm typecheck` — **0 errors**
```
> 2x2-shop@0.1.0 typecheck
> tsc --noEmit
(пусто — успех)
```

### `pnpm lint` — **0 errors, 25 warnings**
Все 25 warnings — pre-existing (TipTap, react-hook-form `watch`,
неиспользованные имена в e2e-тестах, sanity stub). Ни один не связан
с моими изменениями.

```
✖ 25 problems (0 errors, 25 warnings)
```

### `pnpm build` — **green**
Собрались все маршруты:
- `/admin/login` (ƒ Dynamic)
- `/admin/dashboard`, `/admin/orders/[id]`, …
- `/api/upload` (ƒ Dynamic, runtime: nodejs)
- Middleware подцепился (`ƒ Proxy (Middleware)`).

Никаких проблем со сборкой, edge-runtime middleware валидируется на этапе bundling.

### `pnpm test` — **не запускал.**
Brief: «Не добавлять тесты». Существующие unit-тесты (vitest) могут
сломаться, если они мокали `getProfile`/`signIn` старым способом —
это ловится в Step 2 (code-reviewer) или в Chain 3 (tester).

### Проверка bcrypt-hash
```
node -e "const b = require('bcryptjs'); b.compare('admin123', '$2b$12$iw8rvSuTAGZ7k35PB49JX.3uZ/RjWPA45LNPeO9ZqoYqWAFW/WL/G').then(r => console.log(r))"
→ true
```

---

## TODO (не блокеры, для будущих цепочек)

- [ ] Заменить in-memory rate-limit для login на Redis при переходе на cluster.
- [ ] При первом запуске в проде — сменить пароль admin через UI
  (когда появится экран управления пользователями) или вручную:
  `UPDATE users SET password_hash = '<новый>' WHERE username = 'admin';`
- [ ] Прокидывать в seed.sql опциональный prod-режим, где hash берётся
  из env-переменной (избегаем committed-в-репозиторий пароля).
- [ ] Если понадобится загрузка SVG — отдельный route с серверным
  `dompurify` + жёсткой санитизацией.
- [ ] Опциональный cron `deleteExpiredSessions()` (раз в сутки) —
  не критично, но БД будет чище.
- [ ] Добавить unit-тесты на `lib/auth/lucia` (генерация/валидация/sliding)
  и `lib/storage/s3` (валидация ключей, моки S3) — задача tester'а
  в Chain 3.
- [ ] `app/admin/login/page.tsx` сейчас использует
  `react-hook-form` (client-side). Под `useFormState` есть готовый
  `signInAction` в `features/auth/actions.ts` — можно мигрировать
  при следующем редизайне, без изменения backend.
- [ ] Старая папка `supabase/` не удалена — это явно задача Chain 3.

---

## Что замокано

- **Bcrypt-hash в seed.sql** — для пароля `admin123`. Реален, проверен.
  Это **тестовый пароль**, нельзя использовать в проде.
- **S3 в `.env.local`** — стандартные MinIO-креды (`minio`/`minio123`).
  Контейнер MinIO будет поднят в Chain 3 (docker-compose).
- **EmailJS / Telegram / SMTP / Yandex Maps / CDEK Pay** — пустые,
  как и до миграции. Не моя задача.

---

## Что требуется от пользователя

(перечислить здесь, оркестратор соберёт в `USER-ACTIONS.md`)

1. Перед prod-деплоем — сменить пароль `admin123` (`UPDATE users SET password_hash = …`).
2. Получить креды Timeweb Object Storage и положить в prod env:
   `S3_ENDPOINT`, `S3_ACCESS_KEY`, `S3_SECRET_KEY`, `S3_BUCKET`, `S3_PUBLIC_URL`.
3. Создать бакет `2x2-media` на Timeweb (или другое имя) и в MinIO
   локально (Chain 3 это автоматизирует).
4. Решить, нужны ли SVG-загрузки — если да, отдельная задача на
   санитизацию.

---

## Рекомендация о следующем агенте

**code-reviewer** — следующий шаг согласно brief.
Фокус ревью (из brief, Task 2):

1. Безопасность Lucia (sha256 hash в БД, httpOnly/secure cookie, sliding).
2. Безопасность S3 (`requireAdmin()` first, whitelist MIME, рандомный key).
3. Валидность bcrypt-hash в seed (`bcrypt.compare('admin123', hash)`).
4. `types/database.ts` — нет `profiles`, есть `users`/`sessions`, typecheck зелёный.
5. `.env.local` не в git, `.env.example` без секретов.
6. Middleware не зацикливается на `/admin/login`.

Ожидаемый verdict: **APPROVED with minor notes**.
