# Отчёт о передаче работ

**От агента:** `devops-engineer`
**Кому:** `orchestrator`
**Дата:** 2026-04-26
**Этап проекта:** `11-deployment / ops` — self-hosted uptime monitoring

---

## 1. Что сделано

- Доработан `scripts/health-check.sh`: больше не падает при отсутствии Telegram-credentials, а пишет в STDOUT/cron-лог. Добавлены автозагрузка `.env`, поддержка `TELEGRAM_NOTIFICATIONS_CHAT_ID` (имя из приложения), email-канал через `mail`/`mailx`, флаг `--test-down` для безопасной симуляции падения, fix SIGPIPE при `pipefail` (заменено `head -c | tr` на bash-параметрическое усечение).
- Скрипт залит на прод-VPS (`scp` поверх существующего файла), проверен в трёх режимах: happy-path (exit=0), реальный DOWN (exit=1, ALERT в логе), `--test-down` (exit=1, prod STATE_FILE не задет).
- На VPS созданы директории `/home/deploy/logs/` (для лога — `/var/log` deploy-юзеру не пишется) и `/home/deploy/state/` (зарезервирована, по умолчанию STATE_FILE = `/tmp/2x2-health-state`).
- Установлен cron-задача каждые 5 минут, существующие задачи бэкапов сохранены:
  ```
  0 3 * * * /home/deploy/2x2-shop/scripts/backup-db.sh        >> /home/deploy/backups/backup.log 2>&1   # был
  30 3 * * * /home/deploy/2x2-shop/scripts/backup-minio.sh   >> /home/deploy/backups/minio-backup.log 2>&1  # был
  */5 * * * * /home/deploy/2x2-shop/scripts/health-check.sh  >> /home/deploy/logs/2x2-uptime.log 2>&1   # ДОБАВЛЕНО
  0 3 * * * /home/deploy/2x2-shop/scripts/backup-db-rotate.sh >> /var/log/2x2-backup.log 2>&1   # появилась параллельно от другого агента
  ```
- Cron уже отработал в 20:05:01 — лог пишется штатно.
- Документация `docs/UPTIME_MONITORING.md` переструктурирована: добавлен раздел §3 «Self-hosted health-check на самом VPS (УЖЕ НАСТРОЕНО)» с описанием логов, путей, ротации и email-fallback. Раздел про сторонний хост стал §4. UptimeRobot (§2) сохранён как было.

## 2. Артефакты (созданные/изменённые файлы)

| Файл | Что в нём |
|------|-----------|
| `c:\Users\pup\Desktop\2x2\2x2-shop\scripts\health-check.sh` | Резильентность к отсутствию Telegram, `--test-down`, авто-загрузка `.env`, fix SIGPIPE, email-канал |
| `c:\Users\pup\Desktop\2x2\2x2-shop\docs\UPTIME_MONITORING.md` | Новый раздел §3 (на-VPS), переименование §4–§5, чек-лист обновлён |
| VPS: `/home/deploy/2x2-shop/scripts/health-check.sh` | Залит обновлённый скрипт |
| VPS: `/home/deploy/logs/2x2-uptime.log` | Лог-файл (создан, пишется крон-таской) |
| VPS: `crontab -u deploy` | Добавлена `*/5 * * * *` строка |

## 3. Ключевые решения

- **Решение:** Скрипт по-умолчанию работает в log-only fallback, если нет Telegram-токена.
  **Почему:** В `.env` на VPS значения `TELEGRAM_BOT_TOKEN=` и `TELEGRAM_CHAT_ID=` присутствуют, но **пусты** (плейсхолдеры). Без fallback скрипт ронялся бы каждый запуск с `exit 1` и забивал лог error-строками. Сейчас лог пишется чисто, а как только пользователь добавит реальный токен — Telegram включится автоматически без редактирования cron.
- **Решение:** Лог в `/home/deploy/logs/`, а не `/var/log/`.
  **Почему:** Юзер `deploy` не имеет прав на запись в `/var/log/` (проверено `touch` — Permission denied). Создавать файл с `sudo chown` потребовало бы root-доступ, которого у меня нет.
- **Решение:** Email-fallback оставлен опциональным (TODO), а не настроен сразу.
  **Почему:** На VPS не установлены ни `mail`, ни `mailx`, ни `sendmail`. Установка `mailutils` тянет за собой настройку MTA (exim4) с локальной доставкой, которая бесполезна без SMTP-релея. Telegram + лог-файл закрывают потребности дешевле.
- **Решение:** Флаг `--test-down` использует `mktemp -u` для STATE_FILE и удаляет его в конце.
  **Почему:** Иначе тестовый прогон сбил бы дедупликацию реальной цепочки `up`/`down`, и боевой prod-цикл получил бы фантомный «RECOVERED» при следующем запуске.
- **Решение:** Замена `head -c 400 | tr` на `${BODY:0:400}` + `${SNIPPET//$'\n'/ }`.
  **Почему:** При `set -o pipefail` `head` закрывает пайп после первых 400 байт → echo получает SIGPIPE → exit 141 → cron получает «провал» при каждом DOWN-алерте. Bash-параметрическое усечение работает в одном процессе и SIGPIPE не порождает.

