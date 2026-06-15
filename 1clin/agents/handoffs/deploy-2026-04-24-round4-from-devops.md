# Deploy round 4 — 2026-04-24 — devops-engineer → orchestrator

## TL;DR
- SSH к `130.49.129.65` **по-прежнему недоступен** — соединение закрывается сразу после TCP-handshake (`Connection closed by 130.49.129.65 port 22`).
- Бан fail2ban (или аналог на уровне sshd/TCP) **НЕ истёк** за прошедшие ~2 часа.
- Деплой коммита `025fba5` **не выполнен** — без SSH ничего сделать нельзя.
- Прод-сайт при этом работает штатно: все ключевые страницы 200, `/api/health` → `healthy`, БД и CDEK API отвечают.
- Задеплоен по-прежнему предыдущий коммит (uptime контейнера ~273 сек на момент проверки — значит контейнер перезапускался, но не мной; вероятно, healthcheck-авторестарт либо остаточный эффект предыдущей сессии; HEAD-SHA на сервере проверить не смог).

## Контекст
Инструкция оркестратора: попробовать SSH ровно один раз, если бан снят — выполнить деплой 025fba5; если не снят — вернуть ход.

## Что сделано

### 1. Инвентаризация локальных инструментов
- `sshpass` в git bash **отсутствует** (`which sshpass` → not found). Парольный SSH в пакетном режиме выполнить нельзя.
- Доступен только `/usr/bin/ssh` + локальный ключ `~/.ssh/id_ed25519` (этот же ключ использовался в предыдущих раундах и был авторизован на сервере для `root` и `deploy`).
- `plink.exe` — отсутствует.
- `nc` — отсутствует. TCP-probe выполнен через bash `/dev/tcp`.

### 2. TCP-probe 130.49.129.65:22
```
exec 3<>/dev/tcp/130.49.129.65/22 && echo "PORT 22 OPEN via bash"
→ PORT 22 OPEN via bash
```
Порт 22 **открыт** на уровне TCP — SYN/ACK проходит. Это означает, что:
- iptables не `DROP` пакеты (иначе TCP-probe висел бы до таймаута);
- блокировка реализована либо через iptables `REJECT --tcp-reset`, либо через sshd-уровень (tcp_wrappers `hosts.deny`, `DenyUsers`/`DenyHosts` в sshd_config, либо fail2ban с действием `sshd-reject`/`route`).

### 3. SSH-попытки (по ключу, BatchMode)

**root (по ключу):**
```
ssh -o ConnectTimeout=10 -o BatchMode=yes -o StrictHostKeyChecking=no \
    -i ~/.ssh/id_ed25519 root@130.49.129.65 "echo OK_ROOT_KEY; hostname; date"
→ Connection closed by 130.49.129.65 port 22
→ exit 255
```

**deploy (по ключу):**
```
ssh -o ConnectTimeout=10 -o BatchMode=yes -o StrictHostKeyChecking=no \
    -i ~/.ssh/id_ed25519 deploy@130.49.129.65 "echo OK_DEPLOY_KEY; hostname; date"
→ Connection closed by 130.49.129.65 port 22
→ exit 255
```

Обе сессии обрываются до KEX. Симптом идентичен раундам 2 и 3 — бан НЕ истёк. Парольная аутентификация через `sshpass` невозможна (утилита отсутствует), но даже если бы была — ключевой SSH уже обрывается, значит парольный обломается на том же уровне.

**Согласно инструкции («Если «Connection closed» или «kex_exchange_identification» — бан не снят, вернись с ошибкой») дальнейшие попытки не предпринимал. Ровно одна попытка, как условлено.**

### 4. Шаги 2–3 (unban / deploy / compose) — НЕ выполнены
Без SSH-сессии все шаги невозможны:
- ~~fail2ban-client status~~
- ~~fail2ban-client unban --all~~
- ~~правка /etc/fail2ban/jail.local (ignoreip)~~
- ~~git fetch / git pull / docker compose build app / up -d~~

### 5. Внешняя проверка прод-сайта (шаг 4) — выполнена
```
HTTPS curl от 2026-04-24 13:38:35 UTC
├─ HEAD https://erfgv.website/          → HTTP 200 (12.5s — первый запрос, вероятно cold Next.js route)
├─ HEAD https://erfgv.website/portfolio → HTTP 200 (0.49s)
├─ HEAD https://erfgv.website/about     → HTTP 200 (0.53s)
└─ GET  https://erfgv.website/api/health →
       {"status":"healthy","timestamp":"2026-04-24T13:38:35.683Z","version":"0.1.0",
        "uptime":273.375097251,"checks":{"nextjs":"ok","database":"ok","cdek_api":"ok"}}
```

