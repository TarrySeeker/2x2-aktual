# Клиентские правки, batch 2 — 2026-04-24

**От:** frontend-developer  
**Кому:** orchestrator → devops-engineer (прод-миграция)  
**Контекст:** пакет из 11 правок от клиента по https://erfgv.website. Всё сделано в один проход.

---

## 1. Промо-попап — не загораживает контент

**Файл:** `c:/Users/pup/Desktop/2x2/2x2-shop/components/shop/PromoPopupBanner.tsx`  
**Что сделано:**
- Убрали `fixed inset-x-0 top-…` оверлей. Баннер стал inline-блоком (`relative z-20 mt-[calc(4rem+safe-area)…]`).
- Занимает полосу сверху страницы (под Header'ом) и просто **сдвигает Hero вниз** — больше ничего не перекрывает.
- При скролле уезжает вверх вместе со страницей (хедер остаётся `fixed`), как и хотел клиент: «видим только секундно, пока не прокрутили».
- Высота ~50–60 px (контейнер `py-2.5 sm:py-3`).
- Внутри: sparkles-иконка (только sm+), title + body в одну строку по центру/слева, кнопка «Подробнее» (pill), крестик закрытия справа.
- sessionStorage `2x2_promo_seen_v1` сохранён — 1 раз за визит, как и было.

**Гарантия что ничего не сломалось:** блок рендерится внутри `<ShopShell>` в `app/layout.tsx` между `<Header>` и `{children}` — естественный document flow.

---

## 2. Убрать префикс «Заявка с главной —»

**Файл 1:** `c:/Users/pup/Desktop/2x2/2x2-shop/components/sections/HeroSectionClient.tsx`  
Было: `openQuote({ id: 0, name: 'Заявка с главной', slug: 'home-hero' })` → описание модалки «Заявка с главной — пришлём КП…».  
Стало: `openQuote({ id: 0, name: '', slug: 'home-hero' })` — пустое name.

**Файл 2:** `c:/Users/pup/Desktop/2x2/2x2-shop/components/shop/modals/QuoteModal.tsx`  
Было: `calcRequestProduct ? "${name} — …" : "Опишите задачу — …"` — заход в первую ветку при `name=''` давал тире без префикса.  
Стало: `calcRequestProduct?.name ? … : "Опишите задачу — …"` — пустой name → нейтральный текст.

**Примечание:** Telegram-уведомления (`lib/notifications.ts`) префикс НЕ добавляли — там шаблон «Новая заявка на расчёт #N…». Так что на стороне backend ничего менять не потребовалось. Префикс жил только в UI-описании модалки.

---

## 3. Дубль «занимаемсязанимаемся»

**Файл:** `c:/Users/pup/Desktop/2x2/2x2-shop/components/sections/ServicesPreviewClient.tsx`  
**Причина:** в БД хранится полная фраза `also_we_do_text = "Также мы занимаемся"`, а компонент рендерил `{also_we_do_text}<span>занимаемся</span>` — суффикс удваивался.  
**Фикс:** рендер теперь сам выделяет последнее слово фразы в gradient-span (split по пробелу → lead + accent). Если в CMS одно слово — всё оно становится акцентом.  
**Также:** дефолт `also_we_do_text` в `components/sections/ServicesPreview.tsx` обновлён с `'Также мы'` на `'Также мы занимаемся'` (раньше зависело от того, какая строка была в БД).

---

## 4. Дубль акции «Замер и фотомонтаж»

**Миграция:** `c:/Users/pup/Desktop/2x2/2x2-shop/db/migrations/007_promotions_dedup.sql` (новая)
- `DELETE` дублей (оставляем минимальный id на каждый title)
- `CREATE UNIQUE INDEX idx_promotions_title_unique ON promotions(title)`

**Файл:** `c:/Users/pup/Desktop/2x2/2x2-shop/db/seed_cms.sql` — INSERT-ы `promotions` теперь `ON CONFLICT (title) DO NOTHING` (было `ON CONFLICT DO NOTHING` без target).

Миграция и есть блок SQL для прода (см. ниже).

---

## 5. «Наши работы» → «Портфолио»

Заменено:
- `components/sections/PortfolioPreview.tsx` — DEFAULT_DATA.headline
- `components/sections/HeroSection.tsx` — DEFAULT.cta_secondary_text
- `db/seed_cms.sql` — hero.cta_secondary_text, portfolio.headline
- `features/admin/components/HomepageSectionEditor.tsx` — SECTION_TITLES.portfolio + CardTitle
- `app/admin/content/homepage/page.tsx` — portfolio.title

Где НЕ заменено (сознательно):
- `components/sections/PortfolioPreviewClient.tsx` — кнопка «Все работы» (CTA на страницу /portfolio) — это корректная формулировка.
- `app/portfolio/page.tsx` — h1 страницы «Наши работы» (отдельный раздел, не главная). Не трогаю, клиент не уточнял.
- E2e `homepage-cms.spec.ts` — regex уже принимает оба варианта `/наши работ|портфолио/i`, ничего обновлять не надо.

---

## 6. Обновлён текст «Наша история»

**Файл:** `c:/Users/pup/Desktop/2x2/2x2-shop/components/sections/about/AboutStory.tsx`  
Новый текст:
> Агентство 2×2 основано в **2011** году партнёрами с многолетним опытом. Начинали с небольшой студии полиграфии, но быстро поняли: клиентам нужен комплексный подход.
>
> Сегодня мы — команда из **7** специалистов: дизайнеры, технологи, монтажники.
>
> За **15** лет реализовали более 500 проектов — от визиток до брендирования масштабных работ.

Также обновлён плашечный бейдж «год основания» — `2011`.

---

## 7. «Отношение» overflow в «Наши ценности»

**Файл:** `c:/Users/pup/Desktop/2x2/2x2-shop/components/sections/about/AboutValues.tsx`  
Было: `grid … xl:grid-cols-4 xl:gap-6` + заголовки карточек `text-xl sm:text-2xl md:text-3xl` + `p text-base md:text-lg` — на 1280–1440 px не умещалось, 4-я карточка выезжала.  
Стало: `grid … lg:grid-cols-4 lg:gap-4 xl:gap-5` (раньше переключаемся на 4 колонки — больше горизонтального запаса) + `text-lg sm:text-xl lg:text-xl xl:text-2xl` для заголовков + `text-sm md:text-base` для текста.  
Контейнер уже имел `min-w-0` — overflow-x теперь безопасно.

---

## 8. Убрано «(тираж 1000 шт)»

**Файл:** `c:/Users/pup/Desktop/2x2/2x2-shop/components/sections/services/ServicesCards.tsx`  
Было: `badge: 'Визитки от 1.7 р./шт (тираж 1000 шт)'`  
Стало: `badge: 'Визитки от 1.7 ₽/шт.'`

---

## 9. «Фасады, МАФы и пр.» → «Световые буквы»

Поменяно в 4 местах:
- `db/seed_cms.sql` — services.items[2]: icon `Lightbulb`, title «Световые буквы», badge «От 150 ₽/см периметра», description про LED-подсветку и гарантию 36 мес. Размеры для RulerBorder: 3 м × 1,2 м.
- `components/sections/ServicesPreview.tsx` — аналогичный DEFAULT_ITEMS[2].
- `components/sections/services/ServicesCards.tsx` — карточка `id: 'svetovye-bukvy'` (был `'facades'`), icon `Lightbulb` (был `Landmark`). Импорт обновлён.

**НЕ трогали:** категорию `fasady` в БД — она привязана к SEO-странице `/catalog/fasady` и собственным SEO-текстам (`content/seo-defaults.ts`). Если клиент хочет совсем убрать категорию «Фасады» из каталога — это отдельная задача. Сейчас она остаётся как SEO-страница, но на главной её нет.

---

## 10. «Ханты-Мансийск» как регион → «ХМАО и ЯНАО»

Заменено в компонентах/CMS (где это регион работы):
- `components/sections/HeroSection.tsx`: eyebrow `Рекламное агентство · ХМАО и ЯНАО` (было `· Ханты-Мансийск`); subheadline — убран дублирующий «Ханты-Мансийск, Сургут…» — оставлены просто другие города.
- `components/sections/FeaturesSection.tsx`: item «17 городов» description теперь «Работаем по всему ХМАО и ЯНАО: Сургут, Нижневартовск, Нефтеюганск, Когалым, Фёдоровский и ещё 11 городов региона».
- `components/sections/PortfolioPreview.tsx`: subheadline — аналогично.
- `components/shop/product/ProductTabs.tsx`: «Курьер по Ханты-Мансийску» → «Курьерская доставка по городу».
- `db/seed_cms.sql` — hero.eyebrow, hero.subheadline, features.items (17 городов), faq.items (монтаж).

**Оставлено без изменений:**
- Адрес офиса «г. Ханты-Мансийск, ул. Парковая 92 Б» — это физический адрес, правка клиента это явно исключает (Header, Footer, Settings в seed, контакты, ProductTabs самовывоз).
- `app/about/...`, `content/seo-defaults.ts`, `content/blog-starters.ts`, `content/home.ts` — там «в Ханты-Мансийске» выступает как SEO-анкор для запросов. Менять их опасно без явного указания клиента (просадка SEO). **Задача для content-manager'а, если клиент захочет расширить SEO на ХМАО/ЯНАО.**

---

## 11. Hero-заголовок — чередующийся каждые 2 сек

**Файлы:**
- `features/admin/schemas/cms.ts` — в `heroSectionSchema` добавлено поле `titles: z.array(z.string().max(300)).max(6).optional().default([])`.
- `components/sections/HeroSectionClient.tsx`:
  - В `HeroSectionData` добавлено `titles: string[]`.
  - Добавлен хук `useState/useEffect` с `setInterval(2000)` для перелистывания titles.
  - Условный рендер: если `titles.length >= 2` — используем `AnimatePresence mode="wait"` с `motion.span` (fade + y-offset, 400 ms). Иначе — старая раскладка `headline_line1 / accent / line3` как fallback.
  - Минимальная высота контейнера через `min-h-[2.4em]` etc., чтобы при смене текста layout не прыгал.
  - `aria-live="polite"` для accessibility.
- `components/sections/HeroSection.tsx` (server):
  - DEFAULT_HERO.titles:
    ```
    [
      'Региональный оператор наружной рекламы ХМАО и ЯНАО',
      'Мы создаём рекламу, которую замечают'
    ]
    ```
  - Новый helper `asStringArray(v, fallback)` для безопасного чтения массива из CMS.
- `db/seed_cms.sql` — в объект `hero` добавлено поле `"titles": [...]` (те же 2 строки).
- `features/admin/components/HomepageSectionEditor.tsx` — в `HeroFields` добавлено `<Controller name="titles">` с textarea (1 строка = 1 title). Автоматически split по `\n`, trim, фильтр пустых. Подпись поясняет, что при 0–1 строках используется fallback.
- `tests/e2e/homepage-cms.spec.ts` — Hero regex расширен: добавлено `региональный оператор` (чтобы тест не упал, если на первой секунде отображается именно этот вариант).

---

## SQL для прода — один блок

Все правки, которые касаются БД, собраны ниже. Можно копировать целиком — каждый блок идемпотентен.

```sql
BEGIN;

-- =============================================================
-- 1. Дедупликация акций + уникальный индекс (правка 4)
-- =============================================================
DELETE FROM promotions a
USING promotions b
WHERE a.title = b.title
  AND a.id    > b.id;

CREATE UNIQUE INDEX IF NOT EXISTS idx_promotions_title_unique
  ON promotions (title);

-- =============================================================
-- 2. Hero: titles (массив чередующихся заголовков) + eyebrow + subheadline
--    (правки 10, 11 + «Портфолио» в cta_secondary_text из правки 5)
-- =============================================================
UPDATE homepage_sections
SET content = content
  || jsonb_build_object(
       'titles', jsonb_build_array(
         'Региональный оператор наружной рекламы ХМАО и ЯНАО',
         'Мы создаём рекламу, которую замечают'
       ),
       'eyebrow',            'Рекламное агентство · ХМАО и ЯНАО',
       'subheadline',        'Полиграфия, вывески, наружная реклама и оформление фасадов — под ключ. Работаем по всему ХМАО и ЯНАО: Сургут, Нижневартовск и ещё 14 городов.',
       'cta_secondary_text', 'Портфолио'
     )
WHERE key = 'hero';

-- =============================================================
-- 3. Services: 3-я карточка → «Световые буквы», остальные нетронуты
--    (правка 9)
-- =============================================================
UPDATE homepage_sections
SET content = jsonb_set(
  content,
  '{items,2}',
  $$
    {
      "icon":        "Lightbulb",
      "title":       "Световые буквы",
      "description": "Объёмные световые буквы любого формата: открытые, закрытые, контражур. LED-подсветка с гарантией 36 месяцев. Собственное производство.",
      "badge":       "От 150 ₽/см периметра",
      "image":       "/img/facades-maf.png",
      "width":       "3 м",
      "height":      "1,2 м",
      "cta_text":    "Заказать"
    }
  $$::jsonb,
  false
)
WHERE key = 'services';

-- =============================================================
-- 4. Portfolio: headline «Наши работы» → «Портфолио» + subheadline
--    без «Ханты-Мансийск, Сургут…» (правки 5, 10)
-- =============================================================
UPDATE homepage_sections
SET content = content
  || jsonb_build_object(
       'headline',    'Портфолио',
       'subheadline', 'Несколько проектов, реализованных по всему ХМАО и ЯНАО. Полное портфолио — в разделе «Работы».'
     )
WHERE key = 'portfolio';

-- =============================================================
-- 5. Features: «17 городов» description → ХМАО и ЯНАО (правка 10)
-- =============================================================
UPDATE homepage_sections
SET content = jsonb_set(
  content,
  '{items,5,description}',
  '"Работаем по всему ХМАО и ЯНАО: Сургут, Нижневартовск, Нефтеюганск, Когалым, Фёдоровский и ещё 11 городов региона."'::jsonb,
  false
)
WHERE key = 'features';
-- Примечание: индекс 5 = 6-й item (массив 0-based). Сейчас там элемент
-- с title «17 городов ХМАО и ЯНАО». Если порядок items изменится,
-- этот UPDATE тоже нужно будет сдвинуть.

-- =============================================================
-- 6. FAQ: ответ про монтаж → убрать «в Ханты-Мансийске, Сургуте»
--    (правка 10). Делаем заменой подстроки — устойчиво к порядку.
-- =============================================================
UPDATE homepage_sections
SET content = jsonb_set(
  content,
  '{items,5,answer}',
  to_jsonb(replace(
    content->'items'->5->>'answer',
    'Работаем в Ханты-Мансийске, Сургуте и выезжаем по всему ХМАО и ЯНАО.',
    'Работаем по всему ХМАО и ЯНАО.'
  )),
  false
)
WHERE key = 'faq'
  AND (content->'items'->5->>'question') ILIKE 'Делаете монтаж%';

COMMIT;
```

**Как применять:**
```bash
# вариант через pnpm-скрипт (если настроен):
pnpm db:migrate  # прогонит 007_promotions_dedup.sql

# затем вручную (правки 2–6 — это UPDATE'ы, не миграции):
psql "$DATABASE_URL" <<'EOF'
  -- вставить блок SQL выше целиком
EOF
```

Альтернативно: оставить как единый ad-hoc-скрипт `db/ops/2026-04-24-client-edits.sql` — я не создавал его специально, чтобы не плодить артефакты, но если devops предпочитает такой формат — легко вынести.

---

## Тест-результаты

- `pnpm typecheck` → **0 errors** ✓
- `pnpm lint` → **0 errors**, 53 warnings (все существующие, не от этих правок) ✓
- `pnpm test --run` → **412 passed / 412** ✓ (включая cms-schemas, cms-action, api-leads-pd-consent, api-promotions-active)

Playwright e2e не запускал (нужно build + server). E2e regex для Hero обновлён, чтобы учитывать новый вариант «Региональный оператор».

---

## Что замокано / TODO

Ничего не замокано — все правки реализованы полностью. Для применения на проде нужно только:
1. Применить миграцию 007.
2. Запустить блок UPDATE-ов (см. выше).

---

## Рекомендация оркестратору

Дальше — **devops-engineer**:
1. Выкатить код (git pull + `pnpm build` + pm2 reload).
2. Применить миграцию `007_promotions_dedup.sql` на проде.
3. Применить блок UPDATE-ов из раздела «SQL для прода».
4. Проверить визуально: главная (полоса сверху, ротация Hero, 3-я карточка = «Световые буквы», секция «Портфолио» и т.д.), /about (новая «Наша история», «Наши ценности» без overflow), admin /admin/content/homepage/hero (появилось поле titles).

После devops опционально — **tester** (smoke-тест всех 11 пунктов по скриншотам клиента).
