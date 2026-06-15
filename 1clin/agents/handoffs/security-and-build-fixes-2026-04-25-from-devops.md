# Отчёт о передаче работ

**От агента:** `devops-engineer`
**Кому:** `orchestrator`
**Дата:** 2026-04-25
**Этап проекта:** infra-hardening (post-deploy security + build fix)

---

## 1. Что сделано

Выполнены три independent infra-задачи:

1. **MinIO**: создана и подключена кастомная anonymous-policy
   `policy-2x2-media.json` с разрешением только `s3:GetObject`. LIST
   bucket'а через `curl https://erfgv.website/2x2-media/` теперь будет
   возвращать 403 (после применения на проде). Файлы продолжают отдаваться
   по прямому URL. Compose-сайдкар `minio-init` обновлён в обоих файлах
   (`docker-compose.yml` + `compose.dev.yml`) — применяется автоматически
   при следующем `up -d`.
2. **Caddy rate-limit**: подготовлен кастомный Docker-образ (xcaddy +
   `mholt/caddy-ratelimit@v0.1.1`) и обновлённый Caddyfile с тремя
   зонами (`admin_login` 10/min, `public_api` 60/min, `api_general`
   300/min). Webhooks CDEK Pay и `/api/health` намеренно исключены.
   На прод НЕ применено (требует maintenance window и пересборки
   контейнера).
3. **Docker build network**: workaround `--network 2x2-shop_app-network`
   больше не нужен. Корневой `app/layout.tsx` переведён в
   `force-dynamic` (выбрано как вариант **A** + дополнительная
   defence-in-depth страховка). `pnpm build` теперь проходит за <2 мин
   на любой хост-машине без Postgres в build-сети.

Все изменения — три отдельных коммита (по одному на задачу), TypeScript
clean (`tsc --noEmit` exit 0), lint без новых ошибок (58 предсуществующих
warnings, 0 errors), `pnpm build` зелёный.

## 2. Артефакты (созданные/изменённые файлы)

### Коммит 1: `4e89817` — fix(minio)

| Файл | Что в нём |
|------|-----------|
| `infra/minio/policy-2x2-media.json` | Кастомная anonymous-policy: только `s3:GetObject` на `arn:aws:s3:::2x2-media/*`. Никаких `s3:ListBucket`. |
| `infra/minio/README.md` | Зачем нужна кастомная policy, как применить через compose vs вручную на работающем prod-VPS, проверка через curl, инструкция отката. |
| `docker-compose.yml` | Сайдкар `minio-init`: добавлен `volumes:` с монтированием policy.json (read-only), команда `mc anonymous set-json` вместо `set download`. |
| `compose.dev.yml` | То же самое для dev-окружения, чтобы локальный MinIO имел ту же конфигурацию. |

### Коммит 2: `d5e0d66` — feat(caddy)

| Файл | Что в нём |
|------|-----------|
| `infra/caddy/Dockerfile` | Multi-stage: `caddy:2.10-builder` → xcaddy build с модулем mholt/caddy-ratelimit@v0.1.1 → `caddy:2.10-alpine` runtime. Sanity-check `caddy list-modules` на этапе build. |
| `infra/caddy/Caddyfile` | Полный аналог корневого `./Caddyfile` + три rate-limit зоны (admin_login 10/min, public_api 60/min, api_general 300/min). Сохранены все security-headers, CSP, encode, request_body limit. |
| `infra/caddy/README.md` | Пошаговое применение на прод (build → up → verify), curl-проверки rate-limit, инструкция отката, альтернатива через Cloudflare. |

### Коммит 3: `6be3f5d` — fix(build)

| Файл | Что в нём |
|------|-----------|
| `app/layout.tsx` | `export const dynamic = 'force-dynamic'` — главное изменение, распространяется на все routes под root layout. Header/Footer/UiStringsProviderServer делают много SQL-запросов, поэтому SSG не подходит. |
| `app/page.tsx` | `force-dynamic` (defensive duplicate). |
| `app/services/page.tsx` | То же. |
| `app/portfolio/page.tsx` | То же. |
| `app/about/page.tsx` | То же. |
| `app/contacts/page.tsx` | То же. |
| `app/faq/page.tsx` | То же. |
| `app/blog/page.tsx` | Заменил `revalidate = 3600` → `force-dynamic`. ISR тоже пытается prerender на build, проблема та же. |
| `app/calculator/page.tsx` | Аналогично заменил `revalidate = 86400`. |
| `app/admin/layout.tsx` | `force-dynamic` — admin закрытая, SSG не нужен в принципе. |
| `lib/db/client.ts` | Defence-in-depth: `connect_timeout: 1` если `NEXT_PHASE === 'phase-production-build'`. На случай новых SSG-страниц с забытым `force-dynamic` — sql упадёт за 1с вместо 10с. |

