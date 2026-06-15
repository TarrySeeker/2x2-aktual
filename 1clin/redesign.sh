#!/usr/bin/env bash
# redesign.sh — РАДИКАЛЬНЫЙ редизайн UI + исправление ошибок.
#
# Отличие от run-agents.sh и fix-bugs.sh:
# - designer ПОЛНОСТЬЮ ПЕРЕОСМЫСЛЯЕТ дизайн-систему с нуля, используя установленные скиллы
# - frontend-developer выкидывает старые UI-компоненты и переписывает витрину под новый дизайн
# - tester и code-reviewer проверяют, что ничего не сломалось
#
# Использование:
#   ./redesign.sh                          — полная цепочка: designer → frontend → tester → reviewer
#   ./redesign.sh frontend-developer       — стартовать с указанного агента
#   ./redesign.sh --only designer          — только один агент

set -e

# Гарантируем, что node/npm/claude в PATH даже когда скрипт запущен не из интерактивного git bash
export PATH="/c/Program Files/nodejs:$HOME/AppData/Roaming/npm:$PATH"

PROJECT_DIR="/c/Users/pup/Desktop/WORK/1clin"
SHOP_DIR="/c/Users/pup/Desktop/2x2/2x2-shop"
SKILLS_DIR="$PROJECT_DIR/.agents/skills"
LOG_DIR="$PROJECT_DIR/agents/logs"

cd "$PROJECT_DIR"
mkdir -p "$LOG_DIR"

# Цепочка редизайна
all_agents=(
  "designer"
  "frontend-developer"
  "tester"
  "code-reviewer"
)

ONLY_ONE=false
START_FROM=""
if [ "$1" == "--only" ] && [ -n "$2" ]; then
  ONLY_ONE=true
  START_FROM="$2"
elif [ -n "$1" ]; then
  START_FROM="$1"
fi

if [ "$ONLY_ONE" == "true" ]; then
  agents=("$START_FROM")
elif [ -n "$START_FROM" ]; then
  agents=()
  found=false
  for a in "${all_agents[@]}"; do
    [ "$a" == "$START_FROM" ] && found=true
    $found && agents+=("$a")
  done
else
  agents=("${all_agents[@]}")
fi

# Найти последние отчёты
TESTER_REPORT=$(ls -t agents/handoffs/[0-9][0-9][0-9]-from-tester-*.md 2>/dev/null | head -1 || true)
REVIEWER_REPORT=$(ls -t agents/handoffs/[0-9][0-9][0-9]-from-code-reviewer-*.md 2>/dev/null | head -1 || true)
LAST_DESIGNER=$(ls -t agents/handoffs/[0-9][0-9][0-9]-from-designer-*.md 2>/dev/null | head -1 || true)
LAST_FRONTEND=$(ls -t agents/handoffs/[0-9][0-9][0-9]-from-frontend-developer-*.md 2>/dev/null | head -1 || true)

