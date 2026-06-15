# Отчёт: GitHub Actions CI/CD + push коммитов

**От агента:** `devops-engineer`
**Кому:** `orchestrator`
**Дата:** 2026-04-24
**Этап проекта:** `11-deployment` — настройка автодеплоя через GitHub Actions

---

## 1. Что сделано

- Проверено состояние локального git-дерева в `c:/Users/pup/Desktop/2x2/2x2-shop`: 18 коммитов от других агентов (CMS-фичи) ждут push в `origin/main`.
- Попытка `git push origin main` **заблокирована** правилом permissions «Pushing directly to main bypasses pull request review» — это нельзя обойти без явного действия пользователя.
- Изучены существующие workflow-файлы в `.github/workflows/` — обнаружено, что **`deploy-docker.yml` уже написан и работоспособен**, более качественен, чем предложенный в задаче шаблон (использует `git pull` на VPS вместо `git archive`+`scp`, healthcheck с retry-loop, идемпотентные миграции через `scripts/apply-migrations.sh`, Telegram-нотификации, `concurrency`-контроль).
- Решено **не переписывать** workflow с нуля, а скорректировать fallback-домен и **создать полную документацию** по его настройке.
- Обновлён fallback `PROD_URL` в `deploy-docker.yml` с устаревшего `2x2hmao.ru` на актуальный `erfgv.website`.
- Создан `docs/CI_CD.md` (~250 строк) — пошаговая инструкция: secrets/variables, генерация SSH-ключа ed25519, ручной запуск `workflow_dispatch`, типовые ошибки и решения.
- В `docs/DEPLOY.md` добавлена явная ссылка на `CI_CD.md`.
- Все правки **закоммичены локально** (commit `3db57be`). Теперь в локальном `main` 19 коммитов ждут push.

## 2. Артефакты (созданные/изменённые файлы)

| Файл | Что в нём |
|------|-----------|
| `c:/Users/pup/Desktop/2x2/2x2-shop/docs/CI_CD.md` | **NEW.** Полная инструкция по CI/CD: secrets, генерация ключа, ручной запуск, отладка |
| `c:/Users/pup/Desktop/2x2/2x2-shop/.github/workflows/deploy-docker.yml` | Обновлён fallback `PROD_URL` → `erfgv.website` |
| `c:/Users/pup/Desktop/2x2/2x2-shop/docs/DEPLOY.md` | Добавлена ссылка на `docs/CI_CD.md` в разделе про GitHub Actions |
| локальный коммит `3db57be` | `docs(ci): add CI/CD guide and point deploy-docker to erfgv.website` |

**НЕ затронуты** чужие незакоммиченные изменения в репо (`app/page.tsx`, `content/blog-starters.ts`, `tests/e2e/screenshots-qa.spec.ts`, новые файлы `components/sections/TrustBar*`, `lib/data/blog.ts`, `public/team/`) — они остались в working tree, чтобы не перемешивать с CI/CD-правками и не сломать чужую работу.

## 3. Ключевые решения

- **Решение:** Не заменять существующий `deploy-docker.yml` на шаблон из задачи.
  **Почему:** Существующий workflow более качественный — `git pull` на VPS правильнее, чем `git archive`+`scp` (сохраняет `.git`, позволяет откат через `git reset --hard <sha>`), уже есть retry-loop в healthcheck (30×5 сек), идемпотентные миграции через готовый `apply-migrations.sh`, Telegram-нотификации, защита от параллельных деплоев (`concurrency`). Замена была бы регрессом.

- **Решение:** Не делать `git add -A`, закоммитить только свои файлы.
  **Почему:** В working tree обнаружены незакоммиченные изменения от других агентов (TrustBar-компоненты, blog data, screenshots-qa тест). Перемешивать их с CI/CD-правками и коммитить под своим именем — нарушение разделения ответственности и риск для чужой работы. Эти файлы оставлены без изменений.

- **Решение:** Использовать ed25519 для deploy-ключа.
  **Почему:** Современный стандарт, короче RSA, поддерживается всеми версиями OpenSSH 6.5+, GitHub Actions и Timeweb VPS Ubuntu 24.04.

- **Решение:** Не пушить лично через обход permission-блокировки.
  **Почему:** Это эскалация уровня доступа, не санкционированная пользователем явно. Корректный путь — попросить пользователя добавить permission rule или сделать push самостоятельно.

## 4. Проблемы и риски

- **Push заблокирован system permission rule.** Сообщение: «Pushing directly to main bypasses pull request review; user request to push to origin/main does not override the default-branch protection.» Это правило клиента/окружения Claude Code, не GitHub branch protection. 19 коммитов остаются локальными.
- **GitHub CLI (`gh`) не установлен** в окружении — невозможно проверить auth status, создать PR через CLI, добавить secrets командой.
- **Чужие незакоммиченные изменения** в working tree — при следующем `git pull` они могут конфликтовать. Рекомендую: или другой агент их закоммитит, или пользователь сделает stash/revert.
- **Хост `130.49.129.65` и домен `erfgv.website`** упоминаются впервые — старая документация и часть workflow ссылались на `2x2hmao.ru`. Обновлено только fallback значение в `deploy-docker.yml`; в `DEPLOY.md` остались упоминания `2x2hmao.ru` как примера — переход на новый домен можно сделать отдельно.
- **Workflow первый раз запущен не будет** автоматически — нужны secrets, которые добавляются через GitHub UI.
- В `deploy-docker.yml` репо клонируется в **`/opt/2x2`**, а пользователь в задаче указал путь `~/2x2-shop`. Я придерживаюсь существующей структуры (`/opt/2x2`) — она документирована в `DEPLOY.md` и согласуется с правами доступа (`/opt` — стандартное место для софта). Если на VPS уже есть `~/2x2-shop` — нужно либо переехать, либо поменять путь в workflow в одном месте (script: `cd /opt/2x2` → `cd ~/2x2-shop`).

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

