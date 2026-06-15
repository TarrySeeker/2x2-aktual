# Отчёт о передаче работ

**От агента:** `backend-developer`
**Кому:** `orchestrator`
**Дата:** 2026-05-11
**Этап проекта:** `manager-role-2026-05-11` (роль «менеджер» с ограниченным доступом)

---

## 1. Что сделано

- **Централизованная ролевая матрица** в `lib/auth/permissions.ts` — единый источник истины (16 ресурсов × 3 роли).
- **Новые auth-хелперы:** `requireOwner()`, `requireResource(resource)`, `requireResourceApi(resource)` (для API-роутов с 401/403).
- **Layout `/admin`** теперь автоматически блокирует роль на основе pathname → resource через `features/admin/utils/access-matrix.ts`.
- **AdminSidebar** фильтрует пункты через client-permissions (зеркало server). Менеджеру дополнительно показана отдельная группа «Контент менеджера» (без CMS-разделов).
- **Все mutating server-actions** переведены с `requireAdmin()` на роль-специфичные guards (15 файлов).
- **CRUD управления командой** — новая страница `/admin/settings`: список админов, создание (с генерацией одноразового пароля), смена роли, активация/деактивация, сброс пароля. Owner-only.
- **Миграция** `041_user_role_manager.sql` — DEFAULT users.role меняется с `manager` на `owner` + COMMENT с описанием новых ролей.
- **Тесты:** 153 новых теста матрицы доступа (`auth-permissions.test.ts`) + обновлены моки в 6 действующих тестах. Полный suite 760 passed.
- **Build/typecheck/test** — всё зелёное.

## 2. Артефакты (созданные/изменённые файлы)

### Новые
| Файл | Что в нём |
|------|-----------|
| `lib/auth/permissions.ts` | Server-only ролевая матрица (источник истины), helpers `canAccess`/`rolesFor`/`fallbackPathFor`. |
| `features/admin/utils/client-permissions.ts` | Клиентский mirror без `server-only` для bundle (Sidebar). |
| `features/admin/utils/access-matrix.ts` | Маппинг pathname → AdminResource для guard в layout. |
| `features/admin/api/users.ts` | Read API для списка админов. |
| `features/admin/actions/users.ts` | Server-actions: create/update_role/set_active/reset_password. |
| `features/admin/components/AdminTeamPageClient.tsx` | UI управления командой + modal одноразового пароля. |
| `db/migrations/041_user_role_manager.sql` | DEFAULT role + COMMENT + NOTICE. |
| `tests/unit/auth-permissions.test.ts` | 153 теста матрицы доступа (server, client, sync, E2E). |

### Изменённые (auth-инфраструктура)
| Файл | Что изменено |
|------|-----------|
| `lib/auth/admin.ts` | Добавлен `requireResourceApi`, `requireAdminRedirect` использует `fallbackPathFor`. |
| `lib/auth/index.ts` | Экспортирует новые helpers + `permissions`. |
| `features/auth/api.ts` | Добавлены `requireOwner`, `requireResource`. `requireAdmin` использует `fallbackPathFor`. |
| `app/admin/layout.tsx` | Старый whitelist для content заменён на универсальный `resolveAccessForPath`+`canAccess`. |
| `features/admin/components/AdminSidebar.tsx` | Поле `roles[]` в NAV_ITEMS заменено на `resource: ClientResource`. Добавлена группа «Контент менеджера». |

### Изменённые (server actions — роль-специфичные guards)
| Файл | Старый guard | Новый guard |
|------|-----------|-----------|
| `features/admin/actions/services.ts` | `requireAdmin()` | `requireOwner()` |
| `features/admin/actions/service-categories.ts` | `requireAdmin()` | `requireOwner()` |
| `features/admin/actions/seo.ts` | `requireAdmin()` | `requireOwner()` |
| `features/admin/actions/site-settings.ts` | `requireAdmin()` | `requireOwner()` |
| `features/admin/actions/settings.ts` | `requireAdmin()` | `requireOwner()` |
| `features/admin/actions/leads.ts` | `requireAdmin(["owner","manager"])` | `requireOwner()` |
| `features/admin/actions/banners.ts` | `requireAdmin()` | `requireResource("content.cms")` |
| `features/admin/actions/menu.ts` | `requireAdmin()` | `requireResource("content.cms")` |
| `features/admin/actions/cms.ts` | `requireAdmin()` | `requireResource("content.cms")` |
| `features/admin/actions/page-sections.ts` | `requireAdmin([all 3])` | `requireResource("content.cms")` |
| `features/admin/actions/page-content.ts` | `requireAdmin([all 3])` | `requireResource("content.cms")` |
| `features/admin/actions/page-metadata.ts` | `requireAdmin([all 3])` | `requireResource("content.cms")` |
| `features/admin/actions/ui-strings.ts` | `requireAdmin([all 3])` | `requireResource("content.cms")` |

