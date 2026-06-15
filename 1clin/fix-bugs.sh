#!/usr/bin/env bash
# fix-bugs.sh — итерация ИСПРАВЛЕНИЯ ошибок, найденных tester и code-reviewer.
#
# В отличие от run-agents.sh, этот скрипт:
# - НЕ создаёт новых фич
# - Запускает только агентов-чинильщиков (frontend, backend) и проверяющих (tester, code-reviewer)
# - Каждому агенту явно передаёт последние баг-репорты как вход
# - Поддерживает несколько итераций — можно запускать столько раз, сколько нужно
#
# Использование:
#   ./fix-bugs.sh                          — запустить все этапы фикса
#   ./fix-bugs.sh frontend-developer       — стартовать с указанного агента
#   ./fix-bugs.sh --only frontend-developer — только один агент

set -e

# Гарантируем, что node/npm/claude в PATH даже когда скрипт запущен не из интерактивного git bash
export PATH="/c/Program Files/nodejs:$HOME/AppData/Roaming/npm:$PATH"

PROJECT_DIR="/c/Users/pup/Desktop/WORK/1clin"
SHOP_DIR="/c/Users/pup/Desktop/2x2/2x2-shop"
LOG_DIR="$PROJECT_DIR/agents/logs"

cd "$PROJECT_DIR"
mkdir -p "$LOG_DIR"

# Полная цепочка fix-итерации
all_fixers=(
  "frontend-developer"
  "backend-developer"
  "tester"
  "code-reviewer"
)

# Парсинг аргументов
ONLY_ONE=false
START_FROM=""
if [ "$1" == "--only" ] && [ -n "$2" ]; then
  ONLY_ONE=true
  START_FROM="$2"
elif [ -n "$1" ]; then
  START_FROM="$1"
fi

# Формируем рабочий список
if [ "$ONLY_ONE" == "true" ]; then
  fixers=("$START_FROM")
elif [ -n "$START_FROM" ]; then
  fixers=()
  found=false
  for a in "${all_fixers[@]}"; do
    [ "$a" == "$START_FROM" ] && found=true
    $found && fixers+=("$a")
  done
else
  fixers=("${all_fixers[@]}")
fi

# Найдём последние отчёты от tester и code-reviewer (их используем как вход для всех чинильщиков)
TESTER_REPORT=$(ls -t agents/handoffs/[0-9][0-9][0-9]-from-tester-*.md 2>/dev/null | head -1 || true)
REVIEWER_REPORT=$(ls -t agents/handoffs/[0-9][0-9][0-9]-from-code-reviewer-*.md 2>/dev/null | head -1 || true)
USER_FEEDBACK="agents/handoffs/USER-FEEDBACK.md"

if [ -z "$TESTER_REPORT" ]; then
  echo "ERROR: не найден отчёт tester'а в agents/handoffs/. Сначала запусти run-agents.sh"
  exit 1
fi

if [ -f "$USER_FEEDBACK" ]; then
  echo "📝 Найден фидбек пользователя: $USER_FEEDBACK — будет передан всем агентам"
else
  USER_FEEDBACK=""
fi

