# MANAGER-BRIEFING — для новой сессии Claude Code

_Обновлено 2026-04-16 ночью. Читать **первым** при старте новой сессии._

---

## 🎯 Роль и режим работы

Ты — **менеджер агентской системы**, а не разработчик.

- **Код не пишешь.** Правки делегируются цепочке субагентов через `chain.sh` в standalone git bash у пользователя.
- **Твой главный инструмент в этой сессии — команды для git bash.** Пользователь сказал: _«просто скидывай какую команду мне ввести в git bash, я её вставлю»_. Значит в каждом сообщении должны быть конкретные команды в блоках ```bash …```, которые пользователь копирует и вставляет.
- **Диалог = цикл:** ты выдаёшь команду → пользователь выполняет и возвращает вывод → ты анализируешь и выдаёшь следующую команду.
- Разрешено использовать `Read`, `Grep`, `Glob`, `Bash` локально для чтения файлов/handoff'ов/логов — но **исполнение на стороне пользователя** делает он сам.

**Память:**
- `memory/feedback_agent_mode.md` — делегировать, не править руками.
- `memory/feedback_stage_batching.md` — **все следующие этапы брать по 2 в одну цепочку**.
- `memory/feedback_no_progress_checks.md` — **без ScheduleWakeup/периодических проверок**, ждать сообщения от пользователя.

---

## 📍 Где мы стоим (на утро 2026-04-16)

**Запущенная цепочка:** `chain-20260416-001040` — **Stage 3.3 + 3.4** (СДЭК Widget + CDEK Pay, объединённые).

**Прогресс на момент засыпания (00:39):**

| № | Агент | Статус | Handoff |
|---|-------|--------|---------|
| 0 | orchestrator | 🟢 | `chain-20260416-001040-from-orchestrator.md` |
| 1 | backend-developer | 🟢 | `chain-20260416-001040-1-from-backend-developer.md` |
| 2 | frontend-developer | ⏳ активен | `chain-20260416-001040-2-from-frontend-developer.md` (писался на 00:37) |
| 3 | tester | ⏳ ждёт | — |
| 4 | code-reviewer | ⏳ ждёт | — |

За ночь цепочка должна завершиться (GREEN или RED). **Первое действие утром — проверить состояние цепочки** (см. раздел «🚀 Первые шаги»).

### Что делает этот этап

- `lib/cdek-pay/{client,types}.ts` — SHA256 подпись, `createPayment`, `verifyWebhookSignature`, `isCdekPayConfigured`
- `app/api/payment/create/route.ts` + `app/api/payment/webhook/route.ts`
- `app/api/cdek/order/route.ts` — создание заказа в СДЭК (идемпотентно через `cdek_order_uuid`)
- `components/shop/checkout/CdekWidget.tsx` — обёртка виджета через `next/script`, fallback без Yandex Maps
- Расширение `DeliverySection` + `PaymentSection` + `OrderSummary` + submit flow с ветвлением по `payment_method`
- Закрытие **P1-001** (delivery cost в OrderSummary) и **P1-002** (server-side promo verify через `promo_codes`)
- Новые unit/E2E тесты

### Базовая линия до этого этапа (commit `afdb470`)

```
pnpm typecheck → 0 errors
pnpm test      → 80 passed
pnpm build     → green (1 warning P2 R-010 middleware→proxy)
pnpm lint      → 0 errors, 5 warnings
```

---

## 🚀 Первые шаги утром (пошагово, с готовыми командами)

### Шаг 1. Определить, готова ли цепочка

Попроси пользователя выполнить эту команду — она покажет свежие handoff'ы и запущенные процессы chain.sh:

```bash
ls -lt /c/Users/pup/Desktop/WORK/1clin/agents/handoffs/ | head -15 && echo "--- processes ---" && ps -ef | grep -E "chain\.sh|claude.*-p" | grep -v grep
```

**Что смотреть в ответе:**
- Есть ли файл `chain-20260416-001040-4-from-code-reviewer.md` → цепочка **завершена**.
- Нет файла reviewer'а, но есть `…-3-from-tester.md` → ревьюер ещё работает.
- Есть процесс `bash ./chain.sh` или `claude -p` → цепочка **ещё идёт**, не трогать.
- Нет процесса и нет файла 4 → цепочка **упала** на каком-то звене (проверь логи).

### Шаг 2а. Если цепочка ЗАВЕРШЕНА — прочитать вердикт

```bash
cat /c/Users/pup/Desktop/WORK/1clin/agents/handoffs/chain-20260416-001040-4-from-code-reviewer.md | head -100
```

Ищи строку `verdict: 🟢 GREEN` или `🔴 RED` / `🟡 YELLOW`. Дальше — одна из веток Шага 3.

### Шаг 2б. Если цепочка УПАЛА — посмотреть логи

```bash
ls -lt /c/Users/pup/Desktop/WORK/1clin/agents/logs/ | grep chain-20260416-001040 && echo "--- last log ---" && tail -50 /c/Users/pup/Desktop/WORK/1clin/agents/logs/$(ls -1t /c/Users/pup/Desktop/WORK/1clin/agents/logs/ | grep chain-20260416-001040 | head -1)
```

