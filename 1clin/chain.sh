#!/usr/bin/env bash
# chain.sh — оркестрованная цепочка агентов.
#
# Как работает:
# 1. Пользователь даёт одну задачу (аргументом или в файл agents/tasks/CHAIN-INPUT.md)
# 2. Скрипт запускает orchestrator, который АНАЛИЗИРУЕТ задачу и РЕШАЕТ, каких агентов звать и в каком порядке
# 3. Orchestrator пишет:
#    - CHAIN-PLAN.md (план для человека)
#    - chain-<ts>-order.txt (список агентов по строкам — машиночитаемый)
#    - chain-<ts>-from-orchestrator.md (handoff первому агенту)
# 4. Скрипт читает order.txt и гоняет агентов ПО ОЧЕРЕДИ, передавая handoff от предыдущего к следующему
# 5. Каждый агент = отдельный процесс claude -p со своим чистым контекстом
#
# Использование:
#   ./chain.sh "Добавить тёмную тему на главной и каталоге"
#   ./chain.sh                                  — если задача уже в agents/tasks/CHAIN-INPUT.md
#   ./chain.sh --dry "задача"                   — только спланировать, не запускать цепочку
#
# Отличие от других скриптов:
#   parallel.sh  — независимые задачи параллельно, я пишу task-файлы вручную
#   chain.sh     — одна задача, orchestrator САМ решает цепочку и прогоняет её последовательно
#   run-agents.sh — жёстко зашитая цепочка всех 10 агентов с нуля

set -e

# Гарантируем, что node/npm/claude в PATH даже когда скрипт запущен не из интерактивного git bash
export PATH="/c/Program Files/nodejs:$HOME/AppData/Roaming/npm:$PATH"

PROJECT_DIR="/c/Users/pup/Desktop/WORK/1clin"
SHOP_DIR="/c/Users/pup/Desktop/2x2/2x2-shop"
TASKS_DIR="$PROJECT_DIR/agents/tasks"
HANDOFFS_DIR="$PROJECT_DIR/agents/handoffs"
LOG_DIR="$PROJECT_DIR/agents/logs"
INPUT_FILE="$TASKS_DIR/CHAIN-INPUT.md"
PLAN_FILE="$HANDOFFS_DIR/CHAIN-PLAN.md"

cd "$PROJECT_DIR"
mkdir -p "$TASKS_DIR" "$HANDOFFS_DIR" "$LOG_DIR"

# Флаги
DRY_RUN=false
TASK_TEXT=""
for arg in "$@"; do
  case "$arg" in
    --dry) DRY_RUN=true ;;
    *) TASK_TEXT="$arg" ;;
  esac
done

# 1. Получаем текст задачи
if [ -n "$TASK_TEXT" ]; then
  {
    echo "# Задача для цепочки агентов"
    echo ""
    echo "_Создано $(date '+%Y-%m-%d %H:%M:%S')_"
    echo ""
    echo "$TASK_TEXT"
  } > "$INPUT_FILE"
elif [ ! -f "$INPUT_FILE" ]; then
  echo "❌ Нет задачи."
  echo ""
  echo "Использование:"
  echo "  ./chain.sh \"описание задачи в одну строку\""
  echo "  ./chain.sh                  — если задача уже в $INPUT_FILE"
  echo ""
  echo "Можно также заранее создать $INPUT_FILE с развёрнутым описанием."
  exit 1
fi

if ! command -v claude >/dev/null 2>&1; then
  echo "❌ Claude CLI не найден в PATH."
  echo "   Установи: npm install -g @anthropic-ai/claude-code"
  exit 1
fi

TIMESTAMP=$(date +%Y%m%d-%H%M%S)
ORDER_FILE="$HANDOFFS_DIR/chain-${TIMESTAMP}-order.txt"
FIRST_HANDOFF="$HANDOFFS_DIR/chain-${TIMESTAMP}-from-orchestrator.md"

echo ""
echo "================================================"
echo "🧠 ОРКЕСТРОВАННАЯ ЦЕПОЧКА — $TIMESTAMP"
echo "================================================"
echo "Задача:"
sed 's/^/  /' "$INPUT_FILE"
echo "================================================"
echo ""

# 2. Запуск orchestrator — планировщик
orch_log="$LOG_DIR/chain-${TIMESTAMP}-0-orchestrator.log"

echo "🧠 [0] orchestrator — анализирует задачу и строит цепочку..."
echo "    Лог: $orch_log"
echo ""

orch_prompt="Ты — субагент 'orchestrator' проекта «2х2» (рекламная компания, Ханты-Мансийск).

ЭТО РЕЖИМ ПЛАНИРОВАНИЯ ЦЕПОЧКИ. Ты НЕ выполняешь работу — ты её только планируешь для других агентов.

ПРОЧИТАЙ В ЭТОМ ПОРЯДКЕ:
1. $PROJECT_DIR/.claude/agents/orchestrator.md — твоя роль
2. $PROJECT_DIR/CLAUDE.md — общий брифинг проекта
3. $INPUT_FILE — ЗАДАЧА ОТ ПОЛЬЗОВАТЕЛЯ (главный вход)
4. $PROJECT_DIR/agents/handoffs/DECISIONS.md — ранее принятые решения (если есть)
5. $PROJECT_DIR/agents/handoffs/USER-ACTIONS.md — блокеры от пользователя (если есть)
6. $PROJECT_DIR/agents/handoffs/TEMPLATE.md — шаблон handoff-отчёта

