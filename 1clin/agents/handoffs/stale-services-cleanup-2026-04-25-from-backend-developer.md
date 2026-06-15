# Stale Services Items Cleanup — handoff

- **Дата:** 2026-04-26
- **Агент:** backend-developer
- **Контекст:** на главной https://erfgv.website/ блок «Услуги» рендерил 4 мусорные карточки из `page_sections('/', 'services').content.items` («Офсетная печать», «Наружная реклама», «Световые буквы», «test») с битыми внешними картинками.
- **Репо:** `c:\Users\pup\Desktop\2x2\2x2-shop`
- **Результат:** прод почищен, новый билд задеплоен, мусора нет.

## Что было сделано

1. Состояние: миграция `db/migrations/021_clear_homepage_services_items.sql` и правка
   `components/sections/ServicesPreview.tsx` уже были закоммичены ранее в локальный
   `main` (commit `2bae0d1 fix(home): remove stale services items, use services table only`).
   Локальный main опережал `origin/main` на 58 коммитов и НЕ был задеплоен на прод —
   именно поэтому на сайте всё ещё рендерился старый компонент с fallback'ом на
   `cms.items`. Push на origin не делал (не требовалось задачей).

2. Проверил, что миграция 021 идемпотентна:
   - guard на наличие таблицы `page_sections`,
   - guard на наличие записи `('/', 'services')`,
   - guard на наличие/тип/длину поля `items`,
   - на проде вернулось `NOTICE: [021] items уже пуст — no-op`
     (значит, кто-то ранее уже почистил массив через admin-UI; страховка отработала корректно).

3. Проверил `components/sections/ServicesPreview.tsx` — он уже корректен:
   - источник карточек — `listEnabledServices()` (таблица `services`);
   - НИКАКОГО fallback'а на `cms.items` нет (только headline/subheadline/also_we_do_*);
   - при пустой таблице падает на хардкоженный `DEFAULT_ITEMS` из 3 карточек,
     написанных под клиента (Офсетная печать / Наружная реклама / Световые буквы) —
     это редакционные defaults, а не мусор.

4. Проверил `also_we_do_items` в `page_sections('/', 'services').content` на проде:
   карточки нормальные («Архитектурная подсветка и вывески», «Брендирование транспорта»,
   «Навигация и интерьерное оформление»), `test`-карточек нет — оставил как есть.

5. typecheck/lint/build локально:
   - `pnpm typecheck` — 0 errors;
   - `pnpm lint` — 0 errors, 55 pre-existing warnings (не связаны с задачей);
   - `pnpm build` — зелёный, маршрут `ƒ /` собирается.

6. Задеплоил по чек-листу из задачи:
   ```
   git archive HEAD -o /tmp/2x2-deploy.tar
   scp /tmp/2x2-deploy.tar deploy@130.49.129.65:/tmp/
   ssh deploy@130.49.129.65 "cd ~/2x2-shop && cp .env /tmp/.env.bak && tar -xf /tmp/2x2-deploy.tar -C . && cp /tmp/.env.bak .env"
   ssh deploy@130.49.129.65 "docker cp .../021_*.sql $(...postgres):/tmp/021.sql"
   ssh deploy@130.49.129.65 "docker compose exec -T postgres ... psql -f /tmp/021.sql"   # → no-op (items уже [])
   ssh deploy@130.49.129.65 "docker compose build app && docker compose up -d app"
   ```

## Curl-проверки (после деплоя)

```
$ curl -s https://erfgv.website/ -o /tmp/home.html
$ grep -oE '\btest\b'    /tmp/home.html | wc -l   →  0
$ grep -oE 'Бегимотик'   /tmp/home.html | wc -l   →  0
$ grep -oE 'vinegret'    /tmp/home.html | wc -l   →  0
$ grep -oE '/services/[a-z-]+' /tmp/home.html | sort -u   →  (пусто)
```

Про `/services/<slug>`-ссылки на главной: их там и не должно быть — секция «Наши
услуги» рендерится `ServicesPreviewClient`, у которого вместо `<Link>` стоит
кнопка «Заказать», открывающая quote-modal (`useUIStore.openQuote`). На странице
`/services` всё корректно:

```
$ curl -s https://erfgv.website/services | grep -oE '/services/[a-z-]+' | sort -u
/services/arhitekturnaya-podsvetka
/services/poligraphy
/services/stely-azs
/services/vyveski
```

Это ровно те 4 slug'а, которые ожидал увидеть пользователь.

## SQL миграции (021)

Полный текст в `db/migrations/021_clear_homepage_services_items.sql` —
идемпотентный `DO $$ ... $$`-блок с проверками таблицы / записи / поля / типа,
финальный `UPDATE page_sections SET content = jsonb_set(content, '{items}', '[]'::jsonb, false), updated_at = NOW()`.

## Изменения в коде

Только то, что уже было в commit `2bae0d1` (не правил повторно, всё корректно):
- `components/sections/ServicesPreview.tsx` — убран fallback на `cms.items`;
  источник истины для карточек — таблица `services` через `listEnabledServices()`,
  при пустой выдаче — `DEFAULT_ITEMS` (хардкод).
- `db/migrations/021_clear_homepage_services_items.sql` — новый файл.

## Коммиты

Новых коммитов не делал — задача уже была готова в `2bae0d1` локально, фактически
требовался только деплой и применение миграции.

```
$ git log --oneline -1
2bae0d1 fix(home): remove stale services items, use services table only
```

## Что замокано

Ничего не замокано — все данные реальные, контент from таблицы `services`
+ `also_we_do_items` из CMS.

## Требуется от пользователя

- (опционально) `git push origin main` — синхронизировать локальный main
  с origin (сейчас локально 58 коммитов впереди). Деплой не зависит от
  origin (раскатывается через `git archive` + `scp`).
- Никаких prod-ключей/паролей не требовалось — все взяты из
  `.secrets/server-credentials.txt`.

## Рекомендация о следующем агенте

Не требуется — задача закрыта end-to-end. Если в будущем потребуется
дочистить аналогичные legacy `content.items` в других page_sections —
можно использовать миграцию 021 как шаблон.
