#!/usr/bin/env bash
# parallel.sh — запускает несколько НЕЗАВИСИМЫХ агентов ПАРАЛЛЕЛЬНО.
#
# Принцип:
# - В папке agents/tasks/ лежат файлы задач в формате <agent-name>__<slug>.md
# - Каждый файл — отдельная самодостаточная задача для одного агента
# - Claude в VS Code пишет эти файлы (с максимальным контекстом), юзер жмёт одну кнопку
# - Скрипт запускает claude -p для каждого файла в фоне, ждёт всех, собирает результаты
#
# Использование:
#   ./parallel.sh                    — запустить ВСЕ файлы из agents/tasks/
#   ./parallel.sh path/to/file.md    — запустить только один файл
#   ./parallel.sh --clean            — очистить agents/tasks/ после успеха
#   ./parallel.sh --dry              — показать, что будет запущено, без запуска
#
# Формат имени файла: <agent-name>__<slug>.md
# Пример: frontend-developer__dark-mode.md
#         backend-developer__fix-cdek-calc.md
#         tester__smoke-catalog.md
# Несколько задач для одного агента — разные slug'и, они тоже запустятся параллельно.

set -e

# Гарантируем, что node/npm/claude в PATH даже когда скрипт запущен не из интерактивного git bash
export PATH="/c/Program Files/nodejs:$HOME/AppData/Roaming/npm:$PATH"

PROJECT_DIR="/c/Users/pup/Desktop/WORK/1clin"
SHOP_DIR="/c/Users/pup/Desktop/2x2/2x2-shop"
TASKS_DIR="$PROJECT_DIR/agents/tasks"
LOG_DIR="$PROJECT_DIR/agents/logs"
RESULTS_DIR="$PROJECT_DIR/agents/results"

cd "$PROJECT_DIR"
mkdir -p "$LOG_DIR" "$RESULTS_DIR" "$TASKS_DIR"

# Флаги
CLEAN_AFTER=false
DRY_RUN=false
SINGLE_FILE=""
for arg in "$@"; do
  case "$arg" in
    --clean) CLEAN_AFTER=true ;;
    --dry)   DRY_RUN=true ;;
    *)
      if [ -f "$arg" ]; then
        SINGLE_FILE="$arg"
      fi
      ;;
  esac
done

# Собираем список файлов
shopt -s nullglob
if [ -n "$SINGLE_FILE" ]; then
  tasks=("$SINGLE_FILE")