ТВОЯ ЗАДАЧА:
1. Проанализируй задачу пользователя
2. Декомпозируй её на подзадачи
3. Реши, какие агенты нужны и в каком ПОРЯДКЕ их звать (цепочка)
4. Для каждого агента подробно опиши, ЧТО ИМЕННО он должен сделать
5. Сформируй handoff первому агенту цепочки

Доступные агенты (имя файла в .claude/agents/ без .md):
- database-architect   (схема Supabase, RLS, миграции)
- designer             (UI/UX, дизайн-система, токены)
- frontend-developer   (Next.js 15 / React 19 / Tailwind v4)
- backend-developer    (API routes, server actions, СДЭК, CDEK Pay)
- content-manager      (тексты, описания, блог)
- seo-specialist       (мета, sitemap, JSON-LD, CWV)
- marketer             (акции, конверсия, CTA)
- tester               (Playwright, Vitest, a11y, pnpm build)
- code-reviewer        (ревью кода, безопасность)
- devops-engineer      (деплой Timeweb, CI/CD)

ПРАВИЛА ПОСТРОЕНИЯ ЦЕПОЧКИ:
- Если задача требует данных → сначала database-architect
- Если задача UI-ная → designer → frontend-developer
- Если задача backend'овая → сразу backend-developer
- Всегда заканчивай tester'ом, а если менялся код — ещё и code-reviewer
- Пропускай тех, кто не нужен (не зови всех подряд)
- Минимум 1 агент, максимум 8

СОХРАНИ СТРОГО ТРИ ФАЙЛА:

### Файл 1: $PLAN_FILE
Markdown-план для человека. Формат:
# План выполнения цепочки

**Timestamp:** $TIMESTAMP

## Задача пользователя
<повтори задачу>

## Декомпозиция
1. ...
2. ...

## Цепочка агентов
| # | Агент | Подзадача | Ожидаемый результат |
|---|-------|-----------|---------------------|
| 1 | frontend-developer | ... | ... |
| 2 | backend-developer | ... | ... |

## Риски / зависимости
- ...

### Файл 2: $ORDER_FILE
ПРОСТОЙ текстовый файл. По ОДНОМУ имени агента в строке, в порядке исполнения. БЕЗ комментариев, пустых строк, пунктуации, нумерации.
Пример содержимого файла (именно ТАК, построчно):
frontend-developer
backend-developer
tester
code-reviewer

### Файл 3: $FIRST_HANDOFF
Handoff первому агенту цепочки по шаблону $PROJECT_DIR/agents/handoffs/TEMPLATE.md.
В разделе '1. Что сделано' напиши 'Orchestrator составил план, см. $PLAN_FILE'.
В разделе '6. Задачи для следующего агента' — максимально подробно распиши ЕГО подзадачу (файлы, требования, критерии приёмки).

ПРАВИЛА:
- НЕ задавай вопросов
- НЕ выполняй саму работу — только планируй и пиши handoff
- Папка с кодом: $SHOP_DIR
- Документация: $PROJECT_DIR

Headless. Всё, что не сохранишь в файлы, потеряется."

claude -p --permission-mode acceptEdits "$orch_prompt" > "$orch_log" 2>&1

if [ ! -f "$ORDER_FILE" ]; then
  echo "❌ orchestrator не создал $ORDER_FILE"
  echo "   Проверь лог: $orch_log"
  exit 1
fi

if [ ! -f "$PLAN_FILE" ]; then
  echo "⚠️  orchestrator не создал $PLAN_FILE (некритично, продолжаю)"
fi

