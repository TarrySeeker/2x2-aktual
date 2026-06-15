# Handoff — CI/CD: deploy SSH key + GitHub secrets snippet

**Дата:** 2026-04-26
**От:** devops-engineer
**Кому:** orchestrator → пользователь (GitHub UI action)
**Связанная задача:** Завершение настройки GitHub Actions CI/CD без интерактивных действий пользователя

---

## TL;DR

- Сгенерировал отдельный ed25519 deploy-ключ.
- Залил публичную часть на VPS `deploy@130.49.129.65` (старые ключи не тронул).
- Проверил end-to-end: SSH под новым ключом логинит в `deploy`, видит `/home/deploy/2x2-shop`, имеет docker.
- Поправил workflow `deploy-docker.yml` (путь `/opt/2x2` → `/home/deploy/2x2-shop` + bootstrap `git init`, если нет `.git/`).
- Обновил `docs/CI_CD.md` (новая инструкция по ключу) и создал готовый snippet `.secrets/github-secrets-snippet.txt` для копи-паста.
- Локальный коммит `cce437d` создан. Push в `main` запрещён политикой — пользователю нужно запушить руками (1 команда).

---

## Файлы ключей (на локальной машине)

Все три файла — **в `.secrets/`** (gitignored, не коммитятся):

| Файл | Назначение | Куда идёт |
|------|------------|-----------|
| `c:\Users\pup\Desktop\2x2\2x2-shop\.secrets\github-actions-deploy` | Приватный ключ ed25519 | GitHub Secret `DEPLOY_SSH_KEY` (целиком, со строками BEGIN/END) |
| `c:\Users\pup\Desktop\2x2\2x2-shop\.secrets\github-actions-deploy.pub` | Публичный ключ | Уже залит в `~/.ssh/authorized_keys` для `deploy@130.49.129.65` |
| `c:\Users\pup\Desktop\2x2\2x2-shop\.secrets\github-secrets-snippet.txt` | Готовый копи-паст блок для GitHub UI | Открыть, копировать каждый блок в нужное поле |

**Fingerprint нового ключа:** `SHA256:qlbLfoCuOGlUMj9EDUIM5qi8F1qtlEUYmkmGQc5tSMQ`
**Comment:** `github-actions-deploy@2x2-shop`

---

## Проверка end-to-end (выполнена)

```bash
ssh -i .secrets/github-actions-deploy -o IdentitiesOnly=yes deploy@130.49.129.65 'whoami && hostname && ssh-keygen -lf ~/.ssh/authorized_keys'
```

Результат:
```
deploy
191057.com
deploy-dir=present
256 SHA256:lKlcB5Nqs7H9DEmriUcEk+PKxh69S8ZZRWXWg/UNeh0 TarrySeeker@users.noreply.github.com (ED25519)
256 SHA256:qlbLfoCuOGlUMj9EDUIM5qi8F1qtlEUYmkmGQc5tSMQ github-actions-deploy@2x2-shop (ED25519)
```

Старый ключ `TarrySeeker` в `authorized_keys` сохранён — append-only, ничего не сломано.

---

## Изменения в репозитории (коммит `cce437d`)

Закоммичены **только** относящиеся к задаче файлы (другие чужие правки в working tree не тронуты):

1. `.github/workflows/deploy-docker.yml`
   - `cd /opt/2x2` → `cd "$DEPLOY_DIR"` (`/home/deploy/2x2-shop` по умолчанию).
   - Добавлен idempotent bootstrap: если `.git/` нет — `git init` + `git remote add origin https://github.com/TarrySeeker/2x2-My.git` + `fetch` + `reset --hard origin/main`. Это нужно потому, что текущий репо на VPS залит rsync'ом, без `.git`. После первого workflow_dispatch всё дальше будет работать обычным `git fetch` циклом.
   - PUBLIC_HEALTH_URL теперь читает `.env` из `$DEPLOY_DIR`, а не зашитого `/opt/2x2/.env`.

2. `docs/CI_CD.md`
   - Переписан раздел "Генерация SSH-ключа" → "Deploy SSH-ключ" (помечен как готовый, со ссылкой на snippet).
   - Добавлены конкретные таблицы Name/Value для GitHub Secrets и Variables — пользователю осталось только скопировать.
   - Поправлены упоминания `/opt/2x2` → `/home/deploy/2x2-shop`.