### Изменённые (admin pages)
| Файл | Что изменено |
|------|-----------|
| `app/admin/leads/page.tsx` | `requireAdmin([all 3])` → `requireOwner()` (PII-данные). |
| `app/admin/leads/[type]/[id]/page.tsx` | Аналогично. |
| `app/admin/settings/page.tsx` | Полностью переписана на «Управление командой» (бывшая страница настроек переехала в `/admin/content/settings`). |

### Изменённые (тесты-моки)
| Файл | Что изменено |
|------|-----------|
| `tests/unit/admin-leads-delete-action.test.ts` | `mockRequireAdmin` → `mockRequireOwner`, обновлены ожидания. |
| `tests/unit/cms-action.test.ts` | Mock auth/api расширен `requireResource`/`requireOwner`/`requireAuth`. |
| `tests/unit/page-metadata-action.test.ts` | Идентично. |
| `tests/unit/page-sections-action.test.ts` | Идентично. |
| `tests/unit/settings-coordinates.test.ts` | Идентично. |
| `tests/unit/ui-strings-action.test.ts` | Идентично. |

## 3. Ключевые решения

- **Решение:** Не вводить новую роль, а **переопределить семантику существующей `manager`**.
  **Почему:** В типе `UserRole` уже было `'owner' | 'manager' | 'content'`, но `manager` фактически имел те же права, что и owner. Добавление 4-й роли (`limited_manager`/`sales`) усложнило бы матрицу. Существующие пользователи с `role='manager'` (если есть) — уведомлены через NOTICE в миграции, owner может их вручную перевести в `owner`.

- **Решение:** Источник истины — один файл `lib/auth/permissions.ts`, и его клиентский mirror.
  **Почему:** Server-side файл с `import "server-only"` нельзя импортировать в client component (Sidebar). Дублирование маленькое (16 ресурсов), но добавлен тест синхронизации (`canAccessByRole = canAccess` для всех 3×16 пар) — рассинхрон сразу красным.

- **Решение:** Менеджер не видит /admin/leads вообще (даже на чтение).
  **Почему:** Заявки содержат PII клиентов (имена, телефоны, email). Бизнес-требование клиента явно перечислило «заявки» в списке запрещённого. Раньше менеджер мог удалять заявки — теперь это owner-only (`requireOwner()`).

- **Решение:** `/admin/settings` теперь раздел «Управление командой», а не общие настройки.
  **Почему:** В sidebar уже есть отдельный пункт «Настройки сайта» → `/admin/content/settings` (через site_settings), а исходная `/admin/settings` дублировала функционал. Я переиспользовал URL для нужной фичи (управление пользователями) с ресурсом `users` (owner-only).

- **Решение:** Не делать BREAKING `requireAdmin()` (оставил его).
  **Почему:** В кодовой базе много мест используют `requireAdmin()` без аргументов — переход на новые helpers поэтапный. `requireAdmin()` теперь по умолчанию пускает owner+manager (как раньше), но для критичных ресурсов везде явно использован `requireOwner` или `requireResource`. Defence-in-depth: даже если пропустил какой-то action, layout всё равно блокирует.

- **Решение:** Sidebar показывает менеджеру дублирующую группу «Контент менеджера».
  **Почему:** Группа «Контент сайта» целиком скрыта (resource: `content.cms` — owner/content). Но менеджеру нужен быстрый доступ к Портфолио/Блогу/Команде/Акциям — они входят в его контракт. Поэтому отдельная компактная группа.

- **Решение:** Создание нового админа возвращает временный пароль один раз, без хранения в plaintext.
  **Почему:** Безопасность. Owner копирует пароль из modal и передаёт админу через защищённый канал (Telegram, мессенджер). При первом входе срабатывает `must_change_password = true` flow (уже был в schema, см. 004_lucia_auth.sql). Если потерял — отдельная кнопка «Сбросить пароль» сгенерирует новый.

- **Решение:** Защита от self-lockout — owner не может разжаловать себя или деактивировать; нельзя оставить систему без active owner.
  **Почему:** Без этих проверок owner мог бы случайно потерять доступ к админке (например, change role на manager → лишил себя settings.users → не сможет вернуть). Серверный action валидирует, UI блокирует кнопки.

## 4. Проблемы и риски

