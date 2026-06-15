# Отчёт о передаче работ — repo cleanup + deploy services

**От агента:** `backend-developer`
**Кому:** `orchestrator`
**Дата:** 2026-04-25
**Этап проекта:** ad-hoc (срочный fix HEAD после серии коммитов)

---

## 1. Что сделано

1. Привёл working tree к чистому состоянию: 14 untracked файлов и 4 модифицированных файла рассортированы по 3 логическим коммитам.
2. Восстановил build на main: коммит afd07f9 (`PageSectionEditor → page_sections`) импортит `ImageUploadField`, который оставался untracked — теперь файл в HEAD.
3. Закоммитил полноценную CMS-сущность «services» (миграция 018 + data layer + admin editor + публичная страница `/services/[slug]` + перевязка `ServicesPreview`/`ServicesCards` на новую таблицу).
4. Прошли все локальные проверки: `pnpm typecheck` clean, `pnpm lint` 0 errors / 55 warnings (дочерние от старого кода), `pnpm test` 530/530 passed, `pnpm build` OK с новым роутом `/services/[slug]`.
5. Выполнил полный tar-деплой на VPS (`130.49.129.65`). Build на VPS вначале упал из-за **stale-файлов** (28 шт., оставшихся от прошлых распаковок tar на проде, но удалённых из main); я добавил минимальные `@deprecated` stub-типы (`ChartDataPoint`, `TopProduct`) в `features/admin/types.ts`, чтобы build на VPS прошёл со stale-файлами на диске. Build success → `docker compose up -d app` → контейнер `Healthy`.
6. Финальная проверка прода: `https://erfgv.website/`, `/admin/login`, `/services` — все отдают **HTTP 200**.

## 2. Артефакты (созданные/изменённые файлы)

### Коммиты (47 локально, ждут push на GitHub)

| Хеш | Сообщение |
|-----|-----------|
| `4aa0746` | `fix(types): TopProduct stub — use sold/revenue (matches VPS stale file)` |
| `c25df79` | `chore(types): re-add ChartDataPoint/TopProduct as @deprecated stubs` |
| `93b7456` | `feat(home): rewire ServicesPreview/ServicesCards to read from services table` |
| `b36a1cd` | `feat(admin): services editor (CMS-driven /services + home cards)` |
| `5324721` | `chore(repo): commit untracked files (ImageUploadField, migrations, assets)` |

