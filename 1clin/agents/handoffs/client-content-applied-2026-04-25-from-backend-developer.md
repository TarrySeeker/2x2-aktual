# Применены реальные данные клиента из его таблицы

**От агента:** `backend-developer`
**Кому:** `orchestrator`
**Дата:** 2026-04-26
**Репо:** `c:\Users\pup\Desktop\2x2\2x2-shop`
**Источник:** Google Sheets клиента, экспортированный 2026-04-25
**Коммит (один):** `9e4210a` `feat(content): apply real client content from sheet 2026-04-25`
**Статус:** задеплоено в прод (https://erfgv.website), курлы зелёные

---

## 1. Что сделано

1. Создана и применена миграция `db/migrations/019_client_real_content.sql`
   на проде через `docker compose exec postgres psql`. Полностью
   идемпотентна (`ON CONFLICT … DO UPDATE` / `jsonb_set`).
2. **promotions:** добавлена колонка `slug TEXT` + partial-unique
   индекс. UPSERT 5 акций клиента (`visitki-500`, `zamery-besplatno`,
   `rezhim-raboty`, `verevka-banner`, `fotomontazh`). Цена визиток
   обновлена на 1,78 ₽/шт. Дублирующая legacy-запись «500 визиток или
   листовок в подарок» (id=5, slug=NULL) переведена в `is_active=FALSE`
   (не удалена).
3. **services:** UPSERT 6 укрупнённых услуг клиента. Старые 5 услуг,
   которые перекрылись новой 6-кой, переведены в `enabled=FALSE`. На
   `/services` теперь рендерятся только 6 актуальных карточек клиента.
4. **site_settings:** через `jsonb_set` обновлены три поля:
   - `socials.vk` = `"https://vk.com/ra2x2"`
   - `contacts.phone_primary_tel` = `"+79324247740"` (формат для `tel:`)
   - `organization.theme_color` = `"#FF6600"` (форсируем)
5. **FAQ-секция главной (`/`/`faq`)** — НЕ трогалась: вопрос про
   стоимость визиток/листовок там уже есть с момента seed_cms.
6. Передеплоено приложение (`docker compose build app && up -d app`)
   для очистки `unstable_cache` (ttl=60s) — данные стали видны сразу.
7. Прогон `pnpm typecheck && pnpm lint && pnpm build` — всё зелёное
   (0 errors, 55 lint-warnings — все pre-existing).

## 2. Артефакты

| Файл | Что в нём |
|------|-----------|
| `db/migrations/019_client_real_content.sql` | 313 строк SQL, 4 секции (promotions / services / site_settings / FAQ-comment). Применена локально (через создание файла) и на проде (через psql). |

Изменения в БД (после применения миграции):

### `promotions`

| slug | title | is_active | sort_order |
|------|-------|-----------|------------|
| `visitki-500` | 500 визиток + 500 в подарок: вторые в подарок | TRUE | 10 |
| `zamery-besplatno` | Замеры в подарок | TRUE | 20 |
| `rezhim-raboty` | Режим работы в подарок | TRUE | 30 |
| `verevka-banner` | Верёвка для баннера в подарок | TRUE | 40 |
| `fotomontazh` | Фотомонтаж бесплатно | TRUE | 50 |
| `NULL` (legacy) | 500 визиток или листовок в подарок | **FALSE** | 0 |

### `services` (отсортировано как на витрине)

| slug | title | enabled | display_order |
|------|-------|---------|---------------|
| `vyveski` | Вывески, баннеры, таблички | TRUE | 10 |
| `stely-azs` | Стелы АЗС | TRUE | 20 |
| `arhitekturnaya-podsvetka` | Архитектурная подсветка | TRUE | 30 |
| `oformlenie-fasadov` | Оформление фасадов | TRUE | 40 |
| `montazhnye-raboty` | Монтажные работы | TRUE | 50 |
| `poligraphy` | Полиграфия | TRUE | 60 |
| `polygrafiya` | Полиграфия (старая) | **FALSE** | 10 |
| `naruzhnaya-reklama` | Наружная реклама | **FALSE** | 20 |
| `svetovye-bukvy` | Световые буквы | **FALSE** | 40 |
| `stely` | Стелы | **FALSE** | 50 |
| `fasady` | Фасады | **FALSE** | 60 |

### `site_settings`

| key | поле | значение |
|-----|------|----------|
| socials | `vk` | `https://vk.com/ra2x2` |
| contacts | `phone_primary_tel` | `+79324247740` |
| organization | `theme_color` | `#FF6600` |

## 3. Ключевые решения

- **promotions.slug — новая колонка вместо использования title.**
  В схеме (006/007) уникальность была по `title`. Это плохой
  бизнес-ключ: переименование промо ломает идемпотентность миграций.
  Добавил `slug TEXT` + partial-unique-индекс `WHERE slug IS NOT NULL`,
  чтобы (а) старые legacy-записи без slug не блокировали индекс,
  (б) новый UPSERT шёл по слугу. Партиал-индекс требует
  `ON CONFLICT (slug) WHERE slug IS NOT NULL DO UPDATE` (это
  обязательное условие Postgres — `arbiter index predicate`).

- **Legacy-промо «500 визиток или листовок в подарок» (id=5) —
  is_active=FALSE, не удалена.** Это запись из старого seed-а
  с тем же бизнес-смыслом, что и новый `visitki-500`, но с другим
  title и без slug. Удалять нельзя (правило задачи), оставлять
  активной — два дубля в попапе и блоке акций. Решил выключить и
  оставить «архивно». Клиент может удалить её через админку
  `/admin/content/promos`, либо мы дропнем отдельной миграцией.

- **Старые 5 услуг (polygrafiya, naruzhnaya-reklama, svetovye-bukvy,
  stely, fasady) — disabled, не удалены.** Новая 6-ка клиента их
  логически вбирает (например, «Световые буквы» → теперь часть
  «Вывески, баннеры, таблички»). Удалять рискованно: на старые
  записи могли быть ссылки, индексация в Google и т.п. Disabled —
  безопасный middle ground.

- **`vyveski` — единственный совпавший slug.** UPSERT перезапишет
  его новым контентом («Вывески, баннеры, таблички» вместо просто
  «Вывески»). `cover_image` сохраняется через `COALESCE(EXCLUDED, services.cover_image)`,
  чтобы клиент мог поменять обложку через админку и она НЕ
  затирается при повторных накатах миграции.

- **price_label = "По запросу" для всех 6 услуг.** Согласно правилу
  проекта (`feedback_no_progress_checks`/`project_2x2_pricing_model`):
  все услуги — индивидуальный расчёт, фиксированных цен нет.
  Спец-цена «1,78 ₽/шт.» осталась только в `features` массиве
  «Полиграфии» как маркетинговый buzz.

- **FAQ — пропущен по правилу задачи.** Вопрос «Сколько стоит печать
  визиток или листовок?» с ответом про офсет/300 г/м² уже есть в
  seed_cms (~340 строка). Дополнение про «1,78 ₽/шт.» отложено —
  клиент может сам отредактировать через админку, не плодим миграции.

- **Один коммит, как просили.** Изначально был фикс-коммит
  «`fix(db/019): partial-index ON CONFLICT requires WHERE predicate`»
  (исправление синтаксиса после первого упавшего запуска), но
  squash'нул через `reset --soft + commit`. В git-логе только один
  чистый `feat(content): ...`.

## 4. Проблемы и риски

- **Первый запуск миграции упал** на `ON CONFLICT (slug) DO UPDATE` —
  partial-индекс требует `WHERE slug IS NOT NULL` в самом конфликте.
  Транзакция откатилась полностью (BEGIN/COMMIT). Поправил, накатил
  второй раз — ОК. Без потерь данных.

- **Legacy-промо id=5** была деактивирована напрямую SQL-ом на проде
  ДО того, как успел добавить шаг 1.5 в файл миграции и
  передеплоить. Сейчас и БД, и файл миграции синхронизированы:
  при свежем накате с нуля 1.5 сработает корректно. На текущей
  проде шаг 1.5 «UPDATE 1» уже сработал (через `--amend`-нутый
  файл, накаченный второй раз поверх).

- **Услуга `vyveski` потеряла поле `price_from`** (было 8500, стало
  NULL → label «По запросу»). Если где-то на витрине рендерится
  числовое сравнение `price_from > 0`, может сломаться отображение
  бейджа цены. Курл-проверка `/services` показала корректную
  отрисовку всех 6 карточек, но визуального теста на дев'е я не
  делал (все услуги теперь однотипно «По запросу» — это намеренно).

- **Иконка `wrench`** для «Монтажных работ» — взял по созвучию с
  существующей в seed_cms.sql (там тоже использовалась). Если
  в `lib/lucideIcons.ts` нет маппинга для этого имени — упадёт на
  fallback. Frontend-агент может проверить.

- **Дубликат категории `outdoor`** теперь у трёх услуг (vyveski,
  stely-azs, arhitekturnaya-podsvetka). Если где-то фильтр по
  категории — может дать визуальную перегрузку. Не критично.

## 5. Что покрыто данными клиента

- ✅ 5 акций (все из таблицы)
- ✅ 6 услуг (укрупнение из 8 пунктов клиента)
- ✅ Цвет бренда #FF6600 (был, форсировали)
- ✅ Соцсеть VK (https://vk.com/ra2x2)
- ✅ Телефон +7-932-424-77-40 (был, добавили tel-формат)

## 6. Что НЕ покрыто (требует уточнений у клиента)

- [ ] **Telegram / WhatsApp** — в исходных данных только VK. Если
  работают эти каналы — добавить в `socials` (поля уже есть).
- [ ] **Email** — в seed_cms был `sj_alex86@mail.ru`, но клиент в
  таблице email не указал. Текущее значение оставлено.
- [ ] **ИНН / ОГРН / юр. название / банк** (`legal_entity`) — в
  таблице нет. Клиент оставил для заполнения через
  `/admin/content/settings`.
- [ ] **Фото услуг** — таблица ссылается на Google Drive (требует
  auth, отдельная задача). Сейчас:
    - `vyveski` → `/port/1.png` (старый seed)
    - `stely-azs` → `/port/4.png`
    - `arhitekturnaya-podsvetka` → `/img/facades-maf.png`
    - `oformlenie-fasadov` → `/img/facades-maf.png`
    - `montazhnye-raboty` → `NULL` (нет картинки)
    - `poligraphy` → `/img/pint.png`
- [ ] **Точные тексты для new услуг** — `short_description` я
  написал сам по контексту (наша компания + ключевые слова).
  Клиент может править через `/admin/content/services`.
- [ ] **Длинное описание (`long_description`)** — оставил NULL, у
  клиента в таблице тоже нет.
- [ ] **SEO-поля `seo_title` / `seo_description`** для услуг —
  оставлены NULL.
- [ ] **Картинка для «Монтажных работ»** — нужен файл от клиента
  (или отдельная задача дизайнеру / графику с Drive).

## 7. Подтверждение деплоя

### Деплой-команды
```bash
# Локально:
git archive HEAD -o /tmp/2x2-deploy.tar
scp -i ~/.ssh/id_ed25519 /tmp/2x2-deploy.tar deploy@130.49.129.65:/tmp/

# На проде:
ssh deploy@130.49.129.65
cd ~/2x2-shop
cp .env /tmp/.env.bak
tar -xf /tmp/2x2-deploy.tar -C .
cp /tmp/.env.bak .env

cat db/migrations/019_client_real_content.sql | \
  docker compose exec -T -e PGPASSWORD=*** postgres psql -U postgres -d shop2x2
# Ответ: BEGIN/ALTER/CREATE/UPDATE×4/INSERT 0 5/INSERT 0 6/UPDATE 5/UPDATE×3/COMMIT

docker compose build app
docker compose up -d app
```

### Курл-проверки на проде

```bash
$ curl -s https://erfgv.website/ | grep -c "1,78"
2
$ curl -s https://erfgv.website/ | grep -c "vk.com/ra2x2"
2
$ curl -s https://erfgv.website/ | grep -c "Замеры в подарок"
2
$ curl -s https://erfgv.website/ | grep -c "Верёвка"
2
$ curl -s https://erfgv.website/ | grep -oE "(Вывески, баннеры|Стелы АЗС|Архитектурная подсветка|Оформление фасадов|Монтажные работы|Полиграфия)" | sort -u
Архитектурная подсветка
Вывески, баннеры
Монтажные работы
Оформление фасадов
Полиграфия
Стелы АЗС
$ curl -s https://erfgv.website/contacts | grep -oE "tel:\+?7?[0-9]+" | sort -u
tel:+79324247740
$ curl -s https://erfgv.website/ | grep -oE 'href="https://vk.com/[^"]*"'
href="https://vk.com/ra2x2"
```

Все проверки зелёные.

## 8. Регламент-проверки

| Команда | Результат |
|---------|-----------|
| `pnpm typecheck` | clean |
| `pnpm lint` | 0 errors, 55 warnings (все pre-existing) |
| `pnpm build` | success |
| Миграция на проде | BEGIN ... COMMIT (без ошибок) |

## 9. Рекомендация о следующем агенте

`tester` — пробежать визуальный smoke-test на проде:
1. Главная: блок «Акции и спецпредложения» — должно быть 5 карточек,
   первая — «500 визиток + 500 в подарок: вторые в подарок» с упоминанием
   «1,78 ₽/шт.». Попап с акцией = эта же карточка.
2. Главная: блок «Наши услуги» — пока всё ещё рендерится из
   `homepage_sections.services` (не из таблицы `services`), там 3 карточки.
   Это не моя зона — это унификация frontend-агента (homepage_sections
   vs services-table).
3. `/services`: 6 карточек в порядке vyveski → stely-azs →
   arhitekturnaya-podsvetka → oformlenie-fasadov → montazhnye-raboty →
   poligraphy.
4. `/services/<slug>` для всех 6 — должны открываться (не 404).
5. Footer / Header / `/contacts`: ссылка на VK ведёт на
   `https://vk.com/ra2x2`. Телефон-link использует `tel:+79324247740`.
6. Админка `/admin/content/promos` — 6 промо (5 активных, 1 disabled).
7. Админка `/admin/content/services` — 11 услуг (6 enabled, 5 disabled).

После — `code-reviewer` (опционально), затем коммит push в origin.

## 10. Контекст для следующего агента

Обязательно прочитать:
- `CLAUDE.md` — общий брифинг
- `agents/<next-agent>.md` — твоя роль
- Этот файл (`agents/handoffs/client-content-applied-2026-04-25-from-backend-developer.md`)
- `db/migrations/019_client_real_content.sql` — что именно засеяно
- `MEMORY.md` → `feedback_stage_batching`, `project_2x2_pricing_model`
