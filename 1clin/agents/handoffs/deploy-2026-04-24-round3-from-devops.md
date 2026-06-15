# Деплой 2026-04-24 — Round 3 — От devops-engineer → orchestrator

**Статус:** ❌ **Деплой не выполнен — SSH полностью заблокирован, в том числе под `root`.**

## TL;DR

- IP `157.173.19.167` (клиентская машина) забанен на VPS `130.49.129.65` на уровне sshd/fail2ban/iptables.
- Бан работает **по исходному IP**, а не по пользователю → ни `root`, ни `deploy` войти не могут.
- TCP-порт 22 открыт (handshake устанавливается), но сервер сразу после получения SSH-версии клиента рвёт соединение: `kex_exchange_identification: Connection closed by remote host`. Это классическая сигнатура правила DROP/REJECT в iptables, применяемого через `fail2ban` recidive/sshd jail.
- Прод работает (HTTPS 443 доступен, главная/portfolio/about отдают HTTP 200). Но **коммит `025fba5` НЕ задеплоен** — uptime контейнера ≈ 19 600 с (≈ 5 ч 27 мин), значит на сервере старая версия.
- Дальнейшие шаги требуют действия пользователя через веб-консоль AdminVPS.

## Диагностика

### 1. Попытка SSH под root

```
$ ssh -o ConnectTimeout=10 -o StrictHostKeyChecking=accept-new root@130.49.129.65
Connection closed by 130.49.129.65 port 22
exit 255
```

### 2. Подробный лог (`ssh -vvv`)

```
debug1: Connecting to 130.49.129.65 [130.49.129.65] port 22.
debug1: Connection established.            ← TCP handshake успех
debug1: Local version string SSH-2.0-OpenSSH_10.2
kex_exchange_identification: Connection closed by remote host
Connection closed by 130.49.129.65 port 22
```

TCP-соединение устанавливается (порт открыт), но сервер закрывает его сразу после того, как клиент шлёт свою SSH-версию — ещё ДО обмена ключами и аутентификации. Это **не** ошибка пароля. Это правило уровня iptables/fail2ban, которое режет конкретно мой IP.

### 3. Альтернативные SSH-порты

```
$ ssh -p 2222 root@130.49.129.65 → Connection timed out during banner exchange
$ ssh -p 2022 root@130.49.129.65 → Connection timed out during banner exchange
```

Эти порты TCP-открываются "в полёте" (видимо через DPI/какой-то anycast-роутер, bash /dev/tcp врёт), но SSH-демонов на них нет. Единственный SSH — на 22, и он меня банит.

### 4. Прод по HTTPS — работает

```
$ curl -I https://erfgv.website/          → 200 OK, Via: 1.1 Caddy
$ curl -I https://erfgv.website/portfolio → 200 OK
$ curl -I https://erfgv.website/about     → 200 OK
$ curl https://erfgv.website/api/health
{"status":"healthy","timestamp":"2026-04-24T13:09:25.565Z","version":"0.1.0",
 "uptime":19592.92,"checks":{"nextjs":"ok","database":"ok","cdek_api":"ok"}}
```

`uptime ≈ 19 593 с` = ~5 ч 27 мин. Значит контейнер Next.js не перезапускался с ~07:42 UTC (≈ 2026-04-24 10:42 MSK). Текущий коммит `025fba5 fix(hero): WebKit rotation` — задеплоен НЕ был. На проде болтается предыдущий билд.

### 5. Сверка паролей

В задании передан root-пароль `FtmYj31KrC8iO07p3U`, а в `c:\Users\pup\Desktop\2x2\2x2-shop\.secrets\server-credentials.txt` лежит `jAUanqJZgDq9ztbUJsJmNoLPK4JQ2ExD` (дата 2026-04-22). Проверить, какой актуальный, не удалось — SSH не пускает до аутентификации. Оба пароля хранятся у пользователя, пусть использует любой рабочий через веб-консоль.

