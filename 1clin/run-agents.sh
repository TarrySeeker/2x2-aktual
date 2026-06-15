#!/usr/bin/env bash
# Запуск цепочки агентов в ОТДЕЛЬНЫХ headless-сессиях claude.
# Каждый агент = отдельный процесс claude -p с собственным контекстом.
# Между агентами передаются только handoff-файлы на диске.
#
# Использование:
#   ./run-agents.sh                       — запустить с самого начала (database-architect)
#   ./run-agents.sh frontend-developer    — стартовать с указанного агента
#
# Скрипт:
# - Находит последний созданный handoff в agents/handoffs/ и использует его как вход
# - После запуска агента ищет НОВЫЙ файл "*from-<agent>*.md" и берёт его как выход
# - Имена файлов агенты придумывают сами (по правилу "следующий свободный номер")

set -e

# Гарантируем, что node/npm/claude в PATH даже когда скрипт запущен не из интерактивного git bash
export PATH="/c/Program Files/nodejs:$HOME/AppData/Roaming/npm:$PATH"

PROJECT_DIR="/c/Users/pup/Desktop/WORK/1clin"
SHOP_DIR="/c/Users/pup/Desktop/2x2/2x2-shop"
HANDOFFS_DIR="$PROJECT_DIR/agents/handoffs"
LOG_DIR="$PROJECT_DIR/agents/logs"

cd "$PROJECT_DIR"
mkdir -p "$LOG_DIR"
mkdir -p "$SHOP_DIR"

# Полный порядок выполнения
all_agents=(
  "database-architect"
  "designer"
  "frontend-developer"
  "backend-developer"
  "content-manager"
  "seo-specialist"
  "marketer"
  "tester"
  "code-reviewer"
  "devops-engineer"
)

# Если задан аргумент — стартуем с него, отбрасывая всех до
START_FROM="${1:-}"
if [ -n "$START_FROM" ]; then
  agents=()
  found=false
  for a in "${all_agents[@]}"; do
    if [ "$a" == "$START_FROM" ]; then
      found=true
    fi
    if $found; then
      agents+=("$a")
    fi
  done
  if [ ${#agents[@]} -eq 0 ]; then
    echo "ERROR: агент '$START_FROM' не найден в списке."
    echo "Доступные: ${all_agents[*]}"
    exit 1
  fi
else
  agents=("${all_agents[@]}")
fi

# Стартовый вход: самый свежий handoff-файл в директории, или initial-brief
find_latest_handoff() {
  ls -t agents/handoffs/[0-9][0-9][0-9]-*.md 2>/dev/null | grep -v -- '-to-orchestrator' | head -1 || true
}

# Сначала ищем последний нормальный handoff, потом последний *-to-orchestrator
prev_handoff=$(ls -t agents/handoffs/[0-9][0-9][0-9]-*.md 2>/dev/null | head -1 || true)
if [ -z "$prev_handoff" ]; then
  prev_handoff="agents/handoffs/000-initial-brief.md"
fi

echo ""
echo "================================================"
echo "🚀 Запуск автономной цепочки агентов проекта «2х2»"
echo "================================================"
echo "Проект:       $PROJECT_DIR"
echo "Магазин:      $SHOP_DIR"
echo "Handoffs:     $HANDOFFS_DIR"
echo "Логи:         $LOG_DIR"
echo "К запуску:    ${#agents[@]} агентов"
echo "Порядок:      ${agents[*]}"
echo "Стартовый вход: $prev_handoff"
echo "================================================"
echo ""

for agent in "${agents[@]}"; do
  log_file="$LOG_DIR/${agent}.log"

  echo ""
  echo "================================================"
  echo "🤖 Старт: $agent"
  echo "   Вход:  $prev_handoff"
  echo "   Лог:   $log_file"
  echo "================================================"
  start_time=$(date +%s)

  prompt="Ты — субагент '$agent' проекта «2х2» (рекламная компания, Ханты-Мансийск).

ПРОЧИТАЙ В ЭТОМ ПОРЯДКЕ:
1. .claude/agents/$agent.md — твоя инструкция и зона ответственности
2. CLAUDE.md — общий брифинг проекта
3. $prev_handoff — отчёт от предыдущего этапа (твой главный вход!)
4. agents/handoffs/TEMPLATE.md — шаблон отчёта
5. agents/handoffs/DECISIONS.md — решения, принятые ранее (если есть)
6. agents/handoffs/USER-ACTIONS.md — список блокеров от пользователя (если есть)
7. Все этапные .md из корня проекта (01-…11-…), относящиеся к твоей роли
8. cdek-reference.md — если ты backend-developer или devops-engineer

ВЫПОЛНИ:
- Все задачи из твоей инструкции и из входного handoff'а $prev_handoff
- Папка для кода интернет-магазина: $SHOP_DIR
- Текущая папка ($PROJECT_DIR) — только md-файлы и документация, КОД сюда не пиши
- Все отсутствующие данные мокай заглушками
- Принимай решения сам, НЕ задавай вопросов

В КОНЦЕ ОБЯЗАТЕЛЬНО (это критично для скрипта-оркестратора):
1. Сохрани полный отчёт по шаблону agents/handoffs/TEMPLATE.md в файл по маске:
   agents/handoffs/NNN-from-${agent}-to-orchestrator.md
   где NNN — следующий свободный трёхзначный номер (посмотри в agents/handoffs/, какие номера уже заняты, возьми следующий).
   ВАЖНО: имя файла ДОЛЖНО содержать строку 'from-${agent}' — по этому паттерну скрипт найдёт твой отчёт.
2. Все блокеры от пользователя добавь в agents/handoffs/USER-ACTIONS.md (создай если нет)
3. Ключевые решения зафиксируй в agents/handoffs/DECISIONS.md (создай если нет)
4. Заверши работу

ТЫ В HEADLESS-РЕЖИМЕ. Это твоя единственная сессия. Всё, что не сохранишь в файлы, будет утеряно для следующих агентов."

  claude -p \
    --permission-mode acceptEdits \
    "$prompt" 2>&1 | tee "$log_file"

  end_time=$(date +%s)
  duration=$((end_time - start_time))

  # Ищем самый свежий файл, в имени которого есть "from-<agent>"
  # Это может быть NNN-from-<agent>-to-orchestrator.md или NNN-from-<agent>-to-<next>.md
  latest=$(ls -t agents/handoffs/[0-9][0-9][0-9]-from-${agent}-*.md 2>/dev/null | head -1 || true)

  if [ -z "$latest" ]; then
    echo ""
    echo "⚠️  $agent НЕ создал ни одного handoff-файла за ${duration}с"
    echo "   Лог: $log_file"
    echo "   Скрипт продолжит со старым входом: $prev_handoff"
  elif [ "$latest" == "$prev_handoff" ]; then
    echo ""
    echo "⚠️  $agent не создал НОВОГО файла (последний совпадает с входным) за ${duration}с"
    echo "   Лог: $log_file"
    echo "   Скрипт продолжит со старым входом."
  else
    echo ""
    echo "✅ $agent завершил работу за ${duration}с"
    echo "   Отчёт: $latest"
    prev_handoff="$latest"
  fi
done

echo ""
echo "================================================"
echo "🏁 Все агенты отработали"
echo "================================================"
echo "Последний handoff:     $prev_handoff"
echo "Действия пользователя: agents/handoffs/USER-ACTIONS.md"
echo "Решения:               agents/handoffs/DECISIONS.md"
echo "Логи:                  $LOG_DIR/"
echo "Код магазина:          $SHOP_DIR"
echo "================================================"