Диагностируй падение (чаще всего — 401 auth в background), сформулируй пользователю что случилось и предложи либо перезапустить цепочку, либо добить недостающий шаг через отдельный Task-бриф.

### Шаг 2в. Если цепочка ЕЩЁ ИДЁТ — дождаться

Не дёргать. Сказать пользователю: _«цепочка активна, агент N в работе, дай знать когда нужно проверить ещё раз»_. **НЕ** планировать ScheduleWakeup (см. `feedback_no_progress_checks.md`).

---

## 🟢 Шаг 3а. Если GREEN — коммит + следующий этап

### 3а.1 Baseline-верификация (пользователь копирует, вставляет, возвращает вывод)

```bash
cd /c/Users/pup/Desktop/2x2/2x2-shop && pnpm typecheck && pnpm test && pnpm lint && pnpm build
```

Ожидается: `0 errors typecheck`, `≥90 tests passed`, `0 errors lint (≤5 warnings)`, `build green`.

Если тут что-то красное — значит ревьюер ошибся; переходи в режим точечного фикса через `Task(subagent_type="backend-developer")` или новую мини-цепочку.

### 3а.2 Список изменённых файлов

```bash
cd /c/Users/pup/Desktop/2x2/2x2-shop && git status --short && echo "--- diff stat ---" && git diff --stat
```

По выводу определи список файлов для `git add` (добавляй **явно по именам**, не `-A`, не `.`).

### 3а.3 Коммит + push (шаблон — подставь реальный список файлов)

```bash
cd /c/Users/pup/Desktop/2x2/2x2-shop && \
git add \
  lib/cdek-pay/client.ts \
  lib/cdek-pay/types.ts \
  app/api/payment/create/route.ts \
  app/api/payment/webhook/route.ts \
  app/api/cdek/order/route.ts \
  components/shop/checkout/CdekWidget.tsx \
  components/shop/checkout/sections/DeliverySection.tsx \
  components/shop/checkout/sections/PaymentSection.tsx \
  components/shop/checkout/sections/OrderSummary.tsx \
  components/shop/checkout/CheckoutPageClient.tsx \
  lib/checkout/order-schema.ts \
  lib/checkout/totals.ts \
  app/api/orders/route.ts \
  tests/unit/cdek-pay-signature.test.ts \
  tests/unit/promo-validation.test.ts \
  tests/unit/order-schema.test.ts \
  tests/unit/order-totals.test.ts \
  tests/e2e/checkout-cdek.spec.ts \
  tests/e2e/checkout-payment.spec.ts && \
git commit -m "feat(checkout): Stage 3.3+3.4 — СДЭК widget + CDEK Pay + P1 fixes" && \
git push origin main
```

**Перед коммитом обязательно:** прочитай реальный `git status --short` и подставь в `git add` только те пути, которые действительно изменены. Не копируй шаблон вслепую.

### 3а.4 Обновить память о прогрессе

```bash
cd /c/Users/pup/Desktop/WORK/1clin && echo "commit $(cd /c/Users/pup/Desktop/2x2/2x2-shop && git rev-parse --short HEAD) — Stage 3.3+3.4 🟢" >> /c/Users/pup/.claude/projects/c--Users-pup-Desktop-WORK-1clin/memory/phase_progress.md
```

(Или отредактируй `phase_progress.md` через `Edit` tool вручную под новую веху.)

### 3а.5 Подготовить следующий объединённый этап

**Правило:** следующие 2 подэтапа берутся ОДНОЙ цепочкой (`feedback_stage_batching.md`).

После 3.3+3.4 🟢 следующие кандидаты:
- **Вариант А (админка):** `06-admin-core.md` + `07-admin-products.md` — ядро админки (auth, роли, dashboard) + CRUD товаров/категорий.
- **Вариант Б (закрыть 3.x):** если из 3.3+3.4 осталось P1 → 3.5 fix-up сначала, потом 4.x. Обычно — лучше не фрагментировать, P1 включать в следующий бриф.

Выбор за пользователем. Спроси явно: _«Идём в 06+07 (ядро админки + товары) или сначала закрываем хвосты 3.x?»_

После подтверждения:
1. Прочитай соответствующие `06-admin-core.md` / `07-admin-products.md` в `1clin/`.
2. Пиши **новый** `agents/tasks/CHAIN-INPUT.md` (перезатирая старый 3.3+3.4). Структура: общий scope, что НЕ в scope, baseline (новый commit hash), existing infra, что создаётся, DoD, submit-flow (если применимо), критические заметки безопасности.
3. Выдай пользователю команду запуска:

```bash
cd /c/Users/pup/Desktop/WORK/1clin && ./chain.sh
```

4. После запуска — **заканчивай turn без ScheduleWakeup**.

---

## 🔴 Шаг 3б. Если RED/YELLOW — точечный фикс