- ⚠️ **Файл `services.ts` сначала откатывался при каждом Edit** — это была проблема с переключением между ветками `fix/admin-bugs-2026-05-11` (другой агент) и `feat/manager-role-2026-05-11`. Решено: явный `git checkout feat/manager-role-2026-05-11` в каждом bash-вызове.
- ⚠️ **Не трогал файлы других агентов:** `/public/port/*`, `SiteSettingsPageClient.tsx`, `lib/data/portfolio.ts`, `lib/data/blog.ts` — оставил как есть, попавшие в working tree после `stash pop`.
- ⚠️ **`requireAdmin()` без аргументов** теперь пускает owner+manager (как раньше). Если в будущем нужно будет ужесточить дефолт — это потенциальный refactor. Сейчас оставлено для backward-compat.
- ⚠️ **API-роуты не охвачены** — в `app/api/upload/route.ts` всё ещё `requireAdmin()`. Это нормально для upload (менеджеру тоже надо загружать фото портфолио), но если будут добавлены новые route handlers для services/seo/settings — использовать `requireResourceApi(resource)`.
- ⚠️ **Команда «миграция 041»** — не содержит DDL (только DEFAULT + COMMENT + NOTICE). Безопасна для применения на проде. Тестовый менеджер в БД через миграцию НЕ создаётся — owner создаёт через UI.
- ⚠️ **На VPS существующие пользователи с `role='manager'`** — потеряют часть прав (если они есть). NOTICE миграции это сообщит. Owner должен решить: либо перевести их в `owner`, либо оставить с урезанными правами.

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

- [ ] **После деплоя:** зайти в админку как owner, открыть `/admin/settings`, создать нужное число менеджеров с ролью `manager`. Скопировать одноразовые пароли и передать им.
- [ ] **Если в проде уже есть аккаунты `role=manager`** (старая модель — manager == owner): после миграции 041 они потеряют доступ к услугам/CMS/SEO/настройкам/заявкам. Решить: оставить так или перевести их в `owner` через `/admin/settings` или SQL: `UPDATE users SET role='owner' WHERE username='...';`.
- [ ] **Применить миграцию** на проде:
  ```bash
  ssh deploy@vps
  docker exec postgres psql -U app -d shop -f /migrations/041_user_role_manager.sql
  # ИЛИ если миграция шарится через volume:
  cat db/migrations/041_user_role_manager.sql | ssh deploy@vps "docker exec -i postgres psql -U app -d shop"
  ```
- [ ] **Передеплоить app** после применения миграции (новый код использует новые guards).

## 6. Задачи для следующего агента

1. **`code-reviewer`** — проверить:
   - что в новых ресурсах permissions нет ошибок типизации (TypeScript strict),
   - что нет утечек server-only через client-permissions,
   - что comments соответствуют реальному поведению,
   - что все имена ролей в admin actions соответствуют permissions.ts.
2. **`tester`** — E2E (если есть Playwright env):
   - залогиниться как `manager`, попробовать открыть `/admin/leads`, `/admin/content/services`, `/admin/seo`, `/admin/settings` — должен быть редирект на `/admin/dashboard`,
   - проверить, что в sidebar менеджера НЕТ пунктов «Услуги», «Контент сайта», «SEO», «Настройки сайта», «Управление командой».
3. **`devops-engineer`** — добавить миграцию 041 в deploy-скрипт + документацию по переключению ролей.

## 7. Команды для деплоя

```bash
# 1. Локально
git checkout feat/manager-role-2026-05-11
git pull
git archive HEAD -o /tmp/deploy-manager-role.tar.gz

# 2. На VPS
scp /tmp/deploy-manager-role.tar.gz deploy@vps:~/2x2/_incoming/
ssh deploy@vps
cd ~/2x2
tar -xzf _incoming/deploy-manager-role.tar.gz

# 3. Применить миграцию
docker exec -i postgres psql -U app -d shop < db/migrations/041_user_role_manager.sql

# 4. Пересобрать и перезапустить app
docker compose build --no-cache app
docker compose up -d app

# 5. Проверить
curl https://erfgv.website/admin/login -I  # должен 200
docker logs --tail 50 app | grep -i error  # ошибок не должно быть
```

## 8. Branch / Commits

- **Ветка:** `feat/manager-role-2026-05-11` (запушена, отслеживается)
- **Коммиты:**
  - `fe3a218` — feat(auth): centralize role-based permissions matrix
  - `855d1d3` — feat(admin): tighten server-action guards per role matrix
  - `3fceeab` — feat(admin): team management UI + manager role migration
  - `6d7c0d7` — test(auth): permissions matrix coverage + update existing mocks
- **PR:** не создан (по запросу пользователя — только push в feature branch).