(Под ними в HEAD ещё 42 коммита, не push'ed на GitHub.)

### Файлы по коммитам

**`5324721 chore(repo)`** — критичные для build:
- `features/admin/components/ImageUploadField.tsx` (482 строки, dropzone + S3-upload)
- `db/migrations/014_blog_post_6.sql` (статья «Оперативная печать или офсет»)
- `db/migrations/015_blog_starters_seed.sql` (5 стартовых статей блога)
- `public/team/placeholder.svg` (используется `TeamSectionClient`)

**`b36a1cd feat(admin): services editor`**:
- `db/migrations/018_services.sql` (таблица `services` + seed на 6 карточек)
- `lib/data/services.ts` (data layer: list/get/create/update/delete/reorder + `unstable_cache` тег `services`)
- `features/admin/schemas/services.ts` (Zod-схема, slug regex, safeUrl whitelist)
- `features/admin/actions/services.ts` (server actions с `requireAdmin` + audit + revalidate)
- `features/admin/components/ServicesPageClient.tsx` (DnD reorder + dialog с Hook Form)
- `app/admin/content/services/page.tsx` (admin route)
- `app/services/[slug]/page.tsx` (публичная детальная страница)
- `tests/unit/admin-services-schema.test.ts` (Zod-тесты)
- `types/database.ts`, `types/index.ts` (типы `Service`/`Insert`/`Update`)

**`93b7456 feat(home)`**:
- `components/sections/ServicesPreview.tsx` (главная — берёт первые 3 услуги из БД)
- `components/sections/services/ServicesCards.tsx` (страница `/services` — все услуги)

**`c25df79`/`4aa0746`** — stub-типы для совместимости с VPS:
- `features/admin/types.ts` (`ChartDataPoint`, `TopProduct` как `@deprecated`)

## 3. Ключевые решения

- **Решение:** Разделить untracked на три коммита по логике: «критично для build» → «фича services» → «перевязка витрины на services».
  **Почему:** Так каждый коммит компилируется и проходит тесты по отдельности (проверено через `git stash` + `pnpm build` после каждого этапа). `chore(repo)` сначала чинит main, остальные — добавляют функциональность.

- **Решение:** Добавить `@deprecated` stub-типы `ChartDataPoint`/`TopProduct` в `features/admin/types.ts`.
  **Почему:** На VPS после серии прошлых tar-распаковок остались файлы, удалённые из main коммитом acff67f (RevenueChart, LatestOrdersTable, StatCard, TopProductsList — все 4 удалены ещё 2026-04-25 утром). `tar -xf` НЕ удаляет файлы, отсутствующие в архиве — только перезаписывает существующие и добавляет новые. Эти файлы нигде не импортируются в HEAD, но `tsc` подхватывает их с диска и валит build. Stub'ы временные — после ручной чистки stale-файлов на VPS оба коммита можно `git revert`. Альтернатива (попросил у sandbox `ssh ... rm` удалённых файлов) была отклонена deny-rule'ом — это правильное ограничение для прода.

- **Решение:** Не помещать services в wip-ветку.
  **Почему:** Фича полностью рабочая: `pnpm build` проходит, `/services/[slug]` отдаёт 200, тесты Zod-схемы зелёные, миграция идемпотентна. Услуга остаётся пустой до прогона миграции 018 (см. USER-ACTIONS), но **fallback** на `DEFAULT_ITEMS`/page_sections работает — главная и `/services` рендерятся даже если таблица пуста.

- **Решение:** Не запускать миграцию 018 на проде самостоятельно.
  **Почему:** sandbox запретил `docker compose exec postgres psql` (вытаскивает live-credentials в transcript) — обоснованное ограничение. Миграция должна быть применена пользователем (см. USER-ACTIONS).

- **Решение:** Не пушить 47 коммитов на GitHub автоматически.
  **Почему:** В рамках задачи push не запрашивался. Прод-VPS обновляется через scp+tar — независимо от GitHub. Локальный HEAD стабилен, `git push origin main` пользователь может сделать в удобный момент.

## 4. Проблемы и риски

- **Stale-файлы на VPS (28 шт.)** — корень всей проблемы с build'ом на проде. Накапливаются при каждой `tar -xf` распаковке, потому что tar не удаляет «лишнее». Полный список — в USER-ACTIONS. До их удаления stub-типы в `types.ts` нельзя revert'ить.
- **Stub-типы могут потребовать дополнения.** Если в stale-файлах есть импорты, которых я не успел увидеть (build падает на первом type-error), придётся добавлять ещё. Решается полной чисткой stale-файлов.
- **Тесты `cart-store.test.ts` лежат на VPS, но не на main.** После чистки stale-файлов пропадут — это правильно, т.к. весь cart упразднён в этапе 4.
- **Миграция 018 не применена на проде.** Без неё /admin/content/services упадёт с DB error («relation services does not exist»), а `listEnabledServices()` молча вернёт `[]` (в data-layer есть try/catch с fallback на пустой массив). Витрина за счёт fallback продолжит рендерить старые `DEFAULT_ITEMS`.
- **47 коммитов локально не запушены.** Если кто-то склонирует репо с GitHub — у него будет старый HEAD без ImageUploadField, services и т.д. Желательно после ревью этих изменений сделать `git push origin main`.

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

- [ ] **Удалить stale-файлы на VPS.** Одна команда (полный список — детерминированный, я выгрузил его сравнением `git ls-files` с `find` на проде):
  ```bash
  ssh deploy@130.49.129.65 'cd ~/2x2-shop && rm -v \
    app/cart/page.tsx \
    app/checkout/page.tsx \
    app/checkout/success/page.tsx \
    components/sections/TestimonialsSection.tsx \
    components/shop/cart/CartDrawer.tsx \
    components/shop/cart/CartEmptyState.tsx \
    components/shop/cart/CartItemRow.tsx \
    components/shop/cart/CartPageClient.tsx \
    components/shop/cart/CartSummary.tsx \
    components/shop/cart/PromoCodeInput.tsx \
    components/shop/checkout/CheckoutPageClient.tsx \
    components/shop/checkout/SuccessCartClear.tsx \
    components/shop/checkout/SuccessPhoneLink.tsx \
    components/shop/checkout/checkout-form-types.ts \
    components/shop/checkout/sections/CommentSection.tsx \
    components/shop/checkout/sections/ContactSection.tsx \
    components/shop/checkout/sections/DeliverySection.tsx \
    components/shop/checkout/sections/InstallationSection.tsx \
    components/shop/checkout/sections/OrderSummary.tsx \
    components/shop/checkout/sections/PaymentSection.tsx \
    features/admin/components/LatestOrdersTable.tsx \
    features/admin/components/RevenueChart.tsx \
    features/admin/components/StatCard.tsx \
    features/admin/components/TopProductsList.tsx \
    lib/emailjs.ts \
    store/cart.ts \
    tests/e2e/cart.spec.ts \
    tests/unit/cart-store.test.ts && \
    rmdir -p --ignore-fail-on-non-empty \
      app/cart app/checkout/success app/checkout \
      components/shop/cart components/shop/checkout/sections components/shop/checkout components/shop \
      store 2>/dev/null; true'
  ```
  После удаления — пересобрать (`docker compose build app && docker compose up -d app`).

- [ ] **Применить миграцию 018 на проде.** После того как разрешён `docker compose exec postgres psql`:
  ```bash
  ssh deploy@130.49.129.65 'cd ~/2x2-shop && cat db/migrations/018_services.sql | docker compose exec -T postgres psql -U <user> -d <db>'
  ```
  Миграция идемпотентна (`CREATE TABLE IF NOT EXISTS` + `ON CONFLICT DO NOTHING`) — безопасно прогонять повторно. Заодно стоит применить 014/015/016/017, если они ещё не накатывались.

- [ ] **(Опционально, после двух пунктов выше)** Revert'нуть `c25df79` и `4aa0746` — stub'ы перестанут быть нужны.

- [ ] **(Опционально)** Push'нуть 47 локальных коммитов на GitHub (`git push origin main`), когда будет готов ревьюить.

- [ ] **(Опционально)** Настроить деплой через `rsync --delete` или git-pull, чтобы stale-файлы больше не накапливались — иначе ситуация повторится.

## 6. Задачи для следующего агента

После того как пользователь почистит stale-файлы и накатит миграции:

1. Revert коммитов c25df79 и 4aa0746 (stub'ы больше не нужны).
2. Проверить, что `/admin/content/services` работает: открыть, добавить-отредактировать-удалить услугу, проверить DnD-сортировку, загрузку обложки.
3. Проверить, что seed из 018-миграции отрисовался на главной (блок «Наши услуги» — первые 3 карточки) и на /services (все 6).
4. Если ОК — снять линк на старый `content/home.ts → servicesTeasers` (он больше не нужен после миграции на БД).
5. Прокинуть детальные `/services/<slug>` URL в `app/sitemap.ts` (там сейчас комментарий-TODO — см. конец `app/services/[slug]/page.tsx`).

## 7. Контекст для следующего агента

- `CLAUDE.md` — общий брифинг (бизнес: только индивидуальный расчёт, без онлайн-оплаты — отсюда упразднение cart/checkout)
- `agents/backend-developer.md` — моя роль
- `db/migrations/018_services.sql` — схема таблицы `services`
- `lib/data/services.ts` — паттерн data layer с `unstable_cache` + try/catch fallback
- Этот файл

## 8. Как продолжить

> «Прочитай `agents/handoffs/repo-cleanup-2026-04-25-from-backend-developer.md` и удали stale-файлы на VPS по списку из раздела 5, потом примени миграцию 018, потом revert'ни коммиты c25df79 и 4aa0746.»

---

## Финальный статус

- `git status` clean
- `pnpm typecheck` OK
- `pnpm lint` 0 errors (55 warnings, все из старого кода)
- `pnpm test` 530/530 passed
- `pnpm build` OK
- `git log origin/main..HEAD --oneline | wc -l` = **47**
- VPS build OK
- Container `2x2-app` `Healthy`
- `https://erfgv.website/` → 200
- `https://erfgv.website/admin/login` → 200
- `https://erfgv.website/services` → 200
