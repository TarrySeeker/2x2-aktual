# Отчёт о передаче работ

**От агента:** `orchestrator`
**Кому:** `database-architect`
**Дата:** 2026-04-15
**Этап проекта:** `Stage 2.5 fix-sweep — блокер R-004 (typecheck 11 errors)`

---

## 1. Что сделано

- Orchestrator составил план, см. `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/CHAIN-PLAN.md`.
- Проанализирован baseline: 11 typecheck errors, 40/40 tests, build FAIL, lint 1 error + 6 warnings.
- Определена корневая причина: рукописный `types/database.ts` не соответствует shape, которую требует `@supabase/postgrest-js@2.103.1`.
- Определён дополнительный дефект: `catalog-demo.ts:1046` — вызов несуществующей `seedToProduct`.

## 2. Артефакты (созданные/изменённые файлы)

| Файл | Что в нём |
|------|-----------|
| `agents/handoffs/CHAIN-PLAN.md` | План цепочки из 3 агентов |
| `agents/handoffs/chain-20260415-213055-order.txt` | Порядок вызова агентов |
| `agents/handoffs/chain-20260415-213055-from-orchestrator.md` | Этот handoff |

## 3. Ключевые решения

- **Решение:** Цепочка из 3 агентов: database-architect → tester → code-reviewer. Минимальный состав.
  **Почему:** Задача чисто типовая (types/database.ts), не требует UI, бэкенд-логики, контента, SEO. database-architect владеет типами БД, tester верифицирует, code-reviewer проверяет качество.

- **Решение:** database-architect также чинит `catalog-demo.ts:1046` и убирает лишние type-касты в `catalog.ts`.
  **Почему:** Эти файлы напрямую зависят от `types/database.ts` — после фикса типов касты станут ненужными или поменяют форму. Логично делать в одном проходе одним агентом, чтобы итеративно прогонять typecheck.

## 4. Проблемы и риски

- ⚠️ `types/database.ts` — 1008 строк, рукописный. Правки могут быть объёмными, но scope ограничен приведением к shape postgrest-js@2.103.1.
- ⚠️ Нет доступа к `supabase gen types` — только ручной фикс.
- ⚠️ `pnpm dev` виснет — НЕ запускать. Верификация только через `pnpm typecheck`, `pnpm test`, `pnpm build`.

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

Ничего. Задача полностью автономна.

## 6. Задачи для следующего агента (database-architect)

### Общая цель
Привести `types/database.ts` к shape, совместимой с `@supabase/postgrest-js@2.103.1`, чтобы `pnpm typecheck` вернул 0 ошибок.

### Пошаговый план

#### Шаг 1: Изучить требуемую shape postgrest-js@2.103.1

Прочитать dist-типы в:
```
/c/Users/pup/Desktop/2x2/2x2-shop/node_modules/.pnpm/@supabase+postgrest-js@2.103.1/node_modules/@supabase/postgrest-js/dist/cjs/
```

Ключевые файлы:
- `types.d.ts` — `GenericSchema`, `GenericFunction`, `GenericTable`, `GenericView`
- `PostgrestClient.d.ts` — как используется `Schema["Functions"]`
- `select-query-parser/` — как разрешаются `Args` и `Returns`

Определить точную форму:
- Какие поля обязательны в `Tables[name]` (Row, Insert, Update, Relationships?)
- Какие поля обязательны в `Functions[name]` (Args, Returns — это объект или массив? есть ли SetofRecord, CompositeType?)
- Требуется ли `Views`, `CompositeTypes`, `Enums` на уровне schema?

#### Шаг 2: Прочитать текущий `types/database.ts`

Файл: `/c/Users/pup/Desktop/2x2/2x2-shop/types/database.ts` (1008 строк)

Понять текущую структуру: как описаны Tables, Functions, Views, Enums. Сравнить с требуемой shape из Шага 1.

#### Шаг 3: Привести `types/database.ts` к требуемой shape

Конкретные проблемы из baseline:
1. **RPC `list_products`** (catalog.ts:105) — `Args` = `undefined`, значит TS не видит параметры. Проверить, что форма `Args` / `Returns` в `Functions["list_products"]` соответствует ожиданиям postgrest-js.
2. **RPC `get_product_facets`** (catalog.ts:157) — аналогично.
3. **RPC `get_related_products`** (catalog.ts:296) — аналогично.
4. **RPC `calculate_product_price`** (catalog.ts:323) — аналогично.
5. **`catalog.ts:203-230`** — `Property 'category_id' does not exist on type 'never'`, `Spread types may only be created from object types` — Returns какого-то RPC резолвится в `never`. Нужно исправить Return type.
6. **Возможно нужны:** `Relationships: []` в каждой таблице, `CompositeTypes`, `Views` — проверить по shape.