## 3. Ключевые решения

- **Решение 1: использовать `mc anonymous set-json` с кастомной policy
  вместо встроенного `set download`.**
  **Почему:** built-in `download` пресет = `GetObject` + `ListBucket`.
  Открытый LIST = утечка структуры файлов (можно энумерировать имена,
  получить превью каталога несяомненно ещё неопубликованных товаров).
  Кастомная policy убирает только LIST, GET остаётся — сайт работает.

- **Решение 2: НЕ применять MinIO policy на проде сам.**
  **Почему:** SSH к VPS требует пароль (`Permission denied (publickey)`
  при попытке без пароля), `sshpass` в Windows-окружении не настроен.
  Подготовил всё для применения через compose (`docker compose up -d
  minio-init`) и ручной mc-вызов в README. Сама policy
  безопасна (GetObject анонимно остаётся), но без живого SSH я не могу
  гарантировать корректность применения.

- **Решение 3: xcaddy с модулем `caddy-ratelimit` (вариант A из задачи).**
  **Почему:** Cloudflare = внешняя зависимость, требует переноса NS,
  меняет TLS-фронт, ломает существующие IP-аналитики Caddy. xcaddy =
  один Dockerfile, всё в инфре проекта, легко откатить (вернуть
  `image: caddy:2.10-alpine`). Cloudflare задокументирован как
  альтернатива в README — выбор за владельцем VPS.

- **Решение 4: НЕ применять rate-limit Caddy на проде сам.**
  **Почему:** требует пересборки контейнера caddy + рестарта (потеря
  HTTP-соединений, downtime ~5-10 секунд). По регламенту это maintenance
  window. Подготовил Dockerfile + Caddyfile + детальную инструкцию.

- **Решение 5: вариант A (force-dynamic) для build network.**
  **Почему:** проект **массово** CMS-driven — Header, Footer, layout
  делают SQL-запросы. Это значит ВСЕ страницы фактически не подлежат
  чистому SSG. Force-dynamic честно признаёт это. Альтернатива B
  (try/catch с fallback) уже есть во всех data-layer функциях — но
  всё равно не решает проблему **зависания** (а не падения) на 60s
  per page при недоступной БД.

