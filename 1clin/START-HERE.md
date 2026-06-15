# 🚀 START HERE — мультиагентная система «2х2»

> Система агентов для работы над интернет-магазином «2х2».
> Код магазина: https://github.com/TarrySeeker/2x2-My

---

## 🧩 Главный принцип: каждый агент = новая изолированная сессия

Все скрипты (`chain.sh`, `parallel.sh`, `run-agents.sh`, `fix-bugs.sh`, `redesign.sh`) работают одинаково:

- Для каждого агента запускается **отдельный процесс `claude -p`**
- Это **новая чистая сессия**, без истории, без чужого контекста, с максимальным свободным окном
- В промпте передаётся только: **кто ты** (файл `.claude/agents/<agent>.md`) + **что нужно сделать** (task/handoff файл)
- Результат агент обязан сохранить в файл — всё, что не сохранено, потеряется

**Зачем:** чтоб контекстное окно одного агента не забивалось мусором от всей команды, и каждый работал на максимальной мощности со свежей головой.

---

## ⚡ Главный воркфлоу: `chain.sh` (orchestrator → цепочка)

Ты даёшь одну задачу → orchestrator сам решает, каких агентов звать и в каком порядке → каждый агент в отдельной сессии получает свою подзадачу и передаёт результат следующему.

### Как это работает по шагам

```
1. ты:           ./chain.sh "Добавить тёмную тему и починить калькулятор визиток"
                 │
2. ОТДЕЛЬНАЯ     🧠 orchestrator [новая сессия, свой контекст]
   сессия №0        читает: CLAUDE.md + твою задачу + DECISIONS.md
                    пишет: CHAIN-PLAN.md + chain-<ts>-order.txt + handoff для первого
                    выход ↓
3. ОТДЕЛЬНАЯ     🤖 designer [новая сессия, свой контекст]
   сессия №1        читает: роль + план + handoff от orchestrator
                    делает свою часть в коде 2x2-My/
                    пишет: chain-<ts>-1-from-designer.md
                    выход ↓
4. ОТДЕЛЬНАЯ     🤖 frontend-developer [новая сессия, свой контекст]
   сессия №2        читает: роль + план + handoff от designer
                    пишет код, сохраняет отчёт
                    выход ↓
5. ОТДЕЛЬНАЯ     🤖 tester [новая сессия, свой контекст]
   сессия №3        прогоняет pnpm build, проверяет
                    выход ↓
6. ОТДЕЛЬНАЯ     🤖 code-reviewer [новая сессия, свой контекст]
   сессия №4        делает ревью
                    🏁 готово
```

Orchestrator **динамически** строит цепочку под конкретную задачу — не зовёт лишних агентов, не забывает нужных.

### Команда

```bash
cd /c/Users/pup/Desktop/WORK/1clin
./chain.sh "текст задачи в одну строку"
```

Или положи развёрнутое описание в `agents/tasks/CHAIN-INPUT.md` и запусти без аргумента:
```bash
./chain.sh
```

Посмотреть план без запуска:
```bash
./chain.sh --dry "текст задачи"
```

### Где результаты
- `agents/handoffs/CHAIN-PLAN.md` — план от orchestrator
- `agents/handoffs/chain-<timestamp>-order.txt` — список агентов в цепочке
- `agents/handoffs/chain-<timestamp>-N-from-<agent>.md` — отчёты каждого шага
- `agents/logs/chain-<timestamp>-*.log` — логи процессов
- Сам код — в `c:/Users/pup/Desktop/WORK/2x2-My/`

---

## ⚡ Альтернатива: `parallel.sh` (несколько независимых задач одновременно)

Когда у тебя несколько задач, которые **не зависят друг от друга** и можно делать одновременно — я (Claude в VS Code) пишу отдельный файл на каждую, ты запускаешь `./parallel.sh`, все стартуют параллельно.

### Как это работает

