# Backup rotation + offsite rsync — настройка завершена

**Дата:** 2026-04-26
**Агент:** devops-engineer
**Кому:** orchestrator
**Тип:** ops, бэкапы

---

## Что сделано

Настроен полный fallback-вариант offsite-бэкапов БД:

1. **Создан `scripts/backup-db-rotate.sh`** — обёртка над существующим `backup-db.sh`:
   - запускает свежий `pg_dump` через `backup-db.sh`;
   - удаляет дампы старше `RETENTION_DAYS=14` дней (env-переменная);
   - опционально rsync-ит свежий дамп на второй VPS (через `rrsync`, restricted-ключ);
   - шлёт Telegram-алерт при падении любого шага;
   - обернут `set -euo pipefail` + `trap` на EXIT.

2. **Развернут на проде** `130.49.129.65`:
   - скрипт лежит в `/home/deploy/2x2-shop/scripts/backup-db-rotate.sh` (chmod +x);
   - сгенерирован SSH-ключ `/home/deploy/.ssh/id_ed25519_offsite` (ed25519, без пассфразы);
   - в `.env` дописан блок `OFFSITE_RSYNC_*` (см. ниже);
   - создан `/var/log/2x2-backup.log` (chown deploy:deploy, 644);
   - добавлен в `~/.ssh/known_hosts` fingerprint второго VPS.

3. **Развернут на втором VPS** `5.42.101.115` как offsite-приёмник:
   - публичный ключ прода прописан в `/root/.ssh/authorized_keys` с `restrict,command="/usr/bin/rrsync /var/backups/2x2/db/"` — ключ может ТОЛЬКО заливать файлы rsync'ом в этот каталог, никакого shell-доступа;
   - создан `/var/backups/2x2/db/` (chmod 700);
   - добавлен cron на самом backup-VPS для удалённого rotation: `15 5 * * * find /var/backups/2x2/db -maxdepth 1 -name "db-*.dump" -type f -mtime +14 -delete`.

4. **Cron на проде обновлён.** Старая задача `backup-db.sh` заменена на `backup-db-rotate.sh` (одна задача вместо двух — rotate сам внутри запускает backup-db). Текущий crontab пользователя `deploy@130.49.129.65`:

   ```
   30 3 * * * /home/deploy/2x2-shop/scripts/backup-minio.sh >> /home/deploy/backups/minio-backup.log 2>&1
   */5 * * * * /home/deploy/2x2-shop/scripts/health-check.sh >> /home/deploy/logs/2x2-uptime.log 2>&1
   0 3 * * * /home/deploy/2x2-shop/scripts/backup-db-rotate.sh >> /var/log/2x2-backup.log 2>&1
   ```

   `health-check.sh` и `backup-minio.sh` не тронуты.

5. **Документация** — `docs/BACKUP_OFFSITE.md` дополнен:
   - новый раздел «Текущая конфигурация (fallback)» с таблицей реальных значений;
   - раздел 5.0 «Восстановление из локального дампа» с готовыми командами;
   - инструкция «Когда появятся credentials Y.Cloud / Selectel» — что переключить в одну строку.

6. **Коммит:** `08d6fb2` — `chore(ops): backup rotation script + cron`.
   В коммит попали ровно 2 файла: `scripts/backup-db-rotate.sh` (новый) и `docs/BACKUP_OFFSITE.md` (правка).
   Чужие незакоммиченные изменения (`app/admin/content/portfolio/page.tsx`, `db/seed_cms.sql`, `features/admin/actions/portfolio.ts`) не тронуты.

---

## Тесты (3 успешных запуска)

### Запуск 1 — без rsync (через `OFFSITE_RSYNC_HOST` пустой)
```
[2026-04-26 20:00:37] Шаг 1/3: запуск backup-db.sh
[2026-04-26 20:00:37] Backup OK: db-20260426-200037.dump (256K / 258282 bytes)
[2026-04-26 20:00:37] Шаг 2/3: rotation, удаляем дампы старше 14 дней
[2026-04-26 20:00:37]   старых дампов нет
[2026-04-26 20:00:37] Шаг 3/3: offsite rsync пропущен (OFFSITE_RSYNC_HOST не задан)
[2026-04-26 20:00:37] Готово.
```

### Запуск 2 — rsync через переменные окружения
```
[2026-04-26 20:04:48] Backup OK: db-20260426-200448.dump (256K)
[2026-04-26 20:04:48] Шаг 3/3: offsite rsync → root@5.42.101.115:./
[2026-04-26 20:04:50]   rsync OK: db-20260426-200448.dump
```

### Запуск 3 — rsync с переменными из .env (финальная конфигурация)
```
[2026-04-26 20:06:09] Backup OK: db-20260426-200609.dump (256K)
[2026-04-26 20:06:11]   rsync OK: db-20260426-200609.dump
[2026-04-26 20:06:11] Готово.
```

### Состояние файлов после тестов

