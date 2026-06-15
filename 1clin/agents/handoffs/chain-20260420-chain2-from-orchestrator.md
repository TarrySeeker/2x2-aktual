# Цепочка 2 миграции: Lucia Auth + S3 SDK + P1 фиксы

**От:** orchestrator
**Кому:** backend-developer → code-reviewer
**Дата:** 2026-04-20
**Предыдущий коммит:** `7b8b6d5` (Chain 1 — Supabase → PostgreSQL)

---

## Контекст

Мигрируем проект «2х2» (интернет-магазин рекламной компании в Ханты-Мансийске) с Supabase на собственный PostgreSQL, чтобы сайт и админка работали в РФ без VPN. Chain 1 заменил Supabase SDK на postgres-js tagged SQL (37 файлов). Теперь нужно заменить Supabase Auth на Lucia Auth v3 и Supabase Storage на S3 SDK (для MinIO в Docker + Timeweb Object Storage в prod).

**Финальный стек:**
- База: PostgreSQL 15 (в Docker локально, Timeweb Managed Postgres в prod)
- Auth: Lucia v3 + argon2 (или bcryptjs)
- Хранилище: S3 SDK (MinIO локально, Timeweb S3 в prod)
- Роль: `owner` (один админ), таблица `users` уже создана в `db/migrations/004_lucia_auth.sql`

---

## Задачи Chain 2

### Task 1 — backend-developer (Opus 4.7)

#### 1.1 P1 фиксы из Chain 1

**a) Исправить bcrypt hash в `db/seed.sql`**

В seed.sql admin user имеет неправильный hash — это hash для строки "password", не для "admin123". Нужно:

1. Выбрать финальную библиотеку хеширования: **argon2** (лучше, рекомендуется Lucia) или **bcryptjs** (проще, JS-only).
   - Рекомендация: **bcryptjs** — pure JS, без native-зависимостей, легче в Docker, работает одинаково на Windows/Linux.
2. Сгенерировать hash для пароля `admin123` через bcryptjs (cost factor 12).
3. Заменить hash в `db/seed.sql`.
4. Добавить комментарий со значением пароля в `db/README.md` для тестового окружения.

Команда для генерации (положить в `scripts/generate-admin-hash.ts`):
```ts
import bcrypt from "bcryptjs";
const hash = await bcrypt.hash("admin123", 12);
console.log(hash);
```

**b) Регенерировать `types/database.ts`**

Текущий файл содержит `Tables["profiles"]["Row"]`, который исчез из схемы. Нужно:

1. Проверить актуальную схему в `db/migrations/002_schema.sql` + `004_lucia_auth.sql`.
2. Переписать `types/database.ts` так, чтобы он отражал реальные таблицы: `users`, `sessions`, `products`, `categories`, `orders`, `order_items`, `customers`, `reviews`, `promos`, `promo_usages`, `blog_posts`, `blog_categories`, `pages`, `banners`, `menu_items`, `settings`, `seo_pages`, `admin_logs`, `portfolio_items`, `leads`, `cart_items`, `wishlist_items`, и другие из схемы.
3. Заменить `Tables["profiles"]["Row"]` → `Tables["users"]["Row"]` во всех местах использования (~15 файлов).
4. Убедиться что `pnpm typecheck` → 0 errors.

**c) Почистить `package-lock.json`**

Удалить старый `package-lock.json` если он содержит ссылки на `@supabase/*`. Проект использует pnpm, поэтому npm lock-файл не нужен:
```
rm package-lock.json
```
Оставить только `pnpm-lock.yaml`.

**d) `.env.local` почистить**

Файл `.env.local` содержит placeholder-ы для Supabase. Нужно:
- Удалить `NEXT_PUBLIC_SUPABASE_URL`, `NEXT_PUBLIC_SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY`.
- Оставить `DATABASE_URL` (dev Docker Postgres).
- Добавить переменные для Lucia (не нужны — Lucia не требует секретов, использует crypto.randomUUID + cookies).
- Добавить S3 переменные: `S3_ENDPOINT`, `S3_REGION`, `S3_ACCESS_KEY`, `S3_SECRET_KEY`, `S3_BUCKET`, `S3_PUBLIC_URL`.

Обновить также `.env.example` и `.env.local.example` с теми же переменными (без реальных значений).