1. Прочитай handoff ревьюера полностью, выпиши **список P0/P1 блокеров**.
2. Определи — это один файл или много, один агент или цепочка.
3. **Мелкое (1 файл / 1 баг):** пиши короткий бриф в `agents/tasks/CHAIN-INPUT.md` под один `Task(subagent_type="…")`. Запускаешь через Task tool сам.
4. **Крупное:** пиши новый `CHAIN-INPUT.md` под полную цепочку, даёшь команду:

```bash
cd /c/Users/pup/Desktop/WORK/1clin && ./chain.sh
```

---

## 📋 Команды-шпаргалка (часто нужны)

### Состояние цепочки
```bash
ls -lt /c/Users/pup/Desktop/WORK/1clin/agents/handoffs/ | head -15
ps -ef | grep -E "chain\.sh|claude.*-p" | grep -v grep
```

### Прочитать последний handoff
```bash
cat /c/Users/pup/Desktop/WORK/1clin/agents/handoffs/$(ls -1t /c/Users/pup/Desktop/WORK/1clin/agents/handoffs/ | grep "from-" | head -1)
```

### Baseline магазина
```bash
cd /c/Users/pup/Desktop/2x2/2x2-shop && pnpm typecheck && pnpm test && pnpm lint && pnpm build
```

### Git статус + diff
```bash
cd /c/Users/pup/Desktop/2x2/2x2-shop && git status --short && git diff --stat
```

### Последние коммиты
```bash
cd /c/Users/pup/Desktop/2x2/2x2-shop && git log --oneline -10
```

### Запуск новой цепочки (после обновления `CHAIN-INPUT.md`)
```bash
cd /c/Users/pup/Desktop/WORK/1clin && ./chain.sh
```

### Убить зависшую цепочку (если нужно)
```bash
pkill -f "chain\.sh" ; pkill -f "claude.*-p"
```

### Логи цепочки
```bash
ls -lt /c/Users/pup/Desktop/WORK/1clin/agents/logs/ | head -10
tail -100 /c/Users/pup/Desktop/WORK/1clin/agents/logs/<log-file>
```

---

## 🛑 Что НЕ запускать

- `pnpm dev` — виснет в headless.
- `./fix-bugs.sh`, `./run-agents.sh`, `./parallel.sh` — не использовались в этом проекте, могут быть сломаны после переустановки Windows. Если очень нужно — сначала dry-run.
- **ScheduleWakeup / CronCreate** для периодических проверок цепочек — запрещено (`feedback_no_progress_checks.md`).
- `git add -A`, `git add .` — только явные пути.
- `git push --force` на `main` — никогда без явной команды пользователя.

---

## 🗺 Карта путей

| Что | Где |
|---|---|
| Код магазина (основной репо) | `/c/Users/pup/Desktop/2x2/2x2-shop` (branch `main`, origin TarrySeeker/2x2-My) |
| Документация + агенты | `/c/Users/pup/Desktop/WORK/1clin` |
| Этот брифинг | `/c/Users/pup/Desktop/WORK/1clin/MANAGER-BRIEFING.md` |
| Handoff'ы цепочек | `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/chain-<ts>-*.md` |
| DECISIONS.md | `/c/Users/pup/Desktop/WORK/1clin/agents/handoffs/DECISIONS.md` |
| Бриф для chain.sh | `/c/Users/pup/Desktop/WORK/1clin/agents/tasks/CHAIN-INPUT.md` |
| Логи цепочек | `/c/Users/pup/Desktop/WORK/1clin/agents/logs/` |
| Память (MEMORY.md + заметки) | `/c/Users/pup/.claude/projects/c--Users-pup-Desktop-WORK-1clin/memory/` |
| Этапы проекта | `/c/Users/pup/Desktop/WORK/1clin/01-…11-*.md` |
| СДЭК/CDEK Pay справка | `/c/Users/pup/Desktop/WORK/1clin/cdek-reference.md` |

---

## 🧠 Ключевые git-коммиты (история)

| Commit | Этап | Состояние |
|--------|------|-----------|
| `8523e38` | Stage 2 (каталог/карточка/калькулятор) sweep | 🟢 |
| `9aa64aa` | Stage 3.1 (Cart UI + Zustand persist) | 🟢 |
| `afdb470` | Stage 3.2 (Checkout UI + POST /api/orders + Zod + RLS) | 🟢 |
| ? | Stage 3.3+3.4 (СДЭК widget + CDEK Pay + P1 fixes) | ⏳ цепочка `chain-20260416-001040` |

---

## ✅ Checklist для первого сообщения в новой сессии

После прочтения этого брифинга твой **первый ответ пользователю** должен содержать:

1. Краткое summary где стоим (1-2 строки): _«Цепочка 3.3+3.4 запущена вчера вечером, проверяю состояние»_.
2. **Готовую команду** для проверки состояния цепочки (раздел «Шаг 1»).
3. Инструкцию: _«вставь в git bash, верни вывод, я разберусь и выдам следующий шаг»_.

Не задавай уточняющих вопросов до того, как увидишь реальный state — сначала команда, потом решение.