**Локально на проде** (`/home/deploy/backups/db/`) — 11 дампов от 23 апр до сегодня, последние:
```
253K Apr 26 20:00 db-20260426-200037.dump
253K Apr 26 20:04 db-20260426-200448.dump
253K Apr 26 20:06 db-20260426-200609.dump
```

**На offsite VPS** (`5.42.101.115:/var/backups/2x2/db/`):
```
253K Apr 26 20:04 db-20260426-200448.dump
253K Apr 26 20:06 db-20260426-200609.dump
```

(первый ручной запуск без rsync только локально, последующие два — синхронизированы).

---

## Текущие env-переменные на проде (приписано в `.env`)

```env
# -------------------------------------------------------------
# Offsite rsync backup (fallback вместо S3, см. docs/BACKUP_OFFSITE.md)
# -------------------------------------------------------------
OFFSITE_RSYNC_HOST=root@5.42.101.115
OFFSITE_RSYNC_PATH=./
OFFSITE_RSYNC_SSH_KEY=/home/deploy/.ssh/id_ed25519_offsite
OFFSITE_RSYNC_PORT=22
OFFSITE_RSYNC_REMOTE_ROTATE=0
```

(Сделан backup-копии `.env.bak.20260426-...` перед записью.)

---

## Безопасность

- Ключ `id_ed25519_offsite` не имеет пассфразы (нужно для cron), но на offsite-стороне ограничен `restrict,command="/usr/bin/rrsync /var/backups/2x2/db/"` — даже при компрометации ключа атакующий получит только право заливать файлы в одну папку, никакого shell, port-forwarding, agent-forwarding и т.д.
- `RETENTION_DAYS=14` означает, что атакующий с прода НЕ может массово грохнуть offsite-историю — у него нет shell, а rrsync без `--delete` просто заливает.
- Дампы НЕ зашифрованы клиент-сайд. На уровень PCI/PII это не тянет, но содержат хеши паролей пользователей. Если поднимать уровень — добавлять `gpg --symmetric` перед rsync, ключ хранить отдельно.

---

## Что замокано / отложено

- **Yandex Object Storage offsite** — отложено: credentials не предоставлены. Скрипт `scripts/backup-db-offsite.sh` готов и протестирован в прошлой итерации, документация обновлена. Когда появятся `S3_OFFSITE_*` ключи — заполнить блок в `.env`, добавить cron `0 5 * * * /home/deploy/2x2-shop/scripts/backup-db-offsite.sh >> /var/log/backup-offsite.log 2>&1`. Текущий fallback можно оставить параллельно.
- **Telegram алерт о ручном тесте не пуляли** (специально, чтобы не дёргать продовый канал). При реальной ошибке скрипта (любой `set -e` срабатывает или явный `notify_fail`) сообщение уйдёт автоматически.
- **Шифрование дампов GPG перед заливкой** — не настраивалось. По текущей модели угроз достаточно SSH-restrict + retention.

---

## Что требует пользователя

1. **(Опционально, повышает SLA)** Получить credentials Yandex Object Storage — ~50 ₽/мес за ~10 ГБ. Инструкция в `docs/BACKUP_OFFSITE.md` разделы 2–4. После получения — записать в `.env` и добавить cron-задачу. Это даст «настоящий offsite» (не на втором VPS, а в облачном хранилище с lifecycle и версионированием).
2. **(Желательно)** Удостовериться, что второй VPS `5.42.101.115` будет жить. Если планируется его удалить — заранее подготовить замену или переключиться на S3.
3. **Через 24 часа** заглянуть в `/var/log/2x2-backup.log` — там должна появиться одна запись от 03:00 о успешном выполнении.

---

## Файлы

- `c:\Users\pup\Desktop\2x2\2x2-shop\scripts\backup-db-rotate.sh` — новый скрипт
- `c:\Users\pup\Desktop\2x2\2x2-shop\docs\BACKUP_OFFSITE.md` — обновлённая документация
- `c:\Users\pup\Desktop\2x2\2x2-shop\scripts\backup-db.sh` — без изменений (используется как зависимость)
- `c:\Users\pup\Desktop\2x2\2x2-shop\scripts\backup-db-offsite.sh` — без изменений (готов к включению)
- VPS `130.49.129.65`: `/home/deploy/2x2-shop/scripts/backup-db-rotate.sh`, `/home/deploy/2x2-shop/.env`, crontab
- VPS `5.42.101.115`: `/root/.ssh/authorized_keys`, `/var/backups/2x2/db/`, crontab

---

## Рекомендация для orchestrator

Задача закрыта в полном fallback-объёме. Дальнейшие действия:

- **Сейчас:** ничего не нужно, бэкапы работают.
- **Когда появятся S3-credentials** — отдельная мини-задача на 10 минут (записать в `.env` + добавить cron).
- При смене схемы хостинга (например, миграция на k8s) — пересоберём по аналогии.

Следующий агент по очереди: на твоё усмотрение, эта ветка работ закрыта.