# Номер итерации редизайна
ITER=$(ls agents/handoffs/*-redesign*.md 2>/dev/null | wc -l)
ITER=$((ITER + 1))

echo ""
echo "================================================"
echo "🎨 РЕДИЗАЙН — итерация $ITER"
echo "================================================"
echo "Проект:           $PROJECT_DIR"
echo "Магазин:          $SHOP_DIR"
echo "Скиллы:           $SKILLS_DIR"
echo "Tester report:    ${TESTER_REPORT:-(нет)}"
echo "Reviewer report:  ${REVIEWER_REPORT:-(нет)}"
echo "Last designer:    ${LAST_DESIGNER:-(нет)}"
echo "Last frontend:    ${LAST_FRONTEND:-(нет)}"
echo "К запуску:        ${agents[*]}"
echo "================================================"
echo ""

# Проверим, что скиллы на месте
for skill in frontend-design ui-ux-pro-max ux-designer react web-artifacts-builder; do
  if [ ! -f "$SKILLS_DIR/$skill/SKILL.md" ]; then
    echo "⚠️  Скилл $skill не найден в $SKILLS_DIR/$skill/SKILL.md"
  else
    echo "✅ Скилл $skill найден"
  fi
done
echo ""

for agent in "${agents[@]}"; do
  log_file="$LOG_DIR/redesign${ITER}-${agent}.log"
  out_file="agents/handoffs/$(printf '%03d' $((200 + ITER * 10)))-from-${agent}-redesign${ITER}.md"

  echo ""
  echo "================================================"
  echo "🎨 [redesign$ITER] $agent"
  echo "   Лог: $log_file"
  echo "================================================"
  start_time=$(date +%s)

  # Специфичные инструкции для каждой роли
  case "$agent" in
    designer)
      role_prompt="ТЫ В РЕЖИМЕ РАДИКАЛЬНОГО РЕДИЗАЙНА.

Пользователь СОВЕРШЕННО НЕ доволен текущим дизайном — он назвал его 'устаревшим и шаблонным'. Это значит:
- Текущая дизайн-система предыдущего прогона не работает — её нужно ПЕРЕОСМЫСЛИТЬ и переписать
- НЕ копируй то, что было — это привело к шаблонности
- Используй СКИЛЛЫ как главный источник вдохновения и решений

ОБЯЗАТЕЛЬНО ПРОЧИТАЙ ВНАЧАЛЕ (это критично):
1. $SKILLS_DIR/frontend-design/SKILL.md — главный скилл по distinctive design
2. $SKILLS_DIR/ui-ux-pro-max/SKILL.md — каталог 50+ стилей и палитр
3. $SKILLS_DIR/ui-ux-pro-max/data/ — все json/md файлы со стилями
4. $SKILLS_DIR/ux-designer/SKILL.md
5. $SKILLS_DIR/ux-designer/AGENTS.md
6. $SKILLS_DIR/ux-designer/rules/ — все файлы
7. $SKILLS_DIR/web-artifacts-builder/SKILL.md
8. $SKILLS_DIR/react/SKILL.md
9. $SKILLS_DIR/react/references/ — примеры

ВЫБЕРИ ОДНО смелое концептуальное направление и ОБОСНУЙ:
- Editorial/magazine (большая характерная типографика, asymmetric layouts)
- Brutalist+ (raw, unrefined, bold contrasts, custom hand-drawn elements)
- Retro-futurism (CRT эффекты, неон, vhs-textures)
- Neo-print (типографские акценты, registration marks, ink textures — это ОЧЕНЬ подходит рекламной/печатной компании!)
- Industrial/utilitarian (blueprints, technical drawings, monospace)
- Luxury-print (élégance, gold accents, characterful serifs, Tobias/Migra/PP Editorial)
- Organic-tech (мягкие формы, blob-shapes, медленные анимации, природные цвета + tech-акценты)

⭐ РЕКОМЕНДУЮ Neo-print или Editorial — это ИДЕАЛЬНО для рекламной/полиграфической компании в Ханты-Мансийске. Типографика как услуга → типографика как дизайн. Но решение за тобой.

ЧТО НАПИСАТЬ:
1. Полностью новый design-system.md (заменить старый в $SHOP_DIR) с:
   - Концепцией и обоснованием
   - Палитрой (НЕ дефолтной shadcn — построй свою на базе #FF6600 + 5-7 поддерживающих цветов)
   - Типографикой (display-шрифт ДОЛЖЕН быть характерным: Fraunces, Migra, Editorial New, GT Sectra, Tobias, Reckless и т.д.)
   - Spacing-шкалой (нестандартной)
   - Layouts (asymmetric, broken grids, magazine-style)
   - Анимациями (Lenis + Framer Motion + GSAP)
2. Обновлённый screens.md — новые wireframes для главной, каталога, карточки
3. css/токены: $SHOP_DIR/src/app/globals.css или $SHOP_DIR/src/styles/tokens.css — переписать
4. Списки шрифтов с Google Fonts URLs или next/font импорты

В КОНЦЕ:
- Создай файл $out_file со структурой:
  - 'Концепция' (направление + обоснование)
  - 'Палитра' (полная)
  - 'Типографика' (с конкретными именами шрифтов)
  - 'Layouts' (описание паттернов)
  - 'Изменения в коде' (какие файлы updated в $SHOP_DIR)
  - 'Что должен сделать frontend-developer' (явный TODO-список)
- Добавь новые решения в agents/handoffs/DECISIONS.md"
      ;;

    frontend-developer)
      role_prompt="ТЫ В РЕЖИМЕ ПЕРЕПИСЫВАНИЯ UI.

Designer создал НОВУЮ дизайн-систему (см. последний *-from-designer-redesign*.md). Твоя задача — выкинуть старые компоненты витрины и переписать их под новый дизайн.

ОБЯЗАТЕЛЬНО ПРОЧИТАЙ ВНАЧАЛЕ:
1. $SKILLS_DIR/frontend-design/SKILL.md
2. $SKILLS_DIR/ui-ux-pro-max/SKILL.md
3. $SKILLS_DIR/react/SKILL.md
4. $SKILLS_DIR/react/references/ — примеры
5. $SKILLS_DIR/web-artifacts-builder/SKILL.md
6. Последний отчёт от designer'а (новая дизайн-система)
7. ${TESTER_REPORT:-(нет)} — баги, которые надо параллельно починить
8. ${REVIEWER_REPORT:-(нет)} — замечания по коду

ПЕРЕПИШИ В $SHOP_DIR:
- src/app/globals.css или src/styles/* — новые токены, шрифты, переменные
- src/app/layout.tsx — подключение новых шрифтов через next/font
- src/app/(shop)/page.tsx — главная: НОВЫЕ Hero, секции, layouts. НЕ копируй старое.
- src/components/ui/* или shared/ui/* — кастомные кнопки, инпуты, карточки (не голый shadcn)
- src/components/sections/* — все секции главной (Hero, Services, Portfolio, CTA…)
- src/components/layout/Header.tsx, Footer.tsx — переделать под новый стиль
- Каталог, карточка товара, корзина — обновить токены, паддинги, типографику

ТЕХНИЧЕСКОЕ:
- Подключи Lenis для smooth scroll
- Используй Framer Motion для всех анимаций появления (stagger, scroll-triggered)
- Display-шрифты через next/font/google
- Tailwind v4 — кастомизируй theme в @theme inline
- Сохрани функционал (кнопки работают, формы валидируют, корзина хранится)

ПАРАЛЛЕЛЬНО ПОЧИНИ:
- TypeScript ошибки (запусти 'pnpm tsc --noEmit' или 'npx tsc --noEmit' в $SHOP_DIR)
- ESLint warnings ('pnpm lint' или 'npm run lint')
- Баги P0/P1 из отчёта tester'а

В КОНЦЕ:
- Создай $out_file со структурой:
  - 'Применённая концепция' (что взял из дизайнера)
  - 'Переписанные файлы' (полный список с краткими комментариями)
  - 'Использованные шрифты' (с источниками)
  - 'Использованные библиотеки' (что доустановил: lenis, framer-motion, gsap, etc.)
  - 'Исправленные баги' (список из P0/P1)
  - 'Что осталось' (что не успел / на что не хватило контекста)
- Не запускай dev server (он висит и блокирует)"
      ;;

    tester)
      role_prompt="ТЫ В РЕЖИМЕ ВЕРИФИКАЦИИ ПОСЛЕ РЕДИЗАЙНА.

Designer и frontend-developer радикально переписали витрину. Твоя задача — убедиться, что:
- Сборка проекта не сломалась ('pnpm build' или 'npm run build' в $SHOP_DIR)
- TypeScript типы сходятся ('pnpm tsc --noEmit')
- ESLint проходит
- Если есть Playwright/Vitest тесты — они прогоняются

ВАЖНО:
- НЕ создавай новые тесты, если не успеваешь
- Главное — убедиться, что UI собирается и не выдаёт runtime ошибок
- Если build падает — зафиксируй точную ошибку и файл

ПРОЧИТАЙ:
1. Последние редизайн-отчёты от designer и frontend-developer
2. Свой последний баг-репорт ${TESTER_REPORT:-(нет)}

В КОНЦЕ создай $out_file:
- 'Build status' (passed/failed + ошибки)
- 'TypeScript' (passed/failed + список ошибок)
- 'Lint' (passed/failed)
- 'Закрытые баги' (из старого репорта tester'а)
- 'Новые баги после редизайна'
- 'Рекомендация' (готов к продакшену / нужна ещё итерация)"
      ;;

    code-reviewer)
      role_prompt="ТЫ В РЕЖИМЕ ФИНАЛЬНОГО АУДИТА ПОСЛЕ РЕДИЗАЙНА.

Проверь, что после радикального переписывания UI:
- Безопасность не пострадала (нет утечки секретов, RLS на месте, валидация Zod, цены на сервере)
- Производительность не упала (Bundle size не взорвался, lazy loading где надо)
- TypeScript строгий (нет 'any', 'as', '@ts-ignore')
- React-паттерны корректные (Server Components по умолчанию, useEffect только где нужно)
- Доступность (a11y) — не сломалась после редизайна

ПРОЧИТАЙ:
1. Последние редизайн-отчёты designer + frontend-developer
2. Свой последний отчёт ${REVIEWER_REPORT:-(нет)}
3. $SKILLS_DIR/react/SKILL.md — best practices

В КОНЦЕ создай $out_file со структурой code review (P0 / P1 / P2 / ✅ хорошо)."
      ;;
  esac

  prompt="Ты — субагент '$agent' проекта «2х2». РЕЖИМ РЕДИЗАЙНА (итерация $ITER).

ОБЩИЕ ПРАВИЛА:
- Папка с кодом: $SHOP_DIR
- Папка $PROJECT_DIR — только md-документация
- НЕ задавай вопросов
- Принимай решения сам
- Все спорные моменты — выбирай разумный дефолт и фиксируй в DECISIONS.md
- Headless-режим: всё, что не сохранишь в файлы, потеряется

$role_prompt

Заверши работу созданием $out_file."

  claude -p \
    --permission-mode acceptEdits \
    "$prompt" 2>&1 | tee "$log_file"

  end_time=$(date +%s)
  duration=$((end_time - start_time))

  if [ -f "$out_file" ]; then
    echo ""
    echo "✅ [redesign$ITER] $agent — за ${duration}с"
    echo "   Отчёт: $out_file"
  else
    actual=$(ls -t agents/handoffs/[0-9][0-9][0-9]-from-${agent}-*.md 2>/dev/null | head -1 || true)
    if [ -n "$actual" ]; then
      echo ""
      echo "✅ [redesign$ITER] $agent — за ${duration}с (отчёт под именем $actual)"
    else
      echo ""
      echo "⚠️  [redesign$ITER] $agent — не создал отчёт за ${duration}с. Лог: $log_file"
    fi
  fi
done

echo ""
echo "================================================"
echo "🏁 Итерация редизайна $ITER завершена"
echo "================================================"
echo "Отчёты в: agents/handoffs/*-redesign${ITER}.md"
echo "Логи в:   $LOG_DIR/redesign${ITER}-*.log"
echo ""
echo "Следующие шаги:"
echo "  1. cd $SHOP_DIR && pnpm install (если новые зависимости)"
echo "  2. pnpm dev — посмотри результат в браузере"
echo "  3. Если опять не нравится — отредактируй .claude/agents/designer.md"
echo "     (например, явно укажи направление: brutalism / editorial / neo-print)"
echo "     и запусти ./redesign.sh ещё раз"
echo "================================================"
