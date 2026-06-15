# Отчёт: Offsite-бэкапы БД + Uptime-мониторинг

**От агента:** `devops-engineer`
**Кому:** `orchestrator`
**Дата:** 2026-04-24
**Этап проекта:** post-deploy ops (этап 11+)

---

## 1. Что сделано

- Написан скрипт offsite-копирования последнего PostgreSQL-дампа в любое S3-совместимое хранилище (Yandex Object Storage по умолчанию). Использует существующий контейнер `minio/mc` — никаких новых зависимостей на VPS.
- Документация `docs/BACKUP_OFFSITE.md`: пошаговое создание bucket в Я.Облако, сервисный аккаунт `storage.uploader`, lifecycle-правило 30 дней, ручной тест, восстановление, сравнительная таблица альтернатив (Selectel, B2, AWS, второй VPS).
- Написан скрипт `scripts/health-check.sh` — внешний healthcheck с дедупликацией состояния и Telegram-алертами `DOWN/RECOVERED`.
- Документация `docs/UPTIME_MONITORING.md`: настройка UptimeRobot (4 монитора + email + Telegram + SSL expiry + status page), запуск `health-check.sh` через cron на стороннем хосте, альтернативы (Hetrix, Uptime Kuma, GitHub Actions, Better Stack), чек-лист после активации.
- В `.env.example` добавлен блок `S3_OFFSITE_*` и комментарии про использование `TELEGRAM_*` в новых скриптах. (Файл `.env.example` в `.gitignore`, поэтому не закоммичен — но физически на диске обновлён.)
- Два чистых коммита: `26c1133` (offsite-бэкапы), `c100f03` (uptime).

## 2. Артефакты (созданные/изменённые файлы)

| Файл | Что в нём |
|------|-----------|
| `c:\Users\pup\Desktop\2x2\2x2-shop\scripts\backup-db-offsite.sh` | Bash-скрипт, заливает свежий `db-*.dump` в S3 через `minio/mc` контейнер. `set -euo pipefail`, проверка размера дампа, опциональный `RUN_LOCAL_BACKUP=1` для запуска `backup-db.sh` перед загрузкой, Telegram-алерт при ошибке. |
| `c:\Users\pup\Desktop\2x2\2x2-shop\scripts\health-check.sh` | Bash-скрипт, дёргает `/api/health`, парсит `JSON.status` без `jq`, шлёт DOWN/RECOVERED в Telegram через `sendMessage`. Дедуплицирует через `STATE_FILE`. Возвращает exit 1 при down. |
| `c:\Users\pup\Desktop\2x2\2x2-shop\docs\BACKUP_OFFSITE.md` | Полная инструкция по offsite-бэкапам: Yandex setup, lifecycle, тестирование, восстановление, альтернативы, безопасность. |
| `c:\Users\pup\Desktop\2x2\2x2-shop\docs\UPTIME_MONITORING.md` | Инструкция UptimeRobot + запасной канал + альтернативы + чек-лист. |
| `c:\Users\pup\Desktop\2x2\2x2-shop\.env.example` | Добавлены переменные `S3_OFFSITE_ENDPOINT`, `S3_OFFSITE_REGION`, `S3_OFFSITE_BUCKET`, `S3_OFFSITE_ACCESS_KEY`, `S3_OFFSITE_SECRET_KEY`, `S3_OFFSITE_PREFIX`. (Файл в `.gitignore` — не в коммите, лежит на диске.) |

## 3. Ключевые решения

- **Решение:** Использовать `minio/mc` в Docker, а не ставить `awscli` или `mc` на хост.
  **Почему:** `mc` уже фигурирует в проекте (`backup-minio.sh`), Docker точно есть на VPS. Меньше пакетов на голом хосте → меньше surface для атак и обновлений.

- **Решение:** Retention хранится не в скрипте, а в **bucket lifecycle** на стороне облака.
  **Почему:** Если скрипт сломается / изменятся credentials — старые объекты всё равно подчищаются. Это явное разделение ответственности.

- **Решение:** Bucket с **версионированием + roles `storage.uploader`** (а не `storage.admin`).
  **Почему:** Защита от ситуации «утёк ключ → атакующий грохнул весь бакет». Uploader не имеет права удалять чужое и не может сделать `mb --force`.

- **Решение:** В `health-check.sh` парсить JSON через `grep -E + sed`, без `jq`.
  **Почему:** Скрипт должен запускаться на минимальном хосте без зависимостей. `jq` бывает не везде, `curl` есть всюду.