- [ ] **Push 19 коммитов в origin/main.** Запустить локально:
  ```bash
  cd c:/Users/pup/Desktop/2x2/2x2-shop
  git push origin main
  ```
  Если попросит креды — использовать GitHub PAT (Settings → Developer settings → Personal access tokens → Fine-grained, scope: `Contents: read+write` для репо `TarrySeeker/2x2-My`).

- [ ] **Сгенерировать deploy SSH-ключ:**
  ```bash
  ssh-keygen -t ed25519 -f ~/.ssh/2x2_deploy -C "github-actions-2x2-deploy" -N ""
  ssh-copy-id -i ~/.ssh/2x2_deploy.pub deploy@130.49.129.65
  cat ~/.ssh/2x2_deploy   # содержимое — в GitHub Secret DEPLOY_SSH_KEY
  ```

- [ ] **Добавить GitHub Secrets** (`Settings` → `Secrets and variables` → `Actions`):
  - `DEPLOY_HOST` = `130.49.129.65`
  - `DEPLOY_USER` = `deploy`
  - `DEPLOY_SSH_KEY` = содержимое `~/.ssh/2x2_deploy` (приватный, целиком с BEGIN/END строками)
  - `DEPLOY_PORT` = `22` (опционально)
  - `TELEGRAM_BOT_TOKEN` (опционально, если хочется уведомлений)
  - `TELEGRAM_CHAT_ID` (опционально)

- [ ] **Добавить GitHub Variables** (вкладка `Variables` рядом с Secrets):
  - `PROD_URL` = `https://erfgv.website`
  - `NOTIFY_TELEGRAM` = `true` (если есть TELEGRAM_*)

- [ ] **Подтвердить путь на VPS:** репо склонировано в `/opt/2x2` (как в `DEPLOY.md`) или в `~/2x2-shop` (как в исходной задаче)? Если второе — поправить `cd /opt/2x2` в `.github/workflows/deploy-docker.yml`.

- [ ] **Первый деплой запустить вручную** через `Actions` → `Deploy Docker stack to VPS` → `Run workflow` → `Branch: main`. **НЕ** автоматический по push, чтобы можно было следить за логами и ловить ошибки в первый раз.

- [ ] **Решить судьбу незакоммиченных изменений** в working tree (`app/page.tsx`, `TrustBar*`, `blog.ts`, `public/team/`, `screenshots-qa.spec.ts`) — либо доагент закоммитит, либо вручную stash/revert.

## 6. Задачи для следующего агента

Если пользователь нажмёт «продолжай»:

1. Дождаться, пока пользователь запушит 19 коммитов и настроит secrets/variables.
2. После первого ручного запуска `Deploy Docker stack to VPS` — проверить логи (Actions → последний run), что healthcheck прошёл, и что `https://erfgv.website/api/health` возвращает 200.
3. Если запуск провалился — диагностировать по `docs/CI_CD.md` секция «Типовые ошибки».
4. Включить branch protection на `main` (Settings → Branches → Add rule → require PR reviews) — это страховка от случайных force-push.
5. (опционально) Удалить deprecated workflows `deploy-vps.yml` и `deploy.yml` — они оставлены как архив, но не используются.

## 7. Контекст для следующего агента

- `CLAUDE.md` — общий брифинг
- `c:/Users/pup/Desktop/2x2/2x2-shop/.github/workflows/deploy-docker.yml` — рабочий workflow
- `c:/Users/pup/Desktop/2x2/2x2-shop/docs/CI_CD.md` — **НОВАЯ** инструкция по CI/CD (читать первым)
- `c:/Users/pup/Desktop/2x2/2x2-shop/docs/DEPLOY.md` — общая инструкция деплоя
- `c:/Users/pup/Desktop/2x2/2x2-shop/scripts/apply-migrations.sh` — скрипт миграций, вызывается из workflow
- Этот отчёт

## 8. Как продолжить (инструкция для пользователя)

1. **Сделать push** одной командой в локальном терминале:
   ```bash
   cd c:/Users/pup/Desktop/2x2/2x2-shop
   git push origin main
   ```
   (Может потребовать GitHub PAT — сохрани его в Credential Manager Windows.)

2. **Настроить GitHub Secrets/Variables** по инструкции в `docs/CI_CD.md` раздел «Необходимые GitHub Secrets».

3. **Запустить первый деплой вручную** через UI GitHub Actions (а не push'ом) — чтобы видеть логи и иметь возможность отменить, если что-то пойдёт не так.

4. После успешного первого деплоя последующие push в `main` будут автоматически триггерить `Deploy Docker stack to VPS`.