**Итеративный подход:** после каждого изменения запускать:
```bash
pnpm -C /c/Users/pup/Desktop/2x2/2x2-shop typecheck 2>&1 | head -30
```
и проверять, уменьшается ли количество ошибок. Не менять всё разом — инкрементально.

#### Шаг 4: Починить `catalog-demo.ts:1046`

Файл: `/c/Users/pup/Desktop/2x2/2x2-shop/lib/data/catalog-demo.ts`

Строка 1046 содержит вызов `seedToProduct`, которой нет в scope. Варианты:
- Если это хелпер, который преобразует seed-данные в Product — восстановить объявление, посмотрев окружающий код и тип `Product`.
- Если вызов висячий и не нужен — удалить.

Посмотреть контекст вокруг строки 1046, а также `catalog.ts` для понимания формы Product.

#### Шаг 5: Убрать лишние type-касты в `catalog.ts`

Файл: `/c/Users/pup/Desktop/2x2/2x2-shop/lib/data/catalog.ts`

После фикса `types/database.ts` в этом файле могут остаться `as never`, `as unknown as ...` — касты, добавленные как workaround для кривых типов. По решению D-118: все такие касты, связанные с R-004, должны быть удалены. Проверить через typecheck, что без них всё компилируется.

**НЕ трогать** касты, не связанные с R-004 (если есть).

#### Шаг 6: Финальная верификация

```bash
pnpm -C /c/Users/pup/Desktop/2x2/2x2-shop typecheck
pnpm -C /c/Users/pup/Desktop/2x2/2x2-shop test
pnpm -C /c/Users/pup/Desktop/2x2/2x2-shop build
pnpm -C /c/Users/pup/Desktop/2x2/2x2-shop lint
```

Ожидаемый результат:
- typecheck: **0 errors**
- test: **40/40 passed**
- build: **green**
- lint: **1 error (PriceRange R-007 — НЕ трогать) + 6 warnings (не больше, чем в baseline)**

### Критерии приёмки (Definition of Done)

- [ ] `pnpm typecheck` → 0 errors
- [ ] `pnpm test` → 40/40 passed
- [ ] `pnpm build` → green (exit 0)
- [ ] Ни одного нового `as any` в коде
- [ ] lint не регрессировал (1 error R-007 + ≤6 warnings)
- [ ] Все правки только в: `types/database.ts`, `lib/data/catalog.ts`, `lib/data/catalog-demo.ts` (если нужно ещё где-то — обосновать)

### Жёсткие ограничения

- **НЕ добавлять `as any`** — TypeScript strict
- **НЕ трогать** другие R-xxx (R-001 уже починен, R-002/R-003/R-005..R-010 — отдельный заход)
- **НЕ менять версии пакетов** — downgrade запрещён
- **НЕ запускать `pnpm dev`** — виснет
- **НЕ коммитить в git**
- **НЕ регенерировать через `supabase gen types`** — нет доступа

### Handoff после завершения

Написать отчёт в `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/011-from-database-architect-to-tester.md` по шаблону TEMPLATE.md. Включить:
- Список всех изменённых файлов с описанием правок
- Результаты финальной верификации (typecheck/test/build/lint)
- Ключевые решения с обоснованием (какую shape выбрали, почему)
- Что нужно tester'у проверить

## 7. Контекст для следующего агента

Что обязательно прочитать перед стартом:

- `/c/Users/pup/Desktop/WORK/1clin/CLAUDE.md` — общий брифинг
- `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/CHAIN-PLAN.md` — план цепочки
- Этот файл (`agents/handoffs/chain-20260415-213055-from-orchestrator.md`)
- `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/009-from-code-reviewer-to-orchestrator.md` — полный баг-лист (R-001..R-010), фокус на R-004
- `/c/Users/pup/Desktop/2x2/2x2-shop/types/database.ts` — главный файл для правки
- `/c/Users/pup/Desktop/2x2/2x2-shop/lib/data/catalog.ts` — потребитель типов
- `/c/Users/pup/Desktop/2x2/2x2-shop/lib/data/catalog-demo.ts` — `seedToProduct` на строке 1046

## 8. Как продолжить (инструкция для пользователя)

> Открой новый диалог Claude Code и напиши:
> «Ты — субагент database-architect. Прочитай `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/chain-20260415-213055-from-orchestrator.md` и выполни задачи из раздела 6. Код магазина: `/c/Users/pup/Desktop/2x2/2x2-shop`. Handoff'ы: `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/`.»