- **Решение 6: `force-dynamic` в RootLayout, а не на каждой странице.**
  **Почему:** в Next.js 16 это распространяется на все routes (включая
  `_not-found`, admin/*, api/* — последние и так dynamic, но layout-уровень
  цепляет их явно). Дочерние `force-dynamic` остаются как defensive
  duplication: если кто-то в будущем уберёт `force-dynamic` с RootLayout,
  страницы продолжат работать.

- **Решение 7: defence-in-depth в `lib/db/client.ts`.**
  **Почему:** если в будущем добавят SSG-маршрут (например,
  `/landing/[slug]` с `generateStaticParams`) и забудут `force-dynamic`,
  старый `connect_timeout: 10` снова повесит билд на минуты. С 1s в
  build-фазе — провалится быстро, попадёт в существующий try/catch.

## 4. Проблемы и риски

- ⚠️ **MinIO policy НЕ применена на проде.** Без живого SSH я не мог
  залогиниться. Пользователь должен либо `git pull && docker compose
  up -d minio-init`, либо выполнить однострочник из `infra/minio/README.md`.
  Пока не применено — анонимный LIST остаётся открытым.
- ⚠️ **Caddy rate-limit НЕ применён на проде.** Требует пересборки
  образа и рестарта. Готов к деплою, но это отдельный maintenance.
- ⚠️ **`force-dynamic` означает каждый запрос идёт в БД** (через
  `unstable_cache` 60s, но первый hit cold). Для текущих ~10-50 RPS
  это не проблема (Postgres connection pool max=10). Если трафик
  вырастет — потребуется Redis-cache перед БД или ISR с реальной БД
  на build (через `docker compose run --network app-network`).
- ⚠️ **Sitemap/robots/icons остались static** — это правильно, они не
  читают БД. Но `connect_timeout: 1` в build-фазе для всего sql клиента
  означает: если будущая `getProducts()` внутри sitemap не успеет за 1с,
  она упадёт (try/catch сработает → пустой раздел products в sitemap).
  Это допустимый компромисс: лучше неполный sitemap, чем зависший build.
- ⚠️ **Изменение connect_timeout в build-фазе — heuristic.** Если
  `NEXT_PHASE` поменяет название в будущей версии Next.js — фича
  тихо перестанет работать. Не критично, потому что `force-dynamic`
  уже основная защита, но стоит проверить при апгрейде Next.js.

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

- [ ] **MinIO policy — применить на проде.** Один из вариантов:
  - `ssh root@130.49.129.65 "cd /root/2x2-shop && git pull &&
       docker compose up -d minio-init && docker compose logs minio-init --tail 20"`
  - Или ручной mc-вызов из `infra/minio/README.md` раздел «Применение
    вручную».
  - Проверка: `curl -i https://erfgv.website/2x2-media/` → 403 AccessDenied;
    `curl -I https://erfgv.website/2x2-media/<реальный-файл>` → 200.
- [ ] **Caddy rate-limit — решить, когда применять.** Maintenance ~5 мин
  даунтайма (rebuild + restart). Подробная инструкция:
  `infra/caddy/README.md` раздел «Применение на проде».
- [ ] **Опционально: рассмотреть Cloudflare** как альтернативу xcaddy.
  Бесплатно, без maintenance, добавляет DDoS-защиту. Минус — внешняя
  зависимость, NS на CF.
- [ ] **Удалить старый workaround `--network app-network`** из любых
  CI-скриптов / runbook'ов, если он там был. Теперь не нужен:
  `docker compose build app` работает на чистой машине.

## 6. Задачи для следующего агента

Если это финал текущей цепочки — задач нет. Если orchestrator продолжает:

1. После применения MinIO policy на проде — попросить QA-агента
   проверить регрессом все страницы с изображениями (главная,
   портфолио, карточки товаров) — убедиться, что картинки грузятся.
2. После применения Caddy rate-limit — попросить tester'а прогнать
   curl-цикл из `infra/caddy/README.md` раздел «Проверка», убедиться
   что `/admin/login` блокируется на 11-м запросе и webhook CDEK
   не получает 429 даже при 50 запросах.
3. (Опц) `code-reviewer` может пройтись по новым `force-dynamic`
   декораторам — убедиться, что я не упустил какую-то страницу с CMS-fetch.

## 7. Контекст для следующего агента

- `CLAUDE.md` — раздел «Хостинг», «Деплой» в WORK/1clin
- `c:/Users/pup/Desktop/2x2/2x2-shop/infra/minio/README.md`
- `c:/Users/pup/Desktop/2x2/2x2-shop/infra/caddy/README.md`
- Этот файл (`agents/handoffs/security-and-build-fixes-2026-04-25-from-devops.md`)
- Коммиты: `4e89817`, `d5e0d66`, `6be3f5d` — каждый делает одну задачу.

## 8. Команды для верификации каждого пункта

### Задача 1 (MinIO)

```bash
# На VPS:
ssh root@130.49.129.65 "cd /root/2x2-shop && git pull && docker compose up -d minio-init"
ssh root@130.49.129.65 "docker compose exec minio mc anonymous get-json local/2x2-media"
# Ожидание: JSON с одним s3:GetObject statement, без s3:ListBucket

# С локального PC:
curl -i https://erfgv.website/2x2-media/
# Ожидание: HTTP/2 403 + <Code>AccessDenied</Code>

curl -I https://erfgv.website/2x2-media/<имя-реального-файла-из-админки>
# Ожидание: HTTP/2 200, Content-Type: image/<...>
```

### Задача 2 (Caddy rate-limit)

```bash
# На VPS:
ssh root@130.49.129.65
cd /root/2x2-shop && git pull
# Подменить в docker-compose.yml: image: caddy:2.10-alpine →
# build: { context: ./infra/caddy, dockerfile: Dockerfile }
# И ./Caddyfile → ./infra/caddy/Caddyfile (в volumes сервиса caddy)
docker compose build caddy
docker compose up -d caddy
docker compose logs --tail=50 caddy | grep "serving initial configuration"

# С локального PC:
for i in $(seq 1 11); do
  curl -s -o /dev/null -w "%{http_code}\n" -X POST https://erfgv.website/admin/login \
    -d "email=t@t.com&password=wrong"
done
# Ожидание: первые 10 — любой код кроме 429, 11-й — 429
```

### Задача 3 (Docker build network)

```bash
# Локально или на VPS — без --network workaround:
cd c:/Users/pup/Desktop/2x2/2x2-shop
docker compose build app
# Ожидание: build завершается за <3 минуты, без зависаний на "Generating static pages"

# Локально без Docker:
DATABASE_URL="postgres://placeholder:placeholder@127.0.0.1:5432/placeholder" \
NEXT_PUBLIC_SITE_URL="https://erfgv.website" \
pnpm build
# Ожидание: ✓ Compiled successfully, ✓ Generating static pages (13/13) in <500ms,
# все routes помечены ƒ Dynamic (кроме static иконок и sitemap.xml).
```