# Номер следующей итерации (чтобы не перезаписывать прошлые fix-отчёты)
ITER=$(ls agents/handoffs/*-fix-*.md 2>/dev/null | wc -l)
ITER=$((ITER + 1))

echo ""
echo "================================================"
echo "🔧 Цикл исправлений — итерация $ITER"
echo "================================================"
echo "Проект:           $PROJECT_DIR"
echo "Магазин:          $SHOP_DIR"
echo "Tester report:    $TESTER_REPORT"
echo "Reviewer report:  $REVIEWER_REPORT"
echo "К запуску:        ${fixers[*]}"
echo "================================================"
echo ""

for agent in "${fixers[@]}"; do
  log_file="$LOG_DIR/fix${ITER}-${agent}.log"
  out_file="agents/handoffs/$(printf '%03d' $((100 + ITER * 10)))-from-${agent}-fix${ITER}.md"

  echo ""
  echo "================================================"
  echo "🔧 [fix$ITER] $agent"
  echo "   Лог: $log_file"
  echo "================================================"
  start_time=$(date +%s)

  # Разные инструкции для разных ролей
  case "$agent" in
    frontend-developer)
      role_task="ПРИОРИТЕТ — задачи из USER-FEEDBACK.md. Прочитай его ПЕРВЫМ и выполни ВСЁ, что там написано: mock-данные для каталога/калькулятора/акций, fallback-логику когда нет БД, реальные фото с Unsplash (настрой remotePatterns в next.config.ts), next/image для всех изображений. Параллельно почини TypeScript ('pnpm tsc --noEmit') и lint ('pnpm lint'). НЕ переделывай дизайн. После работы сделай 'pnpm build' — должен пройти без ошибок."
      ;;
    backend-developer)
      role_task="ПАРАЛЛЕЛЬНО С ФРОНТОМ ОПТИМИЗИРУЙ СЕРВЕР: ищи N+1 запросы к Supabase, тяжёлые RSC data fetching без кэша, отсутствующие индексы. Используй 'unstable_cache' / 'cache' из React 19 где уместно. Чини API-роуты, server actions, валидацию Zod, безопасность (RLS, цены на сервере, проверка подписей), webhook'и, обработку ошибок. Запусти 'pnpm tsc --noEmit' в $SHOP_DIR — почини всё, что красное."
      ;;
    tester)
      role_task="ИЗМЕРЬ ПРОИЗВОДИТЕЛЬНОСТЬ: запусти 'pnpm build' в $SHOP_DIR, зафиксируй размеры чанков. Если установлен Lighthouse/lhci — прогоняй на главной, каталоге, карточке. Цели: LCP ≤ 2.5s, INP ≤ 200ms, CLS ≤ 0.1, Performance ≥ 90. Также перезапусти юнит-тесты и проверь, что фронт/бэк не сломали функционал. Сравни новый результат со старым отчётом. Зафиксируй цифры производительности ДО/ПОСЛЕ."
      ;;
    code-reviewer)
      role_task="Сделай ревью изменений с прошлого прогона (смотри git diff в $SHOP_DIR, если есть git, иначе — просто пройдись по свежим файлам). Проверь, что P0/P1 проблемы из прошлого ревью закрыты. Найди новые проблемы, если они появились."
      ;;
  esac

  prompt="Ты — субагент '$agent' проекта «2х2». РЕЖИМ ИСПРАВЛЕНИЯ ОШИБОК (итерация $ITER), НЕ разработка нового.

❗ ГЛАВНЫЙ ПРИОРИТЕТ ЭТОЙ ИТЕРАЦИИ: ${USER_FEEDBACK:+прочитай $USER_FEEDBACK и чини в ПЕРВУЮ очередь то, что там написано}${USER_FEEDBACK:-баги из отчётов tester и code-reviewer}.

ПРОЧИТАЙ В ЭТОМ ПОРЯДКЕ:
1. ${USER_FEEDBACK:+$USER_FEEDBACK — ФИДБЕК ПОЛЬЗОВАТЕЛЯ (критично, P0)}${USER_FEEDBACK:-(нет user-feedback)}
2. .claude/agents/$agent.md — твоя инструкция
3. CLAUDE.md — общий брифинг
4. $TESTER_REPORT — баг-репорт от tester'а (P0/P1/P2)
5. ${REVIEWER_REPORT:-(нет reviewer-отчёта)} — ревью кода от code-reviewer
6. agents/handoffs/DECISIONS.md — принятые решения
7. agents/handoffs/USER-ACTIONS.md — что блокирует
8. Свой собственный последний отчёт (*from-${agent}*.md) — что ты уже сделал
9. Все предыдущие fix-отчёты (*-fix*.md) — что чинили в прошлых итерациях

ТВОЯ РОЛЬ В ФИКСЕ:
$role_task

ПРАВИЛА:
- Папка с кодом магазина: $SHOP_DIR
- Папка $PROJECT_DIR — только md-документация, КОД не пиши сюда
- Чини только то, что в твоей зоне ответственности
- Приоритет: P0 (блокеры) → P1 (важное) → P2 (мелочи)
- НЕ добавляй новых фич, НЕ рефакторь без нужды
- НЕ задавай вопросов
- Спорные моменты — выбирай разумный дефолт и логируй
- Если баг невозможно починить без данных от пользователя — пометь и пропусти

В КОНЦЕ ОБЯЗАТЕЛЬНО:
1. Сохрани отчёт в файл $out_file со структурой:
   - Что было сломано (краткий список входных багов)
   - Что починил (список с путями файлов)
   - Что НЕ починил (с причиной: вне зоны / нужны данные / архитектурно)
   - Какие НОВЫЕ проблемы заметил (для следующих итераций)
   - Команды для верификации (что запустить, чтобы проверить твой фикс)
2. Если изменил решения архитектуры — обнови agents/handoffs/DECISIONS.md
3. Если появились новые блокеры от пользователя — добавь в agents/handoffs/USER-ACTIONS.md
4. Заверши работу

Это headless-режим. Всё, что не сохранишь в файлы, потеряется."

  claude -p \
    --permission-mode acceptEdits \
    "$prompt" 2>&1 | tee "$log_file"

  end_time=$(date +%s)
  duration=$((end_time - start_time))

  if [ -f "$out_file" ]; then
    echo ""
    echo "✅ [fix$ITER] $agent — за ${duration}с"
    echo "   Отчёт: $out_file"
  else
    echo ""
    echo "⚠️  [fix$ITER] $agent — не создал ожидаемый отчёт $out_file (за ${duration}с)"
    echo "   Лог: $log_file"
    # Может быть, агент сохранил под другим именем — поищем
    actual=$(ls -t agents/handoffs/[0-9][0-9][0-9]-from-${agent}-*.md 2>/dev/null | head -1 || true)
    if [ -n "$actual" ]; then
      echo "   Возможно, отчёт сохранён здесь: $actual"
    fi
  fi
done

echo ""
echo "================================================"
echo "🏁 Итерация исправлений $ITER завершена"
echo "================================================"
echo "Отчёты в: agents/handoffs/*-fix${ITER}.md"
echo "Логи в:   $LOG_DIR/fix${ITER}-*.log"
echo ""
echo "Что дальше:"
echo "  1. Прочитай отчёты, особенно от tester'а — закрылись ли P0/P1"
echo "  2. Если остались критичные баги — запусти повторно: ./fix-bugs.sh"
echo "  3. Если всё ОК — переходи к ручному тесту: cd 2x2-shop && pnpm dev"
echo "================================================"