---

#### 1.2 Lucia Auth v3

**Установить пакеты:**
```bash
pnpm add lucia @lucia-auth/adapter-postgresql bcryptjs
pnpm add -D @types/bcryptjs
```

**Структура:**

`lib/auth/lucia.ts` — инициализация Lucia:
```ts
import { Lucia } from "lucia";
import { NodePostgresAdapter } from "@lucia-auth/adapter-postgresql";
import postgres from "postgres";
import { sql } from "@/lib/db/client";

// Используем существующее соединение postgres-js через raw pool
// ИЛИ создаём отдельный pg Pool для Lucia (проще)
```

Важное решение: `@lucia-auth/adapter-postgresql` работает с `pg` (node-postgres), не с postgres-js. Варианты:
- **A)** Установить `pg` дополнительно только для Lucia, создать отдельный Pool.
- **B)** Написать кастомный adapter для postgres-js (много кода).
- **C)** Использовать `Lucia.createBlankSessionCookie()` вручную + собственные функции `createSession`, `validateSession` через postgres-js.

**Выбираем вариант C** — меньше зависимостей, полный контроль, используем уже существующий `sql` клиент. Lucia v3 задумана как набор утилит, а не фреймворк — адаптер не обязателен.

`lib/auth/lucia.ts`:
```ts
import "server-only";
import { sql } from "@/lib/db/client";
import { randomBytes, createHash } from "node:crypto";
import type { users, sessions } from "@/types/database";

const SESSION_EXPIRES_IN = 1000 * 60 * 60 * 24 * 30; // 30 дней

export function generateSessionToken(): string {
  return randomBytes(32).toString("base64url");
}

export function hashSessionToken(token: string): string {
  return createHash("sha256").update(token).digest("hex");
}

export async function createSession(userId: string, token: string) {
  const sessionId = hashSessionToken(token);
  const expiresAt = new Date(Date.now() + SESSION_EXPIRES_IN);
  await sql`
    INSERT INTO sessions (id, user_id, expires_at)
    VALUES (${sessionId}, ${userId}, ${expiresAt})
  `;
  return { id: sessionId, userId, expiresAt };
}

export async function validateSessionToken(token: string) {
  const sessionId = hashSessionToken(token);
  const [session] = await sql`
    SELECT s.id, s.user_id, s.expires_at,
           u.id AS user_id_col, u.username, u.role, u.email
    FROM sessions s
    INNER JOIN users u ON u.id = s.user_id
    WHERE s.id = ${sessionId}
  `;
  if (!session) return { session: null, user: null };
  if (Date.now() >= session.expires_at.getTime()) {
    await sql`DELETE FROM sessions WHERE id = ${sessionId}`;
    return { session: null, user: null };
  }
  // Renew if expires within 15 days
  if (Date.now() >= session.expires_at.getTime() - SESSION_EXPIRES_IN / 2) {
    const newExpires = new Date(Date.now() + SESSION_EXPIRES_IN);
    await sql`UPDATE sessions SET expires_at = ${newExpires} WHERE id = ${sessionId}`;
    session.expires_at = newExpires;
  }
  return {
    session: { id: session.id, userId: session.user_id, expiresAt: session.expires_at },
    user: { id: session.user_id_col, username: session.username, role: session.role, email: session.email },
  };
}

export async function invalidateSession(sessionId: string) {
  await sql`DELETE FROM sessions WHERE id = ${sessionId}`;
}

export async function invalidateAllUserSessions(userId: string) {
  await sql`DELETE FROM sessions WHERE user_id = ${userId}`;
}
```

`lib/auth/cookies.ts` — работа с cookies (только server):
```ts
import "server-only";
import { cookies } from "next/headers";

export const SESSION_COOKIE = "auth_session";

export async function setSessionCookie(token: string, expiresAt: Date) {
  const store = await cookies();
  store.set(SESSION_COOKIE, token, {
    httpOnly: true,
    sameSite: "lax",
    secure: process.env.NODE_ENV === "production",
    expires: expiresAt,
    path: "/",
  });
}

export async function deleteSessionCookie() {
  const store = await cookies();
  store.set(SESSION_COOKIE, "", {
    httpOnly: true,
    sameSite: "lax",
    secure: process.env.NODE_ENV === "production",
    maxAge: 0,
    path: "/",
  });
}

export async function getSessionToken(): Promise<string | null> {
  const store = await cookies();
  return store.get(SESSION_COOKIE)?.value ?? null;
}
```