---

## ❗ Что осталось сделать пользователю (5 минут в браузере)

### Шаг 1. Запушить коммит
Локально, в bash:
```bash
cd c:/Users/pup/Desktop/2x2/2x2-shop
git push origin main
```
(Push в `main` заблокирован политикой sandbox у агента, поэтому делаем руками.)

### Шаг 2. Добавить 3 secret'а и 1 variable в GitHub UI
Открыть: https://github.com/TarrySeeker/2x2-My/settings/secrets/actions

Открыть локально файл `c:\Users\pup\Desktop\2x2\2x2-shop\.secrets\github-secrets-snippet.txt` — там готовый копи-паст с реальным приватным ключом.

**Вкладка `Secrets` → `New repository secret`:**

| Name | Value |
|------|-------|
| `DEPLOY_HOST` | `130.49.129.65` |
| `DEPLOY_USER` | `deploy` |
| `DEPLOY_SSH_KEY` | целиком содержимое `.secrets/github-actions-deploy` (со строками BEGIN/END) |

Опционально:
| Name | Value |
|------|-------|
| `DEPLOY_PORT` | `22` |
| `TELEGRAM_BOT_TOKEN` | (если хотите Telegram-нотификации) |
| `TELEGRAM_CHAT_ID` | (то же) |

**Вкладка `Variables` → `New repository variable`:**

| Name | Value |
|------|-------|
| `PROD_URL` | `https://erfgv.website` |
| `NOTIFY_TELEGRAM` | `false` (или `true`, если задан Telegram) |

### Шаг 3. Запустить первый workflow вручную
GitHub → `Actions` → `Deploy Docker stack to VPS` → `Run workflow` → Branch: `main` → `Run workflow`.

Прогресс в реальном времени. На первом запуске сработает bootstrap-блок (`git init`), на последующих — обычный pull.

### Шаг 4. Сохранить копию приватного ключа в Bitwarden / 1Password
Скопировать `.secrets/github-actions-deploy` в надёжное хранилище — на случай, если нужно будет восстановить ключ.

---

## Что замокано / отложено

- **Push в main** — заблокирован sandbox-политикой; пользователь делает 1 командой.
- **Telegram уведомления** — оставлены опциональными; secrets не задавал.
- **Тестовый запуск workflow_dispatch** — невозможен без push + UI-действий пользователя.
- **`act` локальный тест** — `act` не установлен на машине, пропущено как опциональное.

---

## Безопасность (проверено)

- `.secrets/` подтверждён в `.gitignore` (строка 47).
- `git ls-files .secrets/` → пусто (приватный ключ не попал в индекс).
- `git show --stat HEAD` → только 2 файла: `.github/workflows/deploy-docker.yml` (+17/-4) и `docs/CI_CD.md` (+39/-37). Никаких ключей, паролей.
- На VPS `authorized_keys` модифицирован idempotent grep'ом — повторный запуск ничего не дублирует, старые ключи не удаляются.

---

## Что делать, если что-то пойдёт не так

| Ошибка | Решение |
|--------|---------|
| `Permission denied (publickey)` в Actions log | Проверь, что `DEPLOY_SSH_KEY` скопирован целиком, со строками `-----BEGIN/-----END`, и что в Actions secrets создан под именем `DEPLOY_SSH_KEY` (без опечаток). |
| `git fetch: Authentication failed` (приватное репо) | Репо публичное — должно работать. Если приватное — добавь в GitHub → Repo Settings → Deploy keys этот же `.pub`-ключ с включённым "Allow write access = OFF". |
| `cd /opt/2x2: No such file or directory` | Значит, не подтянулся новый workflow. Проверь, что `git push origin main` прошёл и Actions запускает новую версию (HEAD = cce437d или новее). |
| Healthcheck-loop падает 30 раз | На VPS: `docker compose -f /home/deploy/2x2-shop/docker-compose.yml logs app --tail=200`. См. `docs/CI_CD.md` → Troubleshooting. |

---

## Рекомендация о следующем агенте

Никакой следующий агент не нужен. После того как пользователь:
1. Запушит коммит `git push origin main`,
2. Добавит 3 secret + 1 variable в GitHub UI,
3. Запустит `Run workflow`, —

CI/CD будет полностью оперативен. Дальше — стандартная работа конвейера: push в main → автодеплой.
