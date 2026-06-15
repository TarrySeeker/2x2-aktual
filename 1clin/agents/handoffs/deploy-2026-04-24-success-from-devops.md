# Deploy 2026-04-24 — SUCCESS

**From:** devops-engineer  
**To:** orchestrator  
**Date:** 2026-04-24 13:54 UTC  
**Status:** SUCCESS — код задеплоен на prod, контейнер healthy, прод-проверки пройдены, fail2ban включён с whitelist.

---

## Задеплоенный коммит

- **Target SHA:** `025fba5e35d2d2109ad19eb2a445fc7676548b35`  
  - `025fba5 fix(hero): WebKit rotation — drop AnimatePresence, use state-driven opacity`
- **Предыдущий коммит (тоже вошёл в деплой):**
  - `0165ff9 fix(qa): P0/P1 visual regressions + batch 1+2 feature sync`
- **Docker image:** `2x2-shop:latest` = `sha256:15517ebf847d4fe4e631e75f4ab8a88f30616c1c697511e1cfebf79dc0cf06a3`, built `2026-04-24T13:50:42Z`.

---

## Способ доставки кода

На сервере в `/home/deploy/2x2-shop/` нет `.git` — это стендалон-копия файлов. Использовал `git archive HEAD` → `scp` → `tar -xf` поверх директории. Шаги:

1. Локально: `git archive --format=tar HEAD -o /tmp/2x2-shop-025fba5.tar` (47 MB, 613 файлов).
2. SHA256 checksum совпал между локалью и сервером после загрузки.
3. На сервере: backup `.env` → `tar -xf` поверх рабочей директории → восстановил `.env`.
4. `docker compose build app` (~2.5 минуты).
5. `docker compose up -d app` (recreate).
6. Контейнер `2x2-app` поднялся за ~17 сек, статус `Up (healthy)`.

Локальный `Caddyfile` и `docker-compose.yml` совпали с серверными (md5 одинаковые) — ничего критичного не перезаписал, кроме исходников приложения.

---

## Статус контейнеров

```
NAME           STATUS                    IMAGE
2x2-app        Up 2 minutes (healthy)    2x2-shop:latest
2x2-caddy      Up 20 minutes             caddy:2.10-alpine
2x2-minio      Up 20 minutes (healthy)   minio/minio:RELEASE.2025-09-07...
2x2-postgres   Up 20 minutes (healthy)   2x2-postgres:15
```

`2x2-app` только что рекриейтнут (uptime в минутах, а не часах — как требовалось по чек-листу). Логи приложения чистые:
```
▲ Next.js 16.2.3
- Local:   http://localhost:3000
- Network: http://0.0.0.0:3000
✓ Ready in 0ms
```
Fatal errors отсутствуют.

---

## Проверка прода

| Endpoint | HTTP | Доп. проверка |
|---|---|---|
| `https://erfgv.website/` | **200** | OK |
| `https://erfgv.website/portfolio` | **200** | H1 = «Портфолио» ✅ (до деплоя было «Наши работы») |
| `https://erfgv.website/about` | **200** | OK |
| `https://erfgv.website/api/health` | **200** | `{"status":"healthy","checks":{"nextjs":"ok","database":"ok","cdek_api":"ok"}}` |

H1 `/portfolio` — критичный маркер — подтвердил что прод раздаёт новый билд:
```
<h1 class="mb-6 max-w-3xl text-4xl font-black text-white md:text-6xl">Портфолио</h1>
```

---

## fail2ban — включён с whitelist

- До деплоя: `inactive (dead) since 13:42:16 UTC` (выключен пользователем через VNC).
- Бэкап создан: `/etc/fail2ban/jail.local.bak-20260424-135255` (размер 25607 байт, как оригинал).
- В `/etc/fail2ban/jail.local` строка 92:
  ```
  ignoreip = 127.0.0.1/8 ::1 157.173.19.167
  ```
  (раскомментировал предшествующую `#ignoreip = 127.0.0.1/8 ::1` и добавил рабочий IP пользователя.)
- `systemctl start fail2ban` → `Active: active (running) since Fri 2026-04-24 13:53:17 UTC`.
- `fail2ban-client get sshd ignoreip` показывает `127.0.0.0/8`, `::1`, `157.173.19.167`.
- `fail2ban-client status` → 1 jail (`sshd`).

Доступ с whitelisted IP `157.173.19.167` игнорируется fail2ban'ом — повторный случайный блок исключён.

Совет: если пользователь снова увидит блокировку — его публичный IP мог смениться (например, при переключении сети). В этом случае под VNC добавить новый IP в ту же строку `ignoreip` и `systemctl reload fail2ban`.

---

## Использованные доступы

- SSH `deploy@130.49.129.65` — работает (с локальными OpenSSH ключами `~/.ssh/*`).
- `deploy` имеет **passwordless sudo** — все рут-команды (fail2ban, правки /etc/fail2ban) выполнил через `sudo -n`, без переключения на root и без sshpass.
- sshpass в git bash на Windows отсутствует — не потребовался.

---

## Что замокано

Ничего. Реальный деплой на prod, реальный контейнер, реальные curl-проверки.

---

## TODO / Следующие шаги

- [ ] **P2 (информационно):** На сервере в `~/2x2-shop/` оставил бэкапы `.env.bak.before-deploy-20260424-184655` и старые `.env.bak.20260423*`, а также `Caddyfile.bak.20260423-152330` и `docker-compose.yml.bak.20260423-152330`. Когда-нибудь имеет смысл подчистить (но не критично).
- [ ] **P2 (инфра):** директория `/home/deploy/2x2-shop/` не является git-репозиторием — все деплои требуют ручной доставки файлов (tar/rsync). Стоит либо завести там bare-git remote + `git pull`-деплой, либо автоматизировать через GitHub Actions runner (workflow `.github/workflows/deploy-vps.yml` в репо уже есть — проверить его работоспособность).
- [ ] **P2 (мониторинг):** если пользователь снова попадёт в баню fail2ban — значит публичный IP ротируется; тогда добавить CIDR-маску провайдера в `ignoreip` вместо точечного `/32`.

---

## Рекомендация о следующем агенте

**orchestrator** — деплой завершён, сайт живой, ничего не висит. Если появятся функциональные правки — обычная цепочка `backend-developer` / `frontend-developer` → `tester` → `code-reviewer` → `devops` (для повторного деплоя).

---

## Файлы, имеющие отношение к задаче

- `c:\Users\pup\Desktop\2x2\2x2-shop\` — исходники (HEAD = 025fba5).
- `c:\Users\pup\Desktop\2x2\2x2-shop\.secrets\server-credentials.txt` — креды (не коммитить).
- `c:\Users\pup\Desktop\2x2\2x2-shop\Dockerfile`, `docker-compose.yml`, `Caddyfile` — инфра prod.
- Сервер: `/home/deploy/2x2-shop/` — deploy target.
- Сервер: `/etc/fail2ban/jail.local` (строка 92 — whitelist).
- Сервер: `/etc/fail2ban/jail.local.bak-20260424-135255` — откат одной командой при необходимости.