```
1. ты мне:  "разбей на параллельные задачи: тёмная тема,
             OG-картинки, починить cdek-калькулятор,
             положи в agents/tasks/"

2. я пишу:  agents/tasks/frontend-developer__dark-mode.md
            agents/tasks/seo-specialist__og-images.md
            agents/tasks/backend-developer__fix-cdek.md

3. ты:      ./parallel.sh

4. скрипт:  запускает 3 claude -p одновременно (параллельно)
            ├─ [новая сессия] frontend-developer ← dark-mode.md
            ├─ [новая сессия] seo-specialist ← og-images.md
            └─ [новая сессия] backend-developer ← fix-cdek.md
            ждёт завершения всех
            собирает отчёты в agents/results/
```

### Команда

```bash
cd /c/Users/pup/Desktop/WORK/1clin
./parallel.sh              # все файлы из agents/tasks/
./parallel.sh --dry        # только показать план
```

Формат имени: `<agent>__<slug>.md` (двойное подчёркивание). Подробнее — [agents/tasks/README.md](agents/tasks/README.md).

---

## 🤔 Какой скрипт когда использовать

| Сценарий | Скрипт | Почему |
|----------|--------|--------|
| Одна комплексная задача, нужно подумать кого звать | **`chain.sh`** | Orchestrator сам декомпозирует и строит цепочку |
| Несколько независимых задач, можно параллелить | **`parallel.sh`** | Экономия времени, все работают одновременно |
| Нужно прогнать всю команду с нуля (БД → дизайн → фронт → ... → деплой) | `run-agents.sh` | Жёстко зашитый полный пайплайн |
| После тестирования найдены баги | `fix-bugs.sh` | Цикл frontend → backend → tester → reviewer |
| Не нравится дизайн, нужен радикальный редизайн UI | `redesign.sh` | designer + скиллы ui-ux-pro-max → переписывает |

---

## 📌 Что есть в системе

### Две папки на диске
```
c:/Users/pup/Desktop/WORK/
├── 1clin/       ← ты здесь (документация + агенты + скрипты)
└── 2x2-My/      ← код Next.js магазина (склонировать с GitHub)
```

### 11 субагентов в [.claude/agents/](.claude/agents/)

| Агент | Зона |
|-------|------|
| `orchestrator` | Декомпозиция задач, планирование цепочек |
| `database-architect` | Supabase, PostgreSQL, RLS, миграции |
| `designer` | UI/UX, дизайн-система, токены |
| `frontend-developer` | Next.js 15 / React 19 / Tailwind v4 |
| `backend-developer` | API routes, server actions, СДЭК, CDEK Pay |
| `content-manager` | Тексты, описания, блог |
| `seo-specialist` | Мета-теги, sitemap, JSON-LD, CWV |
| `marketer` | Акции, конверсия, аналитика |
| `tester` | Playwright, Vitest, a11y |
| `code-reviewer` | Ревью, безопасность |
| `devops-engineer` | Деплой, Timeweb VPS, CI/CD |

### 5 bash-скриптов

| Скрипт | Режим |
|--------|-------|
| **[chain.sh](chain.sh)** ⭐ | Оркестрованная цепочка: orchestrator → динамическая последовательность |
| **[parallel.sh](parallel.sh)** ⭐ | Параллельные независимые задачи (я пишу task-файлы) |
| [run-agents.sh](run-agents.sh) | Полная жёсткая цепочка всех 10 агентов с нуля |
| [fix-bugs.sh](fix-bugs.sh) | Итерация фикса багов (frontend → backend → tester → reviewer) |
| [redesign.sh](redesign.sh) | Радикальный редизайн UI (designer → frontend → tester → reviewer) |

### Ключевые файлы координации
- [agents/handoffs/DECISIONS.md](agents/handoffs/DECISIONS.md) — архитектурные решения
- [agents/handoffs/USER-ACTIONS.md](agents/handoffs/USER-ACTIONS.md) — что требуется от тебя (API-ключи, фото)
- [agents/handoffs/USER-FEEDBACK.md](agents/handoffs/USER-FEEDBACK.md) — твой фидбек для `fix-bugs.sh`
- [agents/handoffs/CHAIN-PLAN.md](agents/handoffs/) — последний план от orchestrator
- [agents/tasks/README.md](agents/tasks/README.md) — формат task-файлов для `parallel.sh`
- [agents/handoffs/TEMPLATE.md](agents/handoffs/TEMPLATE.md) — шаблон handoff-отчёта

