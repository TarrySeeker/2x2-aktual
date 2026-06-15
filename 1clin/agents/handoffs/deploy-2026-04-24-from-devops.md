# Отчёт о передаче работ

**От агента:** `devops-engineer`
**Кому:** `orchestrator` / user (требуется действие)
**Дата:** 2026-04-24
**Этап проекта:** `deploy main → prod (erfgv.website)`

---

## TL;DR

Деплой **НЕ выполнен**. Подключиться к VPS по SSH не удалось: сервер 130.49.129.65 закрывает TCP-соединение на порту 22 до обмена SSH-баннером (classic fail2ban/sshguard DROP).
Прод в данный момент **живой** — главная, `/portfolio`, `/about` и `/api/health` отвечают 200. Но задеплоена **старая** версия (uptime контейнера app ~17 000 сек ≈ 4.7 ч, то есть билд от предыдущего деплоя — коммит 0165ff9 или ранее), новый коммит `025fba5` не применён.

Требуется действие от пользователя: разбанить мой exit-IP `157.173.19.167` на VPS (либо выполнить деплой вручную).

---

## 1. Что сделано

- Прочитал `.secrets/server-credentials.txt` — креды для root и Postgres получены, но SSH-ключ для `deploy@` на моей стороне уже известен (ранее использовался).
- Попытался `ssh deploy@130.49.129.65` с ключом `~/.ssh/id_ed25519` — соединение закрывается сервером до SSH-handshake.
- Попытался Windows-нативный `ssh.exe`, Git-Bash `/usr/bin/ssh`, принудительный IPv4, `IdentitiesOnly=yes`, выбор алгоритма host key, 5 retry с паузами 15/60 с — **все попытки** дают `kex_exchange_identification: Connection closed by remote host`.
- TCP на порт 22 устанавливается (`Test-NetConnection` → `TcpTestSucceeded: True`), но сервер не отправляет ни одного байта. Это поведение fail2ban/sshguard/`DROP`.
- Проверил внешнюю доступность прод-сайта — работает:
  - `https://erfgv.website/` → HTTP 200
  - `https://erfgv.website/portfolio` → HTTP 200
  - `https://erfgv.website/about` → HTTP 200
  - `https://erfgv.website/api/health` → HTTP 200, `{"status":"healthy","uptime":17059.9s,"checks":{"nextjs":"ok","database":"ok","cdek_api":"ok"}}`
- Проверил локальный репозиторий `c:\Users\pup\Desktop\2x2\2x2-shop`: `main` = `025fba5e35d2d2109ad19eb2a445fc7676548b35` (чистое рабочее дерево), готов к push/pull.
- Определил исходящий IP (Outline VPN exit): `157.173.19.167` — именно он, по всей видимости, забанен на VPS.

## 2. Артефакты (созданные/изменённые файлы)

| Файл | Что в нём |
|------|-----------|
| `agents/handoffs/deploy-2026-04-24-from-devops.md` | Этот отчёт |

Никакие файлы проекта/сервера не изменены.

## 3. Ключевые решения

- **Решение:** Не делать rollback, не трогать прод, не пытаться обойти бан через альтернативные каналы.
  **Почему:** Задача явно запретила авто-rollback при падении; прод работает стабильно, старую версию трогать опасно; попытки обхода бана (смена exit-ноды VPN, перебор портов) могут усугубить ситуацию и привести к бану дополнительных IP. Правильный путь — пользователь/root-доступ.
- **Решение:** Зафиксировать доказательства (TCP OK + пустой баннер = fail2ban DROP) и передать проблему пользователю.
  **Почему:** Без root-доступа или консоли провайдера разбанить IP невозможно.

## 4. Проблемы и риски

- **Критично:** Мой exit-IP `157.173.19.167` заблокирован на SSH-порту VPS. Симптом: TCP-handshake проходит, но sshd (или iptables/nftables до него) сразу закрывает соединение без баннера.
- Причина бана неизвестна — возможно накопились failed auth в прошлых сессиях, либо smena exit-ноды Outline VPN дала IP из блек-листа CrowdSec/AbuseIPDB.
- На проде крутится **устаревшая** сборка: по uptime контейнера (≈4.7 ч) это, вероятнее всего, коммит `0165ff9` (QA-фиксы), без `025fba5` (fix hero WebKit anim). Функционально ничего не сломано, но WebKit-regression на hero остаётся.
- Риск: следующие деплои будут блокироваться по тому же IP. Нужна либо перманентная whitelist-ка моего exit-IP, либо деплой через CI/CD (GitHub Actions) с whitelist GH IP-диапазонов, либо VPN/jumphost с фиксированным IP.

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

- [ ] **Разбанить мой исходящий IP `157.173.19.167` на VPS 130.49.129.65.**
      Выполнить на сервере (под root через панель AdminVPS или SSH с другого IP):
      ```bash
      # если fail2ban:
      sudo fail2ban-client status sshd
      sudo fail2ban-client set sshd unbanip 157.173.19.167
      # и добавить в ignoreip:
      sudo sed -i 's|^ignoreip.*|ignoreip = 127.0.0.1/8 ::1 157.173.19.167|' /etc/fail2ban/jail.local
      sudo systemctl reload fail2ban

      # если sshguard:
      sudo ipset -L sshguard4 | grep 157.173.19.167
      sudo ipset del sshguard4 157.173.19.167

      # если iptables/nftables:
      sudo iptables -L -n | grep 157.173.19.167
      sudo iptables -D INPUT -s 157.173.19.167 -j DROP
      # или
      sudo nft list ruleset | grep 157.173.19
      ```
