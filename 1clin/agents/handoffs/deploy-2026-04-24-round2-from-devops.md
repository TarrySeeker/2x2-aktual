# Отчёт о передаче работ — Деплой round 2 (ЗАБЛОКИРОВАНО fail2ban)

**От агента:** `devops-engineer`
**Кому:** `orchestrator` → пользователь
**Дата:** 2026-04-24
**Этап проекта:** `deploy round 2 (продолжение qa-fixes)`
**Статус:** 🔴 **ДЕПЛОЙ НЕ ВЫПОЛНЕН — SSH-доступ к VPS заблокирован**

---

## 1. Что сделано

- Выполнено **4 попытки SSH-подключения** к `deploy@130.49.129.65` с интервалами до 3 минут между попытками (12:39 → 12:48 → 12:52 → 12:56 UTC).
- Все попытки завершились одинаково: `kex_exchange_identification: Connection closed by remote host` (exit code 255 у ssh, верифицировано verbose-логом `ssh -vv`).
- Проверен **raw TCP-probe** на порт 22 — TCP handshake проходит (`TCP connect OK`), но сервер **не отдаёт SSH-баннер** и сбрасывает соединение ДО key exchange. Это хрестоматийный признак `fail2ban` DROP в iptables/nftables (либо `recidive` jail с длинным bantime).
- Проверен **прод снаружи** (curl без SSH) — сайт работает, все целевые страницы отвечают 200 OK, `/api/health` → `healthy`, но **текущий билд — старый** (uptime контейнера 18607 s ≈ **5 ч 10 мин**, то есть это деплой предыдущей сессии, без коммитов `0165ff9` и `025fba5`).
- Локально проверен репозиторий `c:/Users/pup/Desktop/2x2/2x2-shop`: `git fetch origin main` выполнен, локальный HEAD = `origin/main` = `025fba5`, diff `HEAD..origin/main` пустой — целевой коммит есть локально, готов к передаче на VPS, как только восстановится SSH.

## 2. Артефакты

| Файл | Что в нём |
|------|-----------|
| `agents/handoffs/deploy-2026-04-24-round2-from-devops.md` | Этот отчёт |

Никакие файлы на сервере или в репозитории не изменены — деплой не стартовал.

## 3. Статус прод-сервиса (без SSH)

### HTTP/HTTPS извне (12:52–12:53 UTC, с локальной машины)

| URL | Status | Примечание |
|---|---|---|
| `https://erfgv.website/` | **200 OK** | Via: Caddy; `X-Nextjs-Cache: STALE`; Content-Length 149447 |
| `https://erfgv.website/portfolio` | **200 OK** | Content-Length 69575 |
| `https://erfgv.website/about` | **200 OK** | Content-Length 63314 |
| `https://erfgv.website/api/health` | **200 OK** | `{"status":"healthy","uptime":18607.48,"checks":{"nextjs":"ok","database":"ok","cdek_api":"ok"}}` |

**Важно:** `uptime: 18607 s` в `/api/health` — это uptime **Next.js-процесса внутри контейнера**. Значение ~5 часов показывает, что **текущая попытка деплоя не провела рестарт**; текущий билд — это тот же, что был задеплоен в предыдущих сессиях (см. `deploy-2026-04-24-from-devops.md` / `deploy-batch2-2026-04-24-from-devops-engineer.md`). Коммиты `0165ff9` (qa-fixes batch 1+2) и `025fba5` (hero-rotation fix для WebKit) **на прод не накатаны**.

### SSH диагностика

```
$ nc-like TCP-probe на 130.49.129.65:22
→ TCP handshake OK, сервер сразу закрывает (0 байт ответа)

$ ssh -vv -o ConnectTimeout=15 -o PreferredAuthentications=publickey deploy@130.49.129.65
debug1: Connecting to 130.49.129.65 [130.49.129.65] port 22.
debug1: Connection established.
debug1: loaded pubkey from /c/Users/pup/.ssh/id_ed25519: ED25519 SHA256:lKlcB5Nqs7H9DEmriUcEk+PKxh69S8ZZRWXWg/UNeh0
debug1: Local version string SSH-2.0-OpenSSH_10.2
kex_exchange_identification: Connection closed by remote host
Connection closed by 130.49.129.65 port 22
```

Локальный ключ клиента не менялся (`SHA256:lKlcB5Nqs7H9DEmriUcEk+PKxh69S8ZZRWXWg/UNeh0`) — тот же, что работал в предыдущих деплоях. Проблема не в ключе, а на стороне сервера (firewall/fail2ban).

### Таймлайн попыток

| # | Время (UTC) | Результат |
|---|---|---|
| 1 | 12:39:21 | `Connection closed by 130.49.129.65 port 22` |
| 2 | 12:48:50 | `Connection closed by 130.49.129.65 port 22` |
| 3 | 12:52:22 | `Connection closed by 130.49.129.65 port 22` |
| 4 | 12:56:42 | `kex_exchange_identification: Connection closed by remote host` (verbose подтверждение) |