- **Решение:** Дедупликация алертов через локальный state-файл, не через TG message_id или хитрый сервис.
  **Почему:** Не нужно держать состояние онлайн, проще, переживает рестарты cron, понятно как ресетить (`rm /tmp/2x2-health-state`).

- **Решение:** Скрипты НЕ применены на прод.
  **Почему:** У меня нет credentials Я.Облако и нет токена Telegram-бота. Активация — после того, как пользователь зарегистрируется и заполнит `.env`.

## 4. Проблемы и риски

- ⚠ Если на VPS отсутствует свежий локальный дамп (cron `backup-db.sh` сломался) — `backup-db-offsite.sh` упадёт с ошибкой «не найдено ни одного db-*.dump». Это **намеренно** — не хочется заливать вчерашний дамп под новой датой. Если хочется атомарности — выставить `RUN_LOCAL_BACKUP=1` и убрать второй cron-job, оставив только offsite-скрипт.
- ⚠ `.env.example` физически обновлён, но в репо не попадает (он в `.gitignore` целиком — `.env*`). Это решение существующего проекта, не моё. Чтобы пользователь мог сослаться, новые переменные продублированы в `docs/BACKUP_OFFSITE.md`.
- ⚠ `health-check.sh` зависит от того, что Telegram API доступен. Если у мониторингового хоста сеть рвётся — алерт не уйдёт, но тогда и UptimeRobot всё равно сработает (он наша основная подушка).
- ⚠ Дедупликация через `/tmp` означает, что если хост перезагрузился прямо в момент `down`, при следующем запуске скрипт пришлёт повторный DOWN-алерт (state потерян → unknown → down → новый алерт). Это OK для критических инцидентов.

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

### A. Offsite-бэкапы (делать в любой момент)