else
  tasks=("$TASKS_DIR"/*.md)
fi

if [ ${#tasks[@]} -eq 0 ]; then
  echo "⚠️  Нет файлов задач в $TASKS_DIR"
  echo ""
  echo "Формат имени файла: <agent-name>__<slug>.md"
  echo "Пример: frontend-developer__dark-mode.md"
  echo ""
  echo "Доступные агенты (из .claude/agents/):"
  ls "$PROJECT_DIR/.claude/agents/" 2>/dev/null | sed 's/\.md$//' | sed 's/^/  - /'
  exit 1
fi

# Проверяем claude CLI
if ! command -v claude >/dev/null 2>&1; then
  echo "❌ Claude CLI не найден в PATH."
  echo "   Установи: npm install -g @anthropic-ai/claude-code"
  exit 1
fi

TIMESTAMP=$(date +%Y%m%d-%H%M%S)

echo ""
echo "================================================"
echo "⚡ Параллельный запуск агентов — $TIMESTAMP"
echo "================================================"
echo "Проект:        $PROJECT_DIR"
echo "Магазин:       $SHOP_DIR"
echo "Задач всего:   ${#tasks[@]}"
echo "================================================"
echo ""

# Валидация + вывод плана
valid_tasks=()
valid_agents=()
valid_logs=()
valid_results=()

for task_file in "${tasks[@]}"; do
  filename=$(basename "$task_file" .md)

  # Разбор имени: <agent>__<slug>
  if [[ "$filename" != *"__"* ]]; then
    echo "⚠️  Пропущен [$filename.md] — имя не в формате <agent>__<slug>.md"
    continue
  fi
  agent="${filename%%__*}"
  slug="${filename#*__}"

  agent_def="$PROJECT_DIR/.claude/agents/$agent.md"
  if [ ! -f "$agent_def" ]; then
    echo "⚠️  Пропущен [$filename.md] — нет $agent_def"
    echo "   Проверь имя агента. Доступные:"
    ls "$PROJECT_DIR/.claude/agents/" 2>/dev/null | sed 's/\.md$//' | sed 's/^/     - /'
    continue
  fi

  log_file="$LOG_DIR/parallel-${TIMESTAMP}-${filename}.log"
  result_file="$RESULTS_DIR/parallel-${TIMESTAMP}-${filename}.md"

  valid_tasks+=("$task_file")
  valid_agents+=("$agent")
  valid_logs+=("$log_file")
  valid_results+=("$result_file")

  echo "  • [$agent] ← $filename.md"
done

if [ ${#valid_tasks[@]} -eq 0 ]; then
  echo ""
  echo "❌ Нет валидных задач для запуска."
  exit 1
fi

echo ""
echo "================================================"

if $DRY_RUN; then
  echo "🏁 DRY RUN — ничего не запущено."
  exit 0
fi

echo "🚀 Запускаю ${#valid_tasks[@]} агентов параллельно..."
echo "================================================"
echo ""

pids=()
names=()
start_total=$(date +%s)

for i in "${!valid_tasks[@]}"; do
  task_file="${valid_tasks[$i]}"
  agent="${valid_agents[$i]}"
  log_file="${valid_logs[$i]}"
  result_file="${valid_results[$i]}"
  filename=$(basename "$task_file" .md)

  prompt="Ты — субагент '$agent' проекта «2х2» (рекламная компания, Ханты-Мансийск).

🎯 ТЫ РАБОТАЕШЬ ПАРАЛЛЕЛЬНО С ДРУГИМИ АГЕНТАМИ.
Твоя задача САМОДОСТАТОЧНА. Не жди других, не рассчитывай на их результаты. Делай свою часть максимально полно и автономно.

ПРОЧИТАЙ В ЭТОМ ПОРЯДКЕ:
1. $PROJECT_DIR/.claude/agents/$agent.md — твоя роль и зона ответственности
2. $PROJECT_DIR/CLAUDE.md — общий брифинг проекта
3. $task_file — ТВОЯ КОНКРЕТНАЯ ЗАДАЧА (главный вход, читай внимательно)
4. $PROJECT_DIR/agents/handoffs/DECISIONS.md — архитектурные решения, принятые ранее (если есть)
5. $PROJECT_DIR/cdek-reference.md — только если ты backend-developer или devops-engineer

ПРАВИЛА РАБОТЫ:
- Папка с кодом магазина: $SHOP_DIR (пиши код сюда)
- Папка $PROJECT_DIR — только md-документация (код сюда НЕ пиши)
- Ты работаешь параллельно с другими — НЕ полагайся на их артефакты, работай с текущим состоянием репо
- Отсутствующие данные мокай разумными заглушками
- НЕ задавай вопросов, принимай решения сам
- Спорные моменты — выбирай разумный дефолт и фиксируй в своём отчёте
- Permission mode: acceptEdits (пиши файлы смело)

В КОНЦЕ ОБЯЗАТЕЛЬНО:
1. Сохрани отчёт в $result_file со структурой:
   # Отчёт: $filename

   ## Что сделано
   - ...

   ## Изменённые/созданные файлы
   | Файл | Что сделано |
   |------|-------------|
   | ... | ... |

   ## Принятые решения
   - Решение: ... / Почему: ...

   ## Проблемы / блокеры
   - ...

   ## Рекомендации на следующую итерацию
   - ...
2. Заверши работу

Headless-режим. Всё, что не сохранишь в файлы, потеряется для следующих сессий."

  echo "🟢 [start] $filename"
  (
    start=$(date +%s)
    claude -p --permission-mode acceptEdits "$prompt" > "$log_file" 2>&1
    code=$?
    end=$(date +%s)
    echo "[exit=$code, duration=$((end - start))s]" >> "$log_file"
    exit $code
  ) &
  pids+=($!)
  names+=("$filename")
done

echo ""
echo "⏳ Ждём завершения ${#pids[@]} процессов..."
echo ""

success_count=0
fail_count=0
for i in "${!pids[@]}"; do
  pid="${pids[$i]}"
  name="${names[$i]}"
  if wait "$pid"; then
    echo "✅ $name"
    success_count=$((success_count + 1))
  else
    echo "❌ $name — лог: $LOG_DIR/parallel-${TIMESTAMP}-${name}.log"
    fail_count=$((fail_count + 1))
  fi
done

end_total=$(date +%s)
total_duration=$((end_total - start_total))

echo ""
echo "================================================"
echo "🏁 Параллельный запуск завершён за ${total_duration}с"
echo "================================================"
echo "Успешно:     $success_count / ${#pids[@]}"
echo "С ошибкой:   $fail_count"
echo "Логи:        $LOG_DIR/parallel-${TIMESTAMP}-*.log"
echo "Отчёты:      $RESULTS_DIR/parallel-${TIMESTAMP}-*.md"
echo "================================================"

# Очистка tasks/ по флагу (только если всё успешно)
if $CLEAN_AFTER && [ "$fail_count" -eq 0 ] && [ -z "$SINGLE_FILE" ]; then
  echo ""
  echo "🧹 Очищаю $TASKS_DIR (все задачи выполнены успешно)..."
  mv "$TASKS_DIR"/*.md "$RESULTS_DIR/" 2>/dev/null || true
  echo "   Старые файлы задач перемещены в $RESULTS_DIR/"
fi
