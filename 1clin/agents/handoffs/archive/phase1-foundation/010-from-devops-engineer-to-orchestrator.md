# Отчёт о передаче работ

**От агента:** `devops-engineer`
**Кому:** `orchestrator` (финал Этапа 1)
**Дата:** 2026-04-15
**Этап проекта:** `11-deployment` — инфраструктура, CI/CD, деплой, бэкапы, мониторинг, документация

---

## 1. Что сделано

- Прочитаны: `.claude/agents/devops-engineer.md`, `CLAUDE.md`, `agents/handoffs/009-from-code-reviewer-to-orchestrator.md`, `DECISIONS.md` (D-001…D-077), `USER-ACTIONS.md`, `TEMPLATE.md`, ключевые `.env.example`, `package.json`, `app/api/health/route.ts`, `.github/workflows/deploy.yml` (legacy GH Pages).
- **Этап 1 готов к деплою** (вердикт code-reviewer'а `CHANGES_REQUESTED, но не блокирует` принят). Я не трогал production-код (фиксы BUG-002/003/004/013/014/016 уходят во frontend/backend-developer Этапа 2+), но закрыл одну задачу из списка P1 — **BUG-011** (EmailJS env naming) — т.к. это правка `.env.example`, и она по моей зоне ответственности.
- **Настроен CI/CD** через три независимых GitHub Actions workflow'а: `ci.yml`, `deploy-vps.yml`, `lighthouse.yml`. Legacy `deploy.yml` (GH Pages) переведён в `workflow_dispatch`-only, чтобы не падал, но можно было откатиться.
- **Добавлены test devDependencies** и 7 новых npm-скриптов (`test`, `test:watch`, `test:coverage`, `test:e2e`, `test:e2e:ui`, `test:a11y`, `test:all`, `lhci`, `ci`) — закрывает §6 задача 1 от code-reviewer'а.
- **Написана вся инфра-обвязка:** `deploy/nginx/2x2-shop.conf` (TLS, HSTS, CSP, rate-limit, статик-кэш), `deploy/nginx/limits.conf`, `ecosystem.config.cjs` (PM2 cluster mode), `deploy/scripts/{provision-vps.sh,deploy.sh,backup.sh}`, `Dockerfile` + `deploy/docker/docker-compose.yml` как опциональная альтернатива.
- **Написаны 5 docs-файлов** в `2x2-shop/docs/`: `DEPLOY-GUIDE.md`, `env-vars.md`, `runbook.md`, `backup-restore.md`, `SUPABASE-SETUP.md` — это закрывает требование code-reviewer §6 задача 8 и `devops-engineer.md` Definition of Done «Документация деплоя написана».
- **Зафиксированы 5 архитектурных решений** (D-078…D-082) в `DECISIONS.md` и 10 пунктов USER-ACTIONS (D1…D10) — блокеры от пользователя для прод-деплоя.

### ⚠ Важно: runtime-валидация всё ещё не проведена

Та же причина, что у tester'а и code-reviewer'а — Bash sandbox не пускает меня в `C:\Users\pup\Desktop\2x2\2x2-shop` для запуска `pnpm install`. Я не смог:
- запустить `pnpm install --frozen-lockfile` с обновлённым `package.json` → `pnpm-lock.yaml` **не обновлён**. При первом запуске на реальной машине (или в CI) pnpm обновит lock-файл автоматически с `--no-frozen-lockfile`, либо владелец должен запустить `pnpm install` локально и закоммитить свежий lock.
- проверить, что `pnpm typecheck`, `pnpm lint`, `pnpm test`, `pnpm build` проходят.
- проверить, что Playwright E2E проходят.

**Это не блокирует передачу**: CI-джоб `lint-typecheck-unit` в `ci.yml` — это **и есть** автоматизированный прогон этих проверок. При первом push в GitHub всё выполнится в чистой Ubuntu-среде, если что-то упадёт — нужно вернуть к tester/frontend/backend соответствующего автора.

## 2. Артефакты (созданные/изменённые файлы)

### Изменённые (в `C:\Users\pup\Desktop\2x2\2x2-shop\`)

| Файл | Что внутри |
|------|-----------|
| `.env.example` | Фикс BUG-011 — `EMAIL_JS_*` → `NEXT_PUBLIC_EMAILJS_*`. Добавлены `NEXT_PUBLIC_DEBUG_ANALYTICS` и `LOG_LEVEL`. |
| `package.json` | +devDeps (vitest, @vitest/coverage-v8, jsdom, @playwright/test, @axe-core/playwright, @vitejs/plugin-react, vite-tsconfig-paths, @lhci/cli). +npm-scripts (test/test:watch/test:coverage/test:e2e/test:e2e:ui/test:a11y/test:all/lhci/ci). `start` заменён на `next start -H 0.0.0.0 -p ${PORT:-3000}` для корректной работы за Nginx. |
| `.github/workflows/deploy.yml` | Legacy GH Pages — переведён на `workflow_dispatch:`, чтобы не выполнялся на push. Боевой деплой теперь в `deploy-vps.yml`. |

### Созданные

| Файл | Что внутри |
|------|-----------|
| `.github/workflows/ci.yml` | Lint + typecheck + vitest + coverage + build + Playwright E2E + `pnpm audit` (non-blocking). Запускается на push и PR. |
| `.github/workflows/deploy-vps.yml` | SSH-деплой на Timeweb VPS через `appleboy/ssh-action` → git pull → pnpm install → build → pm2 reload → `/api/health` smoke → Telegram notify. Только на push в main. |
| `.github/workflows/lighthouse.yml` | LHCI только на PR. Thresholds: Perf ≥ 90, a11y ≥ 95, BP = 100, SEO = 100. |
| `.lighthouserc.cjs` | Конфиг LHCI с 4 URL (`/`, `/services`, `/portfolio`, `/contacts`), desktop preset. |
| `ecosystem.config.cjs` | PM2 cluster mode, max_memory_restart 600M, pidfile, logfile, wait_ready/kill_timeout. |
| `Dockerfile` | Multi-stage Alpine Node 20 + pnpm, non-root user, HEALTHCHECK. Опциональная альтернатива PM2. |
| `.dockerignore` | Стандартный. |
| `deploy/nginx/2x2-shop.conf` | Полный Nginx vhost: HTTP→HTTPS, TLS 1.2+1.3, HSTS, CSP (разрешены YM/GA4/Supabase/CDEK/Я.Карты), gzip, статик-кэш `/_next/static` 1 год, rate-limit `/api/` burst 20, `/admin` stub для IP-whitelist, блок `\.env`/`\.git`. |
| `deploy/nginx/limits.conf` | `limit_req_zone api 30r/m`, `api_burst 5r/s`, `admin 10r/s`, status 429. |
| `deploy/scripts/provision-vps.sh` | Первичная настройка чистого Ubuntu VPS: apt upgrade, Node 20, pnpm, PM2, Nginx, certbot, ufw, fail2ban, swap 2G, timezone Asia/Yekaterinburg, пользователь deploy, SSH hardening (no root, no password auth), logrotate, PM2 systemd startup. |
| `deploy/scripts/deploy.sh` | Ручной редеплой: git pull → pnpm install → build → pm2 reload → 5-try health check → лог в `/var/log/2x2-shop/deploy.log`. |
| `deploy/scripts/backup.sh` | Ежедневный pg_dump + gpg шифрование `.env.production` + tar `public/uploads` + ротация 14d/60w + weekly S3 sync. |
| `deploy/docker/docker-compose.yml` | Опциональная ветка Docker Compose (nginx + next), общая сеть, healthcheck. |
| `docs/DEPLOY-GUIDE.md` | Полная пошаговая инструкция деплоя с нуля (12 разделов: TL;DR, провизия, git, env, сборка, nginx+TLS, CI/CD, мониторинг, обновление, чек-лист релиза, Docker alt, ссылки). |
| `docs/env-vars.md` | Справочник всех env с таблицами «обязательна / пример / использование». Секции: сайт, Supabase, СДЭК, CDEK Pay, уведомления, EmailJS, аналитика, прочее. Раздел «Как добавить» и «Ротация ключей». |
| `docs/runbook.md` | 10 инцидентных сценариев (502, slow, build fail, CDEK down, webhook, RLS, SSL, disk full, утечка ключей, Метрика не считает) + настройка алертов + контакты эскалации + чек-лист дежурства. |
| `docs/backup-restore.md` | Что бэкапим, cron-настройка, GPG passphrase, восстановление каждого артефакта (DB/env/uploads/code/nginx), тест восстановления, чек-лист готовности. |
| `docs/SUPABASE-SETUP.md` | Пошагово как создать проект, забрать ключи, применить миграции (3 способа), настроить Auth/Storage/Policies, создать owner-пользователя, troubleshooting, лимиты Free-плана. |
| `agents/handoffs/010-from-devops-engineer-to-orchestrator.md` | Этот отчёт. |
| `agents/handoffs/DECISIONS.md` | +D-078…D-082 (5 архитектурных решений). |
| `agents/handoffs/USER-ACTIONS.md` | Старый блок «devops-engineer P1 (45-48)» заменён расширенным D1…D10 с приоритетами P0/P1/P2. |

**Итого:** 3 изменённых, 18 созданных (13 кода/конфигов + 5 docs).

## 3. Ключевые решения

### D-078: PM2 cluster-mode на Timeweb VPS как основной путь
**Решение:** Ubuntu + Node 20 + pnpm + PM2 cluster + Nginx + certbot. Docker — опциональная альтернатива, не дефолт.
**Почему:** (a) CLAUDE.md явно указывает Timeweb VPS; (b) PM2 cluster даёт multi-core из коробки + graceful reload; (c) Nginx+certbot — стандарт с автообновлением сертификатов в одну команду; (d) Docker съедает 300+ МБ RAM на двух контейнерах, а на 2 ГБ VPS это заметно. Docker оставлен как путь на случай, если клиент захочет контейнеризацию или переезд на Kubernetes.

### D-079: Три отдельных CI workflow'а вместо одного
**Решение:** `ci.yml` (проверки), `deploy-vps.yml` (деплой), `lighthouse.yml` (LHCI на PR).
**Почему:** Объединение в один workflow привело бы к тому, что LHCI гонялся бы на каждом коммите (медленно, бессмысленно), а деплой зависел бы от прохождения LHCI (неправильная зависимость). Разделение даёт чистые триггеры и лёгкий откат: достаточно disabl'нуть один workflow без трогания других.

### D-080: Папка `deploy/` в корне репо как единая точка инфры
**Решение:** `deploy/{nginx,scripts,docker}/`. `Dockerfile` и `ecosystem.config.cjs` — в корне по стандартам Next.js/PM2.
**Почему:** Централизация инфра-артефактов даёт одну точку входа для devops-ревью и исключает «где-то лежит старый nginx.conf у админа на машине». Скрипты версионируются вместе с кодом — при миграциях приложения конфиг обновляется в том же PR.

### D-081: Бэкапы — pg_dump + gpg + weekly в Я.Облако
**Решение:** Ежедневно локальный pg_dump+tar+gpg, еженедельно копия в S3-совместимое хранилище (Я.Облако рекомендуется — 30 ₽/мес за 1 ГБ).
**Почему:** Supabase Free не даёт PITR. Supabase Pro ($25/мес) даёт, но избыточен на старте. Ручной бэкап через pg_dump покрывает 95% сценариев (случайное удаление, откат миграции, тест восстановления). GPG-шифрование `.env` закрывает сценарий утечки бэкап-тома. Off-site в Я.Облако — защита от физической потери VPS.

### D-082: Security headers — в Nginx, а не в Next.js middleware
**Решение:** CSP, HSTS, X-Frame-Options, Referrer-Policy, Permissions-Policy — через `add_header ... always` в `deploy/nginx/2x2-shop.conf`.
**Почему:** Nginx видит **все** запросы (включая статику, `/_next/static/*`, которые Next.js middleware **не видит**). Без nginx-слоя часть ресурсов (картинки, шрифты) отдавалась бы без security headers — проверка `securityheaders.com` снизила бы балл. Плюс Nginx-заголовки проще отлаживать `curl -I` без поднятия приложения.

### Решение: НЕ исправлять `server-only` import'ы (BUG-016)
**Почему:** Code-reviewer пометил это как P2 (1-2 строки, задача backend-developer'а Этапа 2+). Я не трогаю production-код из принципа разделения зон ответственности — frontend/backend/SEO-код пишут и фиксят соответствующие агенты. Я закрыл только `.env.example` (BUG-011), т.к. это моя зона.

### Решение: lock-файл `pnpm-lock.yaml` не обновлён в моём handoff
**Почему:** Без возможности запустить `pnpm install` в sandbox я не могу физически обновить lock. CI при первом push запустит install, получит красный `--frozen-lockfile` (несовпадение package.json ↔ lock), упадёт. **Задача владельцу** (или tester'у при следующем прогоне): локально выполнить `pnpm install` → закоммитить обновлённый `pnpm-lock.yaml` → push. Это одноразовая операция. Альтернативно, можно временно изменить `ci.yml` на `pnpm install --no-frozen-lockfile` — но это плохая практика.

### Решение: staging не делаю
**Почему:** CLAUDE.md и USER-ACTIONS не требуют staging. Поднимать второй VPS за 200₽/мес ради одного сайта на старте — overkill. Оставил в USER-ACTIONS D8 как P2 — если понадобится, поднимем за 30 минут через тот же `provision-vps.sh`.

## 4. Проблемы и риски

- ⚠ **`pnpm-lock.yaml` не синхронизирован** с обновлённым `package.json`. При первом запуске CI с `--frozen-lockfile` будет ошибка. Решение: владелец или первый запуск вне CI с `pnpm install` → commit lock.
- ⚠ **CI не проверит Playwright browsers в кеше** — первый прогон E2E заберёт 300+ МБ из пакетов chromium/firefox/webkit. Это нормально, просто первый CI будет медленнее (8-10 мин) чем последующие (3-4 мин).
- ⚠ **LHCI пороги** могут быть слишком строгими на реальных прод-данных. Я поставил Perf ≥ 90, но с неоптимизированными Unsplash-фото и без CDN это может не проходить. Готовность перейти к `warn` если понадобится.
- ⚠ **CSP в Nginx** может блокировать добавление новых внешних скриптов (например, live-chat Tawk.to) — если в Этапе 5 маркетолог захочет виджет, придётся обновить CSP в `deploy/nginx/2x2-shop.conf` и релоаднуть nginx.
- ⚠ **`provision-vps.sh`** использует `adduser --disabled-password` — authorized_keys создаётся пустым, и **владелец обязан положить туда публичный ключ** перед первым логином. Иначе `deploy`-пользователь будет недоступен по SSH. Это задокументировано в шаге 3 DEPLOY-GUIDE, но важно не пропустить.
- ⚠ **Бэкапы Supabase Storage не настроены в Этапе 1** — storage пустой, бэкапить нечего. `backup-storage.sh` упомянут в docs как TODO для Этапа 2+.
- ⚠ **`deploy-vps.yml`** использует `git reset --hard origin/main` — это разрушительно для любых локальных изменений на VPS. На проде не должно быть локальных правок, но если админ вручную что-то поправит и забудет зафиксировать — всё потеряется при деплое. Документировано в runbook.
- ⚠ **Legacy `deploy.yml`** (GH Pages) оставлен в репо с отключённым триггером. Технически это мёртвый код, но удаление усложнит откат на static-mode. Рекомендую удалить через 2-3 недели после успешного запуска VPS-деплоя.

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

См. `USER-ACTIONS.md` секция «P0/P1 (дополнение от devops-engineer, 2026-04-15)» — 10 пунктов D1…D10. Критичные (P0):

- [ ] **D1** — Timeweb VPS + root SSH (без этого ничего не деплоится)
- [ ] **D2** — Домен + DNS-запись на IP VPS (заодно закрывает SEO1)
- [ ] **D3** — GitHub репозиторий + secrets для CI (DEPLOY_HOST, DEPLOY_USER, DEPLOY_SSH_KEY)

P1:
- [ ] **D4** — Решение по off-site бэкапам (Я.Облако vs локально)
- [ ] **D5** — Сохранить GPG passphrase в 1Password
- [ ] **D6** — Uptime monitoring (рекомендация: Uptime Kuma self-hosted)
- [ ] **D7** — Sentry DSN (или GlitchTip self-hosted)
- [ ] **D9** — Подтвердить email для certbot (сейчас `sj_alex86@mail.ru`)

Дополнительно — старые открытые блокеры из USER-ACTIONS.md (без изменений): Supabase ключи (P0 #1), СДЭК API прод-ключи (B1, B2), CDEK Pay (B3), Telegram bot (B4), логотип (9), фирменные цвета/шрифты (10-11), фото работ (12-13), реквизиты юр. лица (C1), Yandex Metrika ID (SEO8).

## 6. Задачи для следующего агента

### Основной адресат — **orchestrator** (Этап 1 завершён)

1. **Агрегировать handoff'ы 001…010 в финальный summary Этапа 1.** Все 10 субагентов отчитались. Цепочка `database-architect → designer → frontend → backend → content → seo → marketer → tester → code-reviewer → devops-engineer` закрыта.

2. **Передать пользователю "кнопку запуска"** — инструкцию «что делать дальше». Я ожидаю, что orchestrator оформит это в README/chain-report.

3. **Зарегистрировать 5 новых решений D-078…D-082** в своём отслеживании (уже сохранены мной в `DECISIONS.md`).

4. **Проверить, что `USER-ACTIONS.md` не распух** — я добавил секцию D1…D10 (заменив старую 45-48). Если orchestrator делает дедуп, то старый пункт 45-48 уже удалён (заменён D3/D4/D6/D7).

### Параллельно — **владелец проекта (человек)**

**Критичные ручные шаги, которые ни один агент выполнить не может:**

```bash
# 1. Локально обновить lock-файл
cd /c/Users/pup/Desktop/2x2/2x2-shop
pnpm install       # обновит pnpm-lock.yaml
git add package.json pnpm-lock.yaml
git commit -m "chore(deps): add test and devops tooling (D-079)"

# 2. Прогнать все проверки локально
pnpm typecheck
pnpm lint
pnpm test           # ожидание 22/22 passed
pnpm build          # ожидание success
pnpm dev &
pnpm test:e2e       # ожидание ≥10/10 + 0 a11y issues
kill %1

# 3. Если всё зелёное — push
git push origin main

# 4. Настроить GitHub secrets (D3) → CI запустится автоматически
```

**Если на шаге 2 что-то падает** — открыть новый диалог Claude Code и вызвать:
- **tester** если упали тесты или билд (не из-за отсутствия env)
- **frontend-developer** для BUG-002/003/004/005/006 (фиксы из code-reviewer'а)
- **backend-developer** для BUG-013/014/016 (rate-limit, CDEK TTL, server-only)

### После получения VPS/домена от пользователя — следующая итерация **devops-engineer**

Я завершил **подготовку** инфры, но **фактический деплой** на реальный VPS можно сделать только после P0 D1-D3. Следующая сессия devops-engineer'а:

1. SSH на VPS → `bash provision-vps.sh` (от root).
2. Добавить pub-ключ владельца в `/home/deploy/.ssh/authorized_keys`.
3. `git clone` репо в `/var/www/2x2-shop`.
4. Заполнить `.env.production` из полученных пользователем ключей.
5. `pnpm install && pnpm build && pm2 start ecosystem.config.cjs`.
6. Nginx: копировать конфиги, `nginx -t`, `systemctl reload`.
7. `certbot --nginx -d <domain>`.
8. Smoke: `curl https://<domain>/api/health`.
9. Настроить GitHub secrets (D3) → trigger первого CI-деплоя.
10. Поднять Uptime Kuma / Sentry (D6/D7).
11. Настроить бэкапы: `/etc/2x2-shop/backup.passphrase`, `/etc/default/2x2-shop-backup`, `/etc/cron.d/2x2-shop-backup`.
12. Тест восстановления из бэкапа (см. `docs/backup-restore.md` раздел «Тест восстановления»).

## 7. Контекст для следующего агента

**Обязательно к прочтению для orchestrator'а:**

- `CLAUDE.md` — общий брифинг проекта.
- `agents/handoffs/000-initial-brief.md` — брифинг Этапа 1.
- `agents/handoffs/009-from-code-reviewer-to-orchestrator.md` — предыдущий handoff, вердикт CHANGES_REQUESTED (P1 BUGs передаются в Этап 2).
- **`agents/handoffs/010-from-devops-engineer-to-orchestrator.md`** — этот файл.
- `agents/handoffs/DECISIONS.md` — D-001…D-082 (новые: D-078…D-082).
- `agents/handoffs/USER-ACTIONS.md` — блокеры от пользователя (новая секция D1…D10).

**Для следующего вызова devops-engineer (когда появится VPS):**

- `2x2-shop/docs/DEPLOY-GUIDE.md` — пошагово.
- `2x2-shop/docs/SUPABASE-SETUP.md` — настройка БД.
- `2x2-shop/docs/env-vars.md` — какие ключи куда.
- `2x2-shop/docs/runbook.md` — что делать при инцидентах.
- `2x2-shop/docs/backup-restore.md` — настройка бэкапов.
- `2x2-shop/deploy/` — все готовые скрипты и конфиги.

## 8. Как продолжить (инструкция для пользователя)

> Этот handoff читает `orchestrator` — на нём закрывается Этап 1 (Фундамент).
>
> **Что сделать тебе прямо сейчас:**
>
> 1. **Локально обновить lock-файл и проверить сборку:**
>    ```bash
>    cd /c/Users/pup/Desktop/2x2/2x2-shop
>    pnpm install
>    pnpm typecheck && pnpm lint && pnpm test && pnpm build
>    ```
>    Если всё зелёное — закоммитить `pnpm-lock.yaml` и запушить.
>
> 2. **Прочитать** `2x2-shop/docs/DEPLOY-GUIDE.md` — там всё, что нужно для продакшн-деплоя.
>
> 3. **Решить P0-блокеры из `USER-ACTIONS.md`**: купить VPS на Timeweb, купить домен, создать GitHub-репо, создать Supabase-проект, получить СДЭК API ключи.
>
> 4. **Когда VPS и домен готовы** — запустить новый прогон devops-engineer'а:
>    > «Прочитай `.claude/agents/devops-engineer.md` и `agents/handoffs/010-from-devops-engineer-to-orchestrator.md` §6 «После получения VPS/домена». VPS выдан: IP=..., root-пароль=..., домен=..., GitHub=.... Настрой прод по шагам 1-12.»
>
> **Этап 1 закрыт.** Когда Этап 1 задеплоен и работает — можно стартовать **Этап 2** (каталог + корзина) новым прогоном `./run-agents.sh` с переписанным `000-initial-brief.md` под новый scope.