- [ ] Зарегистрироваться/войти в **Yandex Cloud** (https://console.yandex.cloud/), привязать платёжку.
- [ ] Создать bucket `2x2-shop-db-backups` (имя глобально-уникальное; если занято — добавить суффикс).
  - Приватный, версионирование ON, шифрование SSE-S3 ON.
- [ ] Создать сервисный аккаунт `s3-backup-writer` с ролью **`storage.uploader`**.
- [ ] Создать **статический ключ доступа** (access_key_id + secret), сохранить в менеджер паролей.
- [ ] Настроить lifecycle-правило: префикс `db/`, удаление актуальных версий через **30 дней**, неактуальных — через **7 дней**, незавершённых multipart — через **1 день**.
- [ ] Записать в `/home/deploy/2x2-shop/.env` блок `S3_OFFSITE_*` (есть в `.env.example`, см. `docs/BACKUP_OFFSITE.md`).
- [ ] Прогнать ручной тест: `bash /home/deploy/2x2-shop/scripts/backup-db-offsite.sh`. Убедиться, что объект появился в бакете.
- [ ] Добавить cron: `0 4 * * * /home/deploy/2x2-shop/scripts/backup-db-offsite.sh >> /var/log/backup-offsite.log 2>&1`.
- [ ] (Опционально, но рекомендую) сделать тестовое восстановление — следуя разделу 5 в `docs/BACKUP_OFFSITE.md` поднять БД на dev-машине из свежего offsite-дампа.

**Стоимость:** ~50 ₽/мес для ~10 ГБ.

### B. Uptime-мониторинг (UptimeRobot — основной канал)

- [ ] Зарегистрироваться на https://uptimerobot.com/signUp (бесплатно).
- [ ] Создать 4 монитора (Home/keyword «Рекламная компания», API Health/keyword `"status":"healthy"`, Admin Login, Sitemap/keyword `<urlset`) — конкретные параметры в `docs/UPTIME_MONITORING.md` §2.2.
- [ ] Включить **SSL Expiration Notifications** в настройках профиля.
- [ ] Создать Alert Contact: email владельца + Telegram через @UptimeRobotBot.
- [ ] Привязать оба контакта ко всем мониторам.
- [ ] Создать публичный Status Page и положить URL в `agents/handoffs/USER-ACTIONS.md`.
- [ ] Тест: остановить контейнер `2x2-app` на 6+ минут → должен прийти алерт → запустить → должен прийти RECOVERED.

**Стоимость:** 0 ₽/мес.

### C. Telegram-бот для health-check.sh / offsite-алертов (общий, можно один)

- [ ] Создать бота через @BotFather → получить `TELEGRAM_BOT_TOKEN`.
- [ ] Найти бота, нажать **Start** → получить `TELEGRAM_CHAT_ID` через `https://api.telegram.org/bot<TOKEN>/getUpdates`.
- [ ] Добавить `TELEGRAM_BOT_TOKEN` и `TELEGRAM_CHAT_ID` в `/home/deploy/2x2-shop/.env` на VPS (пригодится не только для бэкапа, но и для уведомлений о заявках).

### D. Запасной uptime-канал (опционально, рекомендую)

- [ ] Решить, где запускать `health-check.sh`: второй маленький VPS (Timeweb 1×1 ≈ 150 ₽/мес), Raspberry Pi дома, или GitHub Actions schedule (бесплатно, но дедупликация хуже).
- [ ] Установить скрипт по инструкции из `docs/UPTIME_MONITORING.md` §3.2.
- [ ] Положить env в `/etc/default/2x2-health` (с `chmod 600`).
- [ ] Добавить cron каждые 5 минут.

**Стоимость:** 0–150 ₽/мес.

### Итого по стоимости

| Опция | Минимум | Рекомендация |
|-------|---------|--------------|
| Offsite-бэкап БД | 50 ₽/мес (Yandex) | 50 ₽/мес |
| UptimeRobot | 0 ₽ | 0 ₽ |
| Запасной cron-чек | 0 ₽ (GH Actions) | 150 ₽/мес (второй VPS) |
| **Итого/мес** | **50 ₽** | **200 ₽** |
| **Итого/год** | **~600 ₽** | **~2 400 ₽** |

## 6. Задачи для следующего агента

Активация — на стороне пользователя. После того как пользователь сделает шаги выше:

1. (опционально) `tester` может прогнать smoke: спровоцировать падение `2x2-app`, убедиться, что UptimeRobot и Telegram-бот алертят в течение 5 минут, потом подняться.
2. (опционально) `devops-engineer` может на той же ноде поднять Uptime Kuma, если пользователь решит уйти от UptimeRobot к self-host.

Для оркестратора блокеров нет — задача завершена и не блокирует другие активности.

## 7. Контекст для следующего агента

Что обязательно прочитать перед стартом:

- `CLAUDE.md` — общий брифинг
- `c:\Users\pup\Desktop\2x2\2x2-shop\docs\BACKUP_OFFSITE.md` — полный gid по offsite-бэкапам
- `c:\Users\pup\Desktop\2x2\2x2-shop\docs\UPTIME_MONITORING.md` — гид по uptime
- `c:\Users\pup\Desktop\2x2\2x2-shop\scripts\backup-db-offsite.sh` и `c:\Users\pup\Desktop\2x2\2x2-shop\scripts\health-check.sh` — сами скрипты
- Этот файл

## 8. Как продолжить (инструкция для пользователя)

**Сейчас:** агрегировать список из раздела 5 в `agents/handoffs/USER-ACTIONS.md` (это работа оркестратора).

**Когда у пользователя будут руки и доступы:**

1. Открыть `docs/BACKUP_OFFSITE.md` и пройти разделы 2 → 3 → 4.
2. Открыть `docs/UPTIME_MONITORING.md` и пройти раздел 2 (UptimeRobot) → §3 (опционально health-check на стороннем хосте) → §5 (чек-лист).
3. Прислать оркестратору сообщение «бэкапы и мониторинг включены» — после этого можно перевести проект в статус «production hardened».

**Команды для проверки активности (после настройки):**

```bash
# Проверить, что cron-задачи добавлены:
crontab -l | grep backup
ls -la /var/log/backup*.log

# Проверить, что offsite-бэкап реально работает (в любой момент):
bash /home/deploy/2x2-shop/scripts/backup-db-offsite.sh

# Проверить health-check вручную:
TELEGRAM_BOT_TOKEN=xxx TELEGRAM_CHAT_ID=yyy \
  bash /opt/scripts/health-check.sh
```

---

## Что замокано / не сделано

- Yandex bucket НЕ создан (нет доступа к консоли Я.Облако пользователя).
- UptimeRobot аккаунт НЕ зарегистрирован (нужен email пользователя).
- Cron-задачи НЕ добавлены на VPS (нет SSH-доступа из этой сессии).
- `.env` на VPS НЕ изменён (нет SSH-доступа из этой сессии).
- Telegram-бот НЕ создан (нужен пользователь с Telegram-аккаунтом).

Все эти шаги задокументированы и сводятся к копипасту команд из markdown-файлов.