`lib/auth/admin.ts` — замена stub:
```ts
import "server-only";
import { redirect } from "next/navigation";
import { validateSessionToken } from "./lucia";
import { getSessionToken } from "./cookies";

export async function getCurrentUser() {
  const token = await getSessionToken();
  if (!token) return null;
  const { user } = await validateSessionToken(token);
  return user;
}

export async function requireAdmin() {
  const user = await getCurrentUser();
  if (!user) redirect("/admin/login");
  if (user.role !== "owner" && user.role !== "manager") {
    redirect("/");
  }
  return user;
}
```

`features/auth/api.ts` — server actions для login/logout:
```ts
"use server";
import { sql } from "@/lib/db/client";
import bcrypt from "bcryptjs";
import { z } from "zod";
import {
  generateSessionToken,
  createSession,
  validateSessionToken,
  invalidateSession,
} from "@/lib/auth/lucia";
import {
  setSessionCookie,
  deleteSessionCookie,
  getSessionToken,
} from "@/lib/auth/cookies";
import { redirect } from "next/navigation";

const loginSchema = z.object({
  username: z.string().min(3).max(64),
  password: z.string().min(8).max(128),
});

export async function signInAction(prevState: unknown, formData: FormData) {
  const parsed = loginSchema.safeParse({
    username: formData.get("username"),
    password: formData.get("password"),
  });
  if (!parsed.success) {
    return { error: "Некорректные данные" };
  }
  const [user] = await sql`
    SELECT id, password_hash, role FROM users WHERE username = ${parsed.data.username} LIMIT 1
  `;
  if (!user) return { error: "Неверный логин или пароль" };
  const ok = await bcrypt.compare(parsed.data.password, user.password_hash);
  if (!ok) return { error: "Неверный логин или пароль" };
  const token = generateSessionToken();
  const session = await createSession(user.id, token);
  await setSessionCookie(token, session.expiresAt);
  redirect("/admin");
}

export async function signOutAction() {
  const token = await getSessionToken();
  if (token) {
    const { session } = await validateSessionToken(token);
    if (session) await invalidateSession(session.id);
  }
  await deleteSessionCookie();
  redirect("/admin/login");
}
```