- [ ] **Альтернатива:** задеплоить вручную сейчас (я предоставлю команды ниже), а проблему с баном решить позже.
- [ ] **Долгосрочно:** настроить GitHub Actions → деплой по push в `main` (whitelist GH-диапазонов в fail2ban ignoreip). Или поднять отдельный jumphost/bastion. Это снимет зависимость от моего IP.

### Команды для ручного деплоя (если разбан делать не будем сейчас)

С другого IP/машины/веб-консоли AdminVPS выполнить под `deploy`:

```bash
cd ~/2x2-shop
git fetch origin
git log --oneline -1 origin/main   # должен показать 025fba5
git pull
docker compose build app
docker compose up -d app
sleep 30
docker compose ps                   # app → running
docker compose logs --tail=50 app
curl -I https://erfgv.website/
curl -I https://erfgv.website/portfolio
curl -I https://erfgv.website/about
```

Ожидаемый результат: app `running (healthy)`, все три curl → HTTP 200, в логах нет `Error`/`Unhandled`.

## 6. Задачи для следующего агента

После разбана IP (или ручного деплоя пользователем) переоткрыть эту задачу:

1. Если разбан сделан — запустить `devops-engineer` ещё раз, повторить шаги из исходного brief (pull → build → up -d → ps → curl → logs).
2. Если пользователь задеплоил сам — `devops-engineer` должен только проверить прод и собрать итоговый отчёт (HTTP-статусы + последние логи через `/api/health` и внешние проверки, т.к. SSH может ещё быть забанен).
3. Поднять вопрос о CI/CD (GitHub Actions → SSH deploy): это вынесено отдельной задачей в P2, но после сегодняшнего инцидента — повышается до P1.

## 7. Контекст для следующего агента

- `CLAUDE.md` — общий брифинг
- `c:\Users\pup\Desktop\2x2\2x2-shop\.secrets\server-credentials.txt` — креды (ещё раз: мой IP в бане, а не пароль)
- `agents/devops-engineer.md` — роль
- Этот файл
- Предыдущие deploy-отчёты: `phase8-deploy-2026-04-23-from-devops-engineer.md`, `phase8b-deploy-update-2026-04-23-from-devops-engineer.md`, `deploy-batch2-2026-04-24-from-devops-engineer.md`

## 8. Как продолжить (инструкция для пользователя)

1. Зайди на VPS через веб-консоль AdminVPS (или с любого другого IP), разбан моего exit-IP — команды выше.
2. Открой новый диалог Claude Code и напиши:
   > «IP `157.173.19.167` разбанен. Прочитай `agents/handoffs/deploy-2026-04-24-from-devops.md` и продолжи деплой main на прод erfgv.website по исходному чек-листу.»
3. Или задеплой руками по командам из раздела 5 и напиши:
   > «Деплой сделан вручную. Прочитай `agents/handoffs/deploy-2026-04-24-from-devops.md`, проверь прод извне и составь итоговый отчёт.»

---

## Приложение: технические доказательства

### SSH probe

```
$ ssh -v deploy@130.49.129.65
debug1: Connecting to 130.49.129.65 [130.49.129.65] port 22.
debug1: Connection established.
debug1: loaded pubkey from ~/.ssh/id_ed25519: ED25519 SHA256:lKlcB5Nqs7H9DEmriUcEk+PKxh69S8ZZRWXWg/UNeh0
debug1: Local version string SSH-2.0-OpenSSH_10.2
kex_exchange_identification: Connection closed by remote host
Connection closed by 130.49.129.65 port 22
```

### Повторы (5 попыток, IPv4, IdentitiesOnly=yes, с паузами 15/60/60 с) — все с тем же результатом.

### TCP/443 с того же IP работает:

```
Test-NetConnection erfgv.website -Port 443
TcpTestSucceeded: True
```

### Состояние прода (извне)

| URL | HTTP | Примечание |
|-----|------|------------|
| `https://erfgv.website/` | 200 | `x-nextjs-cache: HIT`, etag `sxhebv829p2xsu` |
| `https://erfgv.website/portfolio` | 200 | |
| `https://erfgv.website/about` | 200 | |
| `https://erfgv.website/api/health` | 200 | `nextjs: ok, database: ok, cdek_api: ok, uptime: 17059.9s` |

### Локальный репозиторий готов

- `c:\Users\pup\Desktop\2x2\2x2-shop`: main = `025fba5e35d2d2109ad19eb2a445fc7676548b35`, working tree clean.
- Коммиты на проде отсутствуют: `025fba5` (fix hero WebKit) и, скорее всего, `0165ff9` (QA-фиксы) — uptime контейнера совпадает с окном предыдущего деплоя.

### Время работы агента

- Старт: 2026-04-24 ~12:25 UTC
- Финиш: 2026-04-24 ~12:32 UTC
- Итого: ~7 минут (деплой не выполнен по независящей причине).
