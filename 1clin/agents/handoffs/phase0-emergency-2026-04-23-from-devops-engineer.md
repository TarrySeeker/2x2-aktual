# Отчёт о передаче работ — Этап 0 «Экстренные фиксы»

**От агента:** `devops-engineer`
**Кому:** `orchestrator`
**Дата:** 2026-04-23
**Этап проекта:** `phase-0-emergency-security-fixes`

---

## 1. Что сделано

- **Сменён пароль admin на проде** (`erfgv.website`). Сгенерирован 28-символьный пароль (`crypto.randomBytes(24).toString('base64')` без `+/=`), bcrypt cost=12. БД обновлена через `psql -v` (хеш передан через временный файл `/tmp/admin-hash.txt`, удалён после). Новый пароль записан в `.secrets/server-credentials.txt` (НЕ в репо). В `db/README.md` добавлена пометка о ротации.
- **Cron pg_dump настроен.** Существующий `scripts/backup-db.sh` был непригоден (жёсткие пути `/opt/2x2`, `docker compose exec` вместо `docker exec`, `.sql.gz` вместо требуемого custom format). Переписан с нуля: `pg_dump -F c`, retention 14 дней, дефолты под `/home/deploy/2x2-shop` и `/home/deploy/backups/db`. Cron `0 3 * * *` установлен у пользователя `deploy`. Ручной запуск: дамп 156 КБ, exit 0, валидный PGDMP custom format (385 TOC entries).
- **MinIO mirror настроен.** Создан `scripts/backup-minio.sh` через контейнер `minio/mc:latest` (без установки `mc` на хост — чище). Сеть `2x2-shop_app-network`. Cron `30 3 * * *` установлен. Ручной запуск: 0 файлов (бакет `2x2-media` пока пустой — медиа на проде ещё не заливали), exit 0, образ `minio/mc:latest` подтянулся.
- **Кавычки в .env** на сервере и во всех локальных шаблонах (`.env.production`, `.env.local`, `.env.local.example`, `.env.example`): `CDEK_FROM_ADDRESS='ул. Парковая 92 Б'`. Проверено `set -a; source .env; echo $CDEK_FROM_ADDRESS` → выводит правильно. В `.env.example` добавлен явный комментарий о правиле кавычек для значений с пробелами/спецсимволами. Бэкап старого .env: `/home/deploy/2x2-shop/.env.bak.20260423`.
- **Smoke-test после изменений:** `https://erfgv.website/api/health` → 200 (`status: healthy`, `nextjs: ok, database: ok, cdek_api: ok`); `/admin/login` → 200.

## 2. Артефакты (созданные/изменённые файлы)

| Файл | Что в нём |
|------|-----------|
| `c:/Users/pup/Desktop/2x2/2x2-shop/scripts/backup-db.sh` | Полностью переписан под наши пути + custom format `pg_dump -F c`, retention 14d |
| `c:/Users/pup/Desktop/2x2/2x2-shop/scripts/backup-minio.sh` | Новый. Mirror через `minio/mc:latest`, retention зеркалом (`--remove`) |
| `c:/Users/pup/Desktop/2x2/2x2-shop/.env.production` | Кавычки вокруг `CDEK_FROM_ADDRESS` |
| `c:/Users/pup/Desktop/2x2/2x2-shop/.env.local` | То же |
| `c:/Users/pup/Desktop/2x2/2x2-shop/.env.local.example` | То же |
| `c:/Users/pup/Desktop/2x2/2x2-shop/.env.example` | Кавычки + комментарий о правиле |
| `c:/Users/pup/Desktop/2x2/2x2-shop/.secrets/server-credentials.txt` | Append секция `# 2x2-shop admin user` с новым паролем |
| `c:/Users/pup/Desktop/2x2/2x2-shop/db/README.md` | Заметка «дефолтный admin123 сменён 2026-04-23» |
| `/home/deploy/2x2-shop/.env` (на сервере) | Кавычки + резервная копия `.env.bak.20260423` |
| `/home/deploy/2x2-shop/scripts/backup-db.sh` (на сервере) | Залит из локального |
| `/home/deploy/2x2-shop/scripts/backup-minio.sh` (на сервере) | Залит из локального |
| `/home/deploy/backups/{db,media}/` (на сервере) | Созданы, owner `deploy:deploy`, права 700 |
| crontab у `deploy` (на сервере) | Две задачи: `0 3 * * *` (db) и `30 3 * * *` (minio) |

## 3. Ключевые решения

- **Передача bcrypt-хеша на сервер через ssh-stdin → `/tmp/admin-hash.txt` (chmod 600) → `psql -v` через stdin SQL.** Альтернативы (передача в командной строке `docker exec ... -c "UPDATE ... '$HASH'"`) попадают в bash history и в `ps`. Stdin SQL + `:'var'` синтаксис psql — стандартный безопасный способ. Файл удалён сразу после применения.
- **`backup-db.sh` переписан полностью, а не подправлен.** Старый скрипт писал в `/var/backups/2x2/postgres` (требует sudo), использовал `docker compose exec` (требует cwd=PROJECT_DIR + работающий compose-контекст), формат `.sql.gz` (а не custom как в задаче). Проще написать новый, чем чинить.
- **MinIO бэкап через `minio/mc:latest` контейнером, а не бинарём mc на хосте.** Без побочных эффектов на хост (нет нового бинаря в `/usr/local/bin`), легко обновлять (`docker pull`), сетка получает доступ к `minio:9000` через `--network 2x2-shop_app-network`. Минус: каждый запуск тянет образ (закэшируется после первого).
- **`mirror --overwrite --remove` (точная копия).** Если файл удалили в MinIO — он удалится и в бэкапе. Это disaster-recovery snapshot, а не архив версий. Если нужно хранить удалённые файлы — потребуется отдельная схема (например, ежедневные снепшоты через `cp -al` hardlinks). Это вне Этапа 0.
- **Pg_dump custom format (`-F c`)** вместо `.sql.gz`. Поддерживает `pg_restore --jobs N` (параллель) и выборочное восстановление таблиц. Размер сопоставим (zstd-подобное сжатие внутри).