# Читаем план
mapfile -t raw_agents < "$ORDER_FILE"
agents=()
for a in "${raw_agents[@]}"; do
  # trim
  a="${a//$'\r'/}"
  a="${a#"${a%%[![:space:]]*}"}"
  a="${a%"${a##*[![:space:]]}"}"
  [ -z "$a" ] && continue
  agents+=("$a")
done
total=${#agents[@]}

echo ""
echo "================================================"
echo "📋 Orchestrator составил цепочку из $total агентов:"
for i in "${!agents[@]}"; do
  echo "   $((i + 1)). ${agents[$i]}"
done
echo "================================================"

if $DRY_RUN; then
  echo ""
  echo "🏁 DRY RUN — цепочку не запускаю."
  echo "   План:    $PLAN_FILE"
  echo "   Порядок: $ORDER_FILE"
  exit 0
fi

echo ""

# 3. Прогон цепочки
prev_handoff="$FIRST_HANDOFF"
if [ ! -f "$prev_handoff" ]; then
  echo "⚠️  orchestrator не создал $FIRST_HANDOFF — использую $INPUT_FILE как вход"
  prev_handoff="$INPUT_FILE"
fi

step=1
start_total=$(date +%s)

for agent in "${agents[@]}"; do
  agent_def="$PROJECT_DIR/.claude/agents/$agent.md"
  if [ ! -f "$agent_def" ]; then
    echo "⚠️  [$step/$total] Пропускаю '$agent' — нет $agent_def"
    step=$((step + 1))
    continue
  fi

  log_file="$LOG_DIR/chain-${TIMESTAMP}-${step}-${agent}.log"
  next_handoff="$HANDOFFS_DIR/chain-${TIMESTAMP}-${step}-from-${agent}.md"

  # Определяем, последний ли он в цепочке
  if [ "$step" -eq "$total" ]; then
    position="последний"
  else
    next_agent="${agents[$step]}"
    position="передаёт → $next_agent"
  fi

  echo "================================================"
  echo "🤖 [$step/$total] $agent ($position)"
  echo "    Вход:  $prev_handoff"
  echo "    Выход: $next_handoff"
  echo "    Лог:   $log_file"
  echo "================================================"
  start_step=$(date +%s)

  prompt="Ты — субагент '$agent' проекта «2х2» (рекламная компания, Ханты-Мансийск).

ТЫ В ЦЕПОЧКЕ АГЕНТОВ. Шаг $step из $total. $position.

ПРОЧИТАЙ В ЭТОМ ПОРЯДКЕ:
1. $PROJECT_DIR/.claude/agents/$agent.md — твоя роль
2. $PROJECT_DIR/CLAUDE.md — общий брифинг
3. $PLAN_FILE — общий план цепочки (что задумал orchestrator)
4. $prev_handoff — HANDOFF ОТ ПРЕДЫДУЩЕГО (главный вход, твоя задача)
5. $INPUT_FILE — исходная задача от пользователя
6. $PROJECT_DIR/agents/handoffs/DECISIONS.md — решения (если есть)
7. $PROJECT_DIR/agents/handoffs/TEMPLATE.md — шаблон отчёта

ПРАВИЛА:
- Папка с кодом магазина: $SHOP_DIR (код пиши сюда)
- Папка $PROJECT_DIR — только md-документация
- НЕ задавай вопросов, принимай решения сам
- Спорные моменты фиксируй в DECISIONS.md
- Permission mode: acceptEdits

ВЫПОЛНИ задачу, которая описана в handoff'е ($prev_handoff), согласно общему плану ($PLAN_FILE).

В КОНЦЕ ОБЯЗАТЕЛЬНО сохрани ОТЧЁТ в файл:
$next_handoff

По структуре из $PROJECT_DIR/agents/handoffs/TEMPLATE.md:
1. Что сделано
2. Артефакты (файлы с путями)
3. Ключевые решения
4. Проблемы и риски
5. ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ (если есть блокеры — запиши сюда И в $PROJECT_DIR/agents/handoffs/USER-ACTIONS.md)
6. Задачи для следующего агента
$(if [ "$step" -eq "$total" ]; then
  echo "   — Ты ПОСЛЕДНИЙ в цепочке. Напиши: 'Цепочка завершена, следующего агента нет.'"
else
  echo "   — Следующий агент: ${agents[$step]}. Распиши максимально подробно его подзадачу (файлы, критерии приёмки, что именно проверить)."
fi)
7. Контекст для следующего
8. Инструкция для пользователя (если нужно)

Headless-режим. Всё, что не сохранишь в файлы, будет потеряно для следующих агентов."

  claude -p --permission-mode acceptEdits "$prompt" > "$log_file" 2>&1
  exit_code=$?

  end_step=$(date +%s)
  step_duration=$((end_step - start_step))

  if [ -f "$next_handoff" ]; then
    echo "✅ [$step/$total] $agent — готово за ${step_duration}с"
    echo "    Отчёт: $next_handoff"
    prev_handoff="$next_handoff"
  else
    # fallback — ищем любой свежий handoff от этого агента в этой цепочке
    latest=$(ls -t "$HANDOFFS_DIR"/chain-${TIMESTAMP}-*-from-${agent}*.md 2>/dev/null | head -1 || true)
    if [ -n "$latest" ] && [ -f "$latest" ]; then
      echo "✅ [$step/$total] $agent — готово за ${step_duration}с (сохранено как $latest)"
      prev_handoff="$latest"
    else
      echo "⚠️  [$step/$total] $agent — не создал ожидаемый отчёт за ${step_duration}с (exit=$exit_code)"
      echo "    Лог: $log_file"
      echo "    Продолжаю с прежним входом: $prev_handoff"
    fi
  fi

  echo ""
  step=$((step + 1))
done

end_total=$(date +%s)
total_duration=$((end_total - start_total))

echo "================================================"
echo "🏁 Цепочка завершена за ${total_duration}с"
echo "================================================"
echo "Задача:     $INPUT_FILE"
echo "План:       $PLAN_FILE"
echo "Порядок:    $ORDER_FILE"
echo "Handoff'ы:  $HANDOFFS_DIR/chain-${TIMESTAMP}-*.md"
echo "Логи:       $LOG_DIR/chain-${TIMESTAMP}-*.log"
echo ""
echo "Последний отчёт (итог работы): $prev_handoff"
echo "================================================"