---

## ⚙️ Окружение (проверить один раз после переустановки Windows)

| Инструмент | Проверка | Если нет |
|------------|----------|----------|
| Node.js 20+ | `node --version` | https://nodejs.org (LTS .msi) |
| pnpm | `pnpm --version` | `npm install -g pnpm` |
| Claude CLI | `claude --version` | `npm install -g @anthropic-ai/claude-code` |
| Репо `2x2-My` | `ls /c/Users/pup/Desktop/WORK/2x2-My` | `git clone git@github.com:TarrySeeker/2x2-My.git` |

Напиши мне *«проверь окружение»* — я прогоню все проверки и дам команды для недостающего.

---

## 📝 Как давать задачи (3 варианта)

### Вариант А — оркестрованная цепочка (самый простой)
```
./chain.sh "Добавить раздел Портфолио с фильтрацией по отрасли клиента"
```
Orchestrator сам разложит на designer → frontend → content-manager → tester → code-reviewer (или что сам решит).

### Вариант Б — через меня в VS Code
```
Разбей на параллельные задачи и положи в agents/tasks/:
— тёмная тема на главной
— починить калькулятор визиток
— сгенерить OG-картинки
```
Я создаю файлы, ты запускаешь `./parallel.sh`.

### Вариант В — интерактивно через Task
```
Вызови frontend-developer через Task и поручи добавить мобильное меню в Header.
```
Я вызываю субагента прямо в этой сессии — видишь процесс в реальном времени.

---

## 🗂 Структура папки

```
1clin/
├── START-HERE.md                          ← этот файл
├── CLAUDE.md                              ← главный брифинг проекта
├── instruction.md                         ← исходное ТЗ клиента
├── 01-design-system.md … 11-deployment.md ← поэтапные задачи
├── cdek-reference.md                      ← СДЭК API v2 + CDEK Pay
│
├── chain.sh         ⭐                     ← оркестрованная цепочка
├── parallel.sh      ⭐                     ← параллельные независимые задачи
├── run-agents.sh                          ← полная жёсткая цепочка с нуля
├── fix-bugs.sh                            ← итерация фикса багов
├── redesign.sh                            ← радикальный редизайн UI
│
├── .claude/
│   ├── settings.json
│   └── agents/                            ← 11 субагентов (.md файлы)
│
├── .agents/skills/                        ← скиллы для редизайна
│
└── agents/
    ├── README.md
    ├── <agent-name>.md × 11
    ├── decisions/master-plan.md
    ├── tasks/                             ⭐ вход для parallel.sh и chain.sh
    │   ├── README.md
    │   └── CHAIN-INPUT.md                 (создаётся chain.sh)
    ├── results/                           ⭐ выход parallel.sh
    ├── logs/                              ← логи всех скриптов
    └── handoffs/
        ├── TEMPLATE.md
        ├── DECISIONS.md
        ├── USER-ACTIONS.md
        ├── USER-FEEDBACK.md
        ├── CHAIN-PLAN.md                  (создаётся chain.sh)
        └── chain-<timestamp>-*.md         (отчёты цепочки)
```

---

## ⚡ TL;DR на завтра

1. Напиши мне *«проверь окружение»* — я проверю Node, Claude CLI, репо магазина.
2. Поставь недостающее (я дам команды).
3. Склонируй `2x2-My` по SSH после настройки GitHub.
4. Дай задачу одним из трёх способов:
   - `./chain.sh "текст задачи"` — orchestrator сам разберётся
   - *«разбей на параллельные задачи и положи в agents/tasks/: ...»* → `./parallel.sh`
   - *«вызови <агент> через Task: ...»* — интерактивно здесь