`middleware.ts` — защита /admin/*:
```ts
import { NextResponse, type NextRequest } from "next/server";

export async function middleware(request: NextRequest) {
  const { pathname } = request.nextUrl;
  // Only protect /admin routes except /admin/login
  if (!pathname.startsWith("/admin") || pathname === "/admin/login") {
    return NextResponse.next();
  }
  const token = request.cookies.get("auth_session")?.value;
  if (!token) {
    const url = request.nextUrl.clone();
    url.pathname = "/admin/login";
    return NextResponse.redirect(url);
  }
  return NextResponse.next();
}

export const config = {
  matcher: ["/admin/:path*"],
};
```

Страница логина `app/admin/login/page.tsx`:
```tsx
"use client";
import { useFormState } from "react-dom";
import { signInAction } from "@/features/auth/api";
import { Button, Input, Label } from "@/components/ui";

export default function LoginPage() {
  const [state, formAction] = useFormState(signInAction, null);
  return (
    <main className="mx-auto max-w-sm p-8">
      <h1 className="mb-6 text-2xl font-semibold">Вход в админку</h1>
      <form action={formAction} className="space-y-4">
        <div>
          <Label htmlFor="username">Логин</Label>
          <Input id="username" name="username" required autoComplete="username" />
        </div>
        <div>
          <Label htmlFor="password">Пароль</Label>
          <Input id="password" name="password" type="password" required autoComplete="current-password" />
        </div>
        {state?.error ? <p className="text-sm text-destructive">{state.error}</p> : null}
        <Button type="submit" className="w-full">Войти</Button>
      </form>
    </main>
  );
}
```

Кнопка выхода в админке — использовать `signOutAction`.

---

#### 1.3 S3 SDK

**Установить пакеты:**
```bash
pnpm add @aws-sdk/client-s3 @aws-sdk/s3-request-presigner
```

**Структура:**

`lib/storage/s3.ts`:
```ts
import "server-only";
import { S3Client, PutObjectCommand, DeleteObjectCommand } from "@aws-sdk/client-s3";
import { randomBytes } from "node:crypto";

const endpoint = process.env.S3_ENDPOINT;
const region = process.env.S3_REGION ?? "ru-1";
const accessKeyId = process.env.S3_ACCESS_KEY;
const secretAccessKey = process.env.S3_SECRET_KEY;
const bucket = process.env.S3_BUCKET;
const publicUrl = process.env.S3_PUBLIC_URL; // https://bucket.s3.ru-1.timeweb.cloud или http://localhost:9000/bucket

if (!endpoint || !accessKeyId || !secretAccessKey || !bucket || !publicUrl) {
  throw new Error("Missing S3 configuration");
}

const client = new S3Client({
  endpoint,
  region,
  credentials: { accessKeyId, secretAccessKey },
  forcePathStyle: true, // нужно для MinIO
});

export async function uploadFile(
  file: File,
  options: { folder?: string } = {},
): Promise<{ url: string; key: string }> {
  const ext = file.name.split(".").pop() ?? "bin";
  const key = `${options.folder ?? "uploads"}/${Date.now()}-${randomBytes(8).toString("hex")}.${ext}`;
  const arrayBuffer = await file.arrayBuffer();
  await client.send(new PutObjectCommand({
    Bucket: bucket,
    Key: key,
    Body: Buffer.from(arrayBuffer),
    ContentType: file.type,
    CacheControl: "public, max-age=31536000, immutable",
  }));
  return { url: `${publicUrl.replace(/\/$/, "")}/${key}`, key };
}

export async function deleteFile(key: string) {
  await client.send(new DeleteObjectCommand({ Bucket: bucket, Key: key }));
}
```

Заменить `app/api/upload/route.ts` TODO-стаб на реальный upload (с requireAdmin + валидация типа/размера).

Допустимые типы: `image/jpeg`, `image/png`, `image/webp`, `image/avif`. Макс размер 10 МБ. Запрос формой `multipart/form-data`.

---

#### 1.4 Baseline

После всех изменений:
```
pnpm typecheck → 0 errors
pnpm lint → 0 errors
pnpm build → green
pnpm test → все passing (если тесты затронуты)
```

**Отчёт сохранить** в `agents/handoffs/chain-20260420-chain2-step1-from-backend.md`.

---

### Task 2 — code-reviewer (Opus 4.7)

Прочитать отчёт backend-developer, проверить все изменённые файлы. Фокус:

1. **Безопасность Lucia:**
   - Токен генерируется через `randomBytes(32)` (не `Math.random`).
   - В БД хранится `sha256` hash токена, не сам токен (защита от утечки БД).
   - Cookie: `httpOnly: true`, `sameSite: lax`, `secure: true` в prod.
   - Сессии имеют expires_at, истёкшие удаляются в `validateSessionToken`.
   - `invalidateSession` вызывается при logout.

2. **Безопасность S3:**
   - `requireAdmin()` первой строкой в `app/api/upload/route.ts`.
   - Валидация типа файла (whitelist, не blacklist).
   - Валидация размера (макс 10 МБ).
   - Ключ файла рандомный (нельзя предсказать URL).
   - `forcePathStyle: true` для MinIO (иначе не работает).
   - Секреты из env, не в коде.

3. **bcrypt hash в seed.sql:**
   - Hash совпадает со строкой "admin123" (проверить `bcrypt.compare`).
   - Cost factor ≥ 10 (ideally 12).

4. **types/database.ts:**
   - Нет `profiles` (удалён).
   - Есть `users`, `sessions`.
   - Все таблицы из `002_schema.sql` + `004_lucia_auth.sql` отражены.
   - `pnpm typecheck` → 0 errors.

5. **.env файлы:**
   - `.env.local` не попал в git (`.gitignore`).
   - `.env.example` — 0 реальных секретов.

6. **middleware:**
   - Не защищает `/admin/login` (иначе loop).
   - Проверяет только наличие cookie, полная валидация сессии в `requireAdmin()`.

Verdict: APPROVED / NEEDS CHANGES / BLOCKED.
P1/P2 issues — перечислить.

Отчёт сохранить в `agents/handoffs/chain-20260420-chain2-step2-from-code-reviewer.md`.