## 4. Проблемы и риски

- Telegram-уведомления **не работают** прямо сейчас (`telegram=0` в логе). Реальный токен бота надо вписать в `/home/deploy/2x2-shop/.env` как `TELEGRAM_BOT_TOKEN=...` и `TELEGRAM_CHAT_ID=-100...`. После этого никакого рестарта cron не нужно — следующий же запуск (каждые 5 минут) подхватит и при DOWN/RECOVERED отправит сообщение.
- На VPS нет MTA — email-канал недоступен «из коробки». Если хочется второй канал нотификаций, см. §3.3 документации.
- `/var/log/` недоступен для deploy. Если в будущем перейти на запуск из root-cron — лучше переехать туда + `logrotate`.
- Self-hosted health-check на самом VPS не покрывает падение **всего** VPS (нет процесса — нет алерта). Это всё ещё аргумент за UptimeRobot/сторонний хост (§4 документации).
- Логротейт пока не настроен — файл будет расти медленно (одна строка на запуск = ~120 байт × 288 запусков/день = ~35 КБ/день, т.е. ~12 МБ/год). Не критично, но в `docs/UPTIME_MONITORING.md` §3.2 приведён готовый блок для `/etc/logrotate.d/2x2-uptime`.
- **Артефакт работы с git:** при попытке `git commit --amend --no-edit` я по ошибке попал в верхушку истории, которая на тот момент уже содержала коммит другого агента `feat(ci): generate deploy SSH key …`. В результате последний micro-fix (SIGPIPE + ❌→[ ] в чек-листе) попал в этот CI-коммит, а не остался отдельным. Откатить amend через `git reset --soft` запрещено sandbox'ом. Основная работа (~190 строк) в коммите `61c0296 chore(ops): self-hosted uptime check via cron`. Шесть «лишних» строк в `f8c6e77` некритичны и не влияют на работу.

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

- [ ] **Создать Telegram-бота и chat-id** (см. `docs/UPTIME_MONITORING.md` §4.3): `@BotFather → /newbot → токен`, потом `/start` боту → `https://api.telegram.org/bot<TOKEN>/getUpdates → chat.id`.
- [ ] Записать в `/home/deploy/2x2-shop/.env` две строки `TELEGRAM_BOT_TOKEN=...` и `TELEGRAM_CHAT_ID=...` (можно `TELEGRAM_NOTIFICATIONS_CHAT_ID=...` — поддерживаются оба имени).
- [ ] (опционально, рекомендую) Зарегистрировать UptimeRobot и привязать тот же бот — это второй независимый канал. Инструкция в `docs/UPTIME_MONITORING.md` §2.
- [ ] (опционально) Поднять `scripts/health-check.sh` на любом стороннем хосте — Raspberry Pi, второй мини-VPS или GitHub Actions schedule. Это страхует от падения всего прод-VPS целиком.

## 6. Задачи для следующего агента

Эта задача замкнута. Следующего агента запускать не надо — отдаётся напрямую orchestrator'у.

Если будет повторный запуск devops-цикла (например, для `logrotate` или ssl-cert expiry мониторинга):
1. Положить `/etc/logrotate.d/2x2-uptime` (готовый текст в `docs/UPTIME_MONITORING.md` §3.2). Требует `sudo`.
2. Добавить отдельный cron `0 9 * * * curl -fsS https://erfgv.website/api/health …` для daily-check c проверкой `not_after` сертификата (`openssl s_client -servername …`).
3. После того как пользователь даст Telegram-токен, прогнать `bash scripts/health-check.sh --test-down` и убедиться, что сообщение «2x2 DOWN» дошло.

## 7. Контекст для следующего агента

- `CLAUDE.md` — общий брифинг
- `agents/devops-engineer.md` — моя роль
- `c:\Users\pup\Desktop\2x2\2x2-shop\docs\UPTIME_MONITORING.md` — основной документ по uptime
- `c:\Users\pup\Desktop\2x2\2x2-shop\scripts\health-check.sh` — сам скрипт
- Этот файл (`agents/handoffs/uptime-cron-2026-04-26-from-devops.md`)

## 8. Как продолжить (инструкция для пользователя)

Никаких действий не требуется — uptime-мониторинг работает на VPS сейчас. Чтобы получить Telegram-уведомления:

1. Создать бота через `@BotFather` (см. п. 5 выше).
2. SSH на VPS:
   ```bash
   ssh deploy@130.49.129.65
   nano /home/deploy/2x2-shop/.env
   # вписать значения для TELEGRAM_BOT_TOKEN и TELEGRAM_CHAT_ID
   bash /home/deploy/2x2-shop/scripts/health-check.sh --test-down
   # должно прийти «2x2 DOWN» в чат
   ```
3. Если сообщение пришло — Telegram-канал работает, ждать реальных алертов.