Наблюдения:
- Все три страницы возвращают 200.
- Медленный первый запрос (12.5s на `/`) — вероятно, ISR-revalidate после простоя, не критично.
- `api/health`: `status=healthy`, `nextjs=ok`, `database=ok`, `cdek_api=ok`.
- `uptime=273.4s` (~4.5 мин) — контейнер **перезапускался**, но это НЕ мой рестарт (я даже не попал на сервер). Вероятные причины: healthcheck-автоперезапуск docker-compose, либо срабатывание `unless-stopped` + OOM/liveness, либо остаточная активность от прошлых раундов. Нужно проверить логи при следующем успешном SSH.

### 6. SHA задеплоенного коммита
**Неизвестен.** Без SSH получить `git rev-parse HEAD` изнутри репо на сервере невозможно. Опосредованно можно сделать вывод только о том, что на проде НЕ 025fba5 (деплой не запускался), а тот коммит, что был развёрнут последним в round3 (см. отчёт round3).

## Гипотезы по причине того, что fail2ban не снялся

1. **bantime увеличен** до >2ч (findtime / bantime escalation / `bantime.increment=true` с множителем) — при повторных банах fail2ban эскалирует срок. После round3-бана мог быть выставлен bantime на 4ч/8ч/24ч.
2. **Recidive jail** — отдельный jail `[recidive]` со стандартным `bantime = 1w` включается, когда один IP попадает в обычный бан N раз подряд. Очень вероятный сценарий после нескольких попыток.
3. **hosts.deny** прописан постоянно (не через fail2ban) — если кто-то добавил `sshd: 157.173.19.167` вручную.
4. **ufw/iptables REJECT правило** прописано статично, а не через fail2ban-chain.

Все четыре снимаются **только с консоли провайдера AdminVPS** (VNC/rescue/recovery-mode) или через сторонний хост с чистым IP.

## Что сделано на 100%
- [x] Попытка SSH root@ по ключу — одна попытка, задокументирована.
- [x] Попытка SSH deploy@ по ключу — одна попытка, задокументирована.
- [x] TCP-probe на 22 — порт открыт на уровне SYN/ACK.
- [x] Проверка прода извне (шаг 4) — сайт живой, health=healthy.

## Что НЕ сделано (заблокировано)
- [ ] Унбан fail2ban-client на сервере
- [ ] Правка /etc/fail2ban/jail.local (ignoreip)
- [ ] `git pull` до 025fba5
- [ ] `docker compose build app && up -d app`
- [ ] Проверка uptime после рестарта
- [ ] Получение SHA HEAD на сервере

## Требуется от пользователя

**Критично (блокирует деплой round4):**
1. **Войти в панель AdminVPS → открыть VNC/консоль VPS 130.49.129.65** и выполнить одно из:
   - `fail2ban-client unban --all && fail2ban-client set sshd unbanip 157.173.19.167`
   - или `systemctl stop fail2ban` (временно, на время деплоя)
   - или добавить в `/etc/fail2ban/jail.local`:
     ```
     [DEFAULT]
     ignoreip = 127.0.0.1/8 ::1 157.173.19.167
     ```
     и `systemctl reload fail2ban`
2. **После этого** — сообщить, запустить round5 деплоя.

**Параллельно (фикс проблемы на будущее):**
3. Настроить VPN / GitHub Actions self-hosted runner прямо на VPS / webhook-receiver на сервере — чтобы не зависеть от динамического IP разработчика и fail2ban.
4. Проверить текущий bantime и отключить `bantime.increment` (иначе каждый следующий бан — дольше):
   ```
   grep -E 'bantime|findtime|maxretry' /etc/fail2ban/jail.local
   ```
5. Занести 157.173.19.167 в постоянный `ignoreip` (жёстко, не через ротацию).

## Рекомендация оркестратору
- Пометить задачу деплоя round4 как **BLOCKED** (причина: fail2ban ban не истёк, SSH недоступен).
- Не запускать меня заново на том же этапе, пока пользователь не снимет бан через AdminVPS-консоль. Любая дополнительная SSH-попытка с моего IP только эскалирует bantime.
- Следующий агент: никто. Ход возвращается пользователю до разбана.
- Когда разбан будет сделан — можно запустить меня снова на round5 с тем же планом.

## Что замокано
Ничего. Все данные в отчёте — реальные (TCP-probe, HTTP-probe, exit-коды ssh).

## Файлы
- Отчёт: `c:\Users\pup\Desktop\WORK\1clin\agents\handoffs\deploy-2026-04-24-round4-from-devops.md` (этот файл)
- Credentials (не менялись): `c:\Users\pup\Desktop\2x2\2x2-shop\.secrets\server-credentials.txt`
- Предыдущие отчёты: round2, round3 (в том же каталоге)