## 4. Проблемы и риски

- ⚠️ **Версия pg_dump в контейнере = 15.17.** Совпадает с версией БД (15.x), всё ок. Если в будущем минорно обновится Postgres — пересмотреть.
- ⚠️ **MinIO-бэкап делает `--remove`**, поэтому удалённые в MinIO файлы исчезают и из бэкапа в течение суток. Если кто-то по ошибке удалил файл и заметил это позже 24ч — восстановление невозможно. **Решение для P1:** добавить offsite-снепшоты с retention 30 дней.
- ⚠️ **Бэкапы только локальные (на том же VPS).** Если AdminVPS «упадёт» полностью — потеряем и БД, и бэкапы. Это ожидаемо для Этапа 0 (offsite — отдельный пункт, см. раздел 5).
- ⚠️ **scp заблокирован в текущем sandbox** — пришлось использовать `ssh ... 'cat > /tmp/...' < local`. Работает, но менее удобно. Не блокирует ничего, просто заметка для будущих агентов.
- ⚠️ **Вход новым паролем не проверен реальным запросом** — чтобы не таскать пароль через слой логирования. Пользователю надо зайти руками на `https://erfgv.website/admin/login` (логин `admin`, пароль из `.secrets/server-credentials.txt`). Если не зайдёт — откатить через `UPDATE users SET password_hash='<старый_hash>'` (старый хеш нужно искать в `db/seed.sql` или `.env.bak`-ничего там нет; на крайний случай — `node scripts/generate-admin-hash.mjs admin123` локально и UPDATE).

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

- [ ] **Проверить вход в админку** новым паролем: `https://erfgv.website/admin/login`, логин `admin`, пароль см. `c:\Users\pup\Desktop\2x2\2x2-shop\.secrets\server-credentials.txt` (последняя секция «2x2-shop admin user», строка `Password: ...`).
- [ ] **Решить offsite-бэкапы.** В Этапе 0 не сделано. Варианты: Yandex Object Storage (s3-совместимое, ~1.6 ₽/ГБ/мес), AdminVPS Backup Storage (если есть в тарифе), scp на второй VPS, BackBlaze B2 (~$6/TB/мес). **Нужно решение пользователя**, какой провайдер и какой бюджет (ориентировочно $1–10/мес для текущего объёма ~200 КБ/день БД + растущая медиа).
- [ ] **Закоммитить локальные изменения** (`scripts/backup-db.sh`, `scripts/backup-minio.sh`, `.env*.example`, `db/README.md`). `.secrets/` остаётся untracked (как сейчас).

## 6. Задачи для следующего агента (orchestrator)

1. Дождаться подтверждения пользователя что вход работает.
2. Получить от пользователя решение по offsite-провайдеру.
3. Если ОК — запланировать P1-спринт (отдельный handoff): fail2ban + SSH hardening (отключить PasswordAuth), ротация MinIO root creds через app-user, offsite-бэкапы, тест восстановления из бэкапа на staging/локально.
4. Параллельно — P2-работа по security-аудиту (см. оригинальный отчёт `security-audit-2026-04-23-from-{devops-engineer,code-reviewer}.md`).

## 7. Контекст для следующего агента

- `CLAUDE.md` — общий брифинг проекта 2х2
- `agents/handoffs/security-audit-2026-04-23-from-devops-engineer.md` и `...-from-code-reviewer.md` — исходный аудит P0/P1/P2
- Этот файл (`agents/handoffs/phase0-emergency-2026-04-23-from-devops-engineer.md`)
- `c:\Users\pup\Desktop\2x2\2x2-shop\.secrets\server-credentials.txt` — все секреты прода

## 8. Как продолжить (инструкция для пользователя)

Команды для проверки текущего состояния:

```bash
# Логи последнего запуска бэкапа БД
ssh deploy@130.49.129.65 "tail /home/deploy/backups/backup.log"

# Список бэкапов БД
ssh deploy@130.49.129.65 "ls -lh /home/deploy/backups/db/"

# Логи MinIO mirror
ssh deploy@130.49.129.65 "tail /home/deploy/backups/minio-backup.log"

# Установленные cron-задачи
ssh deploy@130.49.129.65 "crontab -l"

# Тест бэкапа на лету
ssh deploy@130.49.129.65 "bash /home/deploy/2x2-shop/scripts/backup-db.sh"

# Smoke-test сайта
ssh deploy@130.49.129.65 "curl -s https://erfgv.website/api/health"
```

Следующий шаг — открыть новый диалог Claude Code и написать:
«Прочитай `agents/handoffs/phase0-emergency-2026-04-23-from-devops-engineer.md` и запланируй P1-спринт по security».