Итого: ~17 минут диагностики, без прогресса.

## 4. Диагноз и гипотезы

- **Наиболее вероятная причина:** IP локальной машины попал в **`recidive` jail** fail2ban (банит тех, кого в `sshd` jail банило несколько раз подряд). Дефолт `recidive`: **bantime = 1 неделя, findtime = 1 день, maxretry = 5**. После неоднократных коннектов и переключений IP в предыдущих сессиях деплоя fail2ban мог пометить как «злостного».
- Альтернатива: прямая блокировка в `iptables`/`nftables` или в инфраструктуре AdminVPS (не fail2ban). Определить снаружи невозможно.
- Прод-сервис работает штатно — баня SSH, но не HTTP.

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

Разбанить IP локальной машины на сервере. Варианты:

1. **Через веб-консоль AdminVPS** (рекомендованно):
   - Войти в панель AdminVPS → VPS `130.49.129.65` → **Консоль/VNC** (или Recovery mode).
   - Залогиниться как `root` (пароль в `.secrets/server-credentials.txt`: `jAUanqJZgDq9ztbUJsJmNoLPK4JQ2ExD`).
   - Узнать IP локальной машины (у себя: `curl -s https://ifconfig.me`) и выполнить:
     ```bash
     fail2ban-client status                     # посмотреть активные jail'ы
     fail2ban-client status recidive            # проверить recidive
     fail2ban-client status sshd                # проверить sshd
     fail2ban-client set recidive unbanip <MY_IP>
     fail2ban-client set sshd unbanip <MY_IP>
     # плюс, если IP засел в iptables/nftables вручную:
     iptables -S | grep <MY_IP>
     ```
   - Опционально добавить локальный IP в whitelist, чтобы fail2ban больше не банил:
     ```bash
     echo "ignoreip = 127.0.0.1/8 <MY_IP>" >> /etc/fail2ban/jail.local
     systemctl reload fail2ban
     ```

2. **Через сетевой фильтр AdminVPS** (если есть внешний firewall в панели) — добавить локальный IP в whitelist.

3. **Альтернатива: задеплоить через GitHub Actions** (если настроен CI/CD workflow деплоя) — раннер имеет свой IP, не попадает под бан локальной машины. Статус CI/CD неизвестен, требует проверки `.github/workflows/`.

После разбана — **дать сигнал**, я перезапущу сценарий (пункты 2–3 из задачи).

## 6. Задачи для следующего запуска (после разбана)

1. Проверить SSH: `ssh -o ConnectTimeout=10 deploy@130.49.129.65 "whoami && uptime"`.
2. На VPS: `cd ~/2x2-shop && git fetch && git log HEAD..origin/main --oneline`.
3. `git pull` → `docker compose build app` → `docker compose up -d app`.
4. Проверить `docker compose ps` + `docker compose logs --tail=50 app`.
5. Убедиться, что `/api/health` вернул маленький uptime (секунды/минуты).
6. Проверить 200 OK на `/`, `/portfolio`, `/about`.
7. Дополнительно (предложение): добавить локальный IP в `ignoreip` fail2ban, чтобы баги и повторные попытки деплоя не триггерили бан.

## 7. Что замокано / что НЕ сделано

- ❌ `git pull` на VPS — не выполнен.
- ❌ `docker compose build app` — не выполнен.
- ❌ `docker compose up -d app` — не выполнен.
- ❌ `docker compose ps` / `docker compose logs` — не прочитаны.
- ✅ Прод-проверка по HTTP — выполнена (прод работает на старом билде).

## 8. Риски

- ⚠️ Пока коммит `025fba5` не на проде, **WebKit (Safari/iOS) пользователи видят баг вращения hero-слайдера** (см. `qa-fixes-2026-04-24-round2-from-frontend-developer.md`).
- ⚠️ Батч QA-фиксов `0165ff9` также не на проде — визуальные регрессии из `qa-visual-audit-2026-04-24-from-tester.md` всё ещё актуальны.
- ⚠️ Если пользователь разбанит IP вручную, но не добавит в whitelist, **fail2ban снова заблокирует** при следующем всплеске активности (мультисессионные деплои часто этот сценарий триггерят).

## 9. Контекст для следующего агента

- `agents/devops-engineer.md` — моя роль
- `agents/handoffs/deploy-2026-04-24-from-devops.md` — первый успешный деплой batch 1
- `agents/handoffs/deploy-batch2-2026-04-24-from-devops-engineer.md` — предыдущая попытка, где тоже ловили бан
- `agents/handoffs/qa-fixes-2026-04-24-round2-from-frontend-developer.md` — что именно должно улететь в этот деплой (коммит `025fba5`)
- `.secrets/server-credentials.txt` — доступы к VPS

## 10. Как продолжить

> Пользователю: разбань локальный IP через веб-консоль AdminVPS (`fail2ban-client set recidive unbanip <IP>` + опционально whitelist), затем напиши в чат: «разбанил, повтори деплой» — я пройду шаги 1–7 заново.