## Что сделано

- ✅ Подтверждено: сайт жив (HTTPS).
- ✅ Зафиксирован мой публичный IP: **`157.173.19.167`**.
- ✅ Сверены локальный HEAD и `origin/main` — оба на `025fba5e35d2d2109ad19eb2a445fc7676548b35`. Репо клиента готов к пулу.
- ❌ Не удалось ни под одним пользователем попасть в SSH → fail2ban, unban, деплой не выполнены.

## Что замокано / НЕ сделано

- Бан моего IP **не снят** (fail2ban-client unban не выполнен).
- `/etc/fail2ban/jail.local` не правился.
- `last -i` не смотрели.
- Коммит `025fba5` **не задеплоен** — `git pull` / `docker compose build` / `docker compose up -d app` не выполнены.
- Смоук-проверка "после деплоя" не выполнена (uptime всё ещё старый).

## Что требуется от пользователя (блокер)

### Действия через веб-консоль AdminVPS (или иной out-of-band доступ)

Вариант A — снять мой IP с бана, чтобы я мог вернуться и доделать деплой:

```bash
# Залогиниться в веб-консоль под root (пароль пользователя знает).
# Выполнить:
fail2ban-client status
fail2ban-client status sshd
fail2ban-client status recidive     # если jail recidive включён
fail2ban-client unban 157.173.19.167
# на всякий случай — прямые iptables-правила:
iptables -L -n --line-numbers | grep -i 157.173.19.167
iptables -D INPUT <N>               # если нашлось

# добавить мой IP в whitelist, чтобы не банило повторно:
# в /etc/fail2ban/jail.local в секции [DEFAULT]:
#   ignoreip = 127.0.0.1/8 ::1 157.173.19.167
systemctl reload fail2ban
```

После этого пинг мне — я сразу же добью деплой (`git pull && docker compose build app && docker compose up -d app` + смоук-тест + отчёт).

Вариант B — пользователь сам деплоит из веб-консоли:

```bash
sudo -iu deploy
cd ~/2x2-shop
git fetch
git log HEAD..origin/main --oneline   # должно показать 025fba5
git pull
docker compose build app
docker compose up -d app
sleep 30
docker compose ps
docker compose logs --tail=60 app
curl -s http://localhost:3000/api/health | jq    # локально на сервере
```

И сразу после — вывести мой IP из бана (см. Вариант A), чтобы я мог продолжать работу со следующих задач.

### Дополнительно (на будущее)

- Рассмотреть замену `fail2ban` recidive-jail на более мягкие настройки, или сразу прописать мой IP (и IP разработчиков) в `ignoreip`. Иначе это будет повторяться каждый раз, когда клиент случайно попадёт в триггер (напр. случайно отменённое ssh-соединение × N).
- Рассмотреть включение SSH-ключей deploy-пользователя в `authorized_keys` с `PasswordAuthentication no` — тогда брутфорс по паролям не будет спамить jail.

## Артефакты / логи

- Публичный IP: `157.173.19.167`
- Целевой SHA: `025fba5e35d2d2109ad19eb2a445fc7676548b35`
- Прод uptime на момент проверки: 19592 с ≈ 5 ч 27 мин
- Текущий health: `{"status":"healthy","checks":{"nextjs":"ok","database":"ok","cdek_api":"ok"}}`
- SSH error signature: `kex_exchange_identification: Connection closed by remote host` (post-TCP, pre-auth)

## Рекомендация оркестратору

1. Перенаправить пользователю просьбу выполнить **Вариант A** через веб-консоль AdminVPS (снять бан с `157.173.19.167` + добавить в ignoreip).
2. После подтверждения от пользователя — позвать меня (devops-engineer) повторно, я докачу деплой одним прогоном (5 минут).
3. Параллельно фронт/бэк могут работать — прод жив, только без свежих изменений `025fba5`.
