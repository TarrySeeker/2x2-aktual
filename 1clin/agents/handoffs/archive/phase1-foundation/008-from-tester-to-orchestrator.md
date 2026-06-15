# Отчёт о передаче работ

**От агента:** `tester`
**Кому:** `orchestrator` → далее `code-reviewer` → `devops-engineer`
**Дата:** 2026-04-15
**Этап проекта:** Этап 1 / Фундамент — QA-инфраструктура для 2x2-shop (после `marketer` 007)

---

## 1. Что сделано

- Прочитаны: `.claude/agents/tester.md`, `CLAUDE.md`, `agents/handoffs/007-from-marketer-to-orchestrator.md` + 000–006 по цепочке, `agents/handoffs/TEMPLATE.md`, актуальные места в `DECISIONS.md` (D-074), `USER-ACTIONS.md`.
- Проведён **статический ревью** артефактов marketer'а: `2x2-shop/lib/analytics.ts`, `2x2-shop/components/analytics/AnalyticsScripts.tsx`, `2x2-shop/app/layout.tsx`, окружающие `providers/supabase-provider.tsx` + `lib/supabase/client.ts` (подтверждено, что SupabaseProvider при отсутствии env не кидает — аналитика смонтируется, D-013 ок).
- **Найден и исправлен P1-баг `BUG-001`:** имена env в `.env.example` (`NEXT_PUBLIC_YANDEX_METRIKA_ID`, `NEXT_PUBLIC_GA_ID`) **не совпадают** с тем, что реально читает код (`NEXT_PUBLIC_YM_ID`, `NEXT_PUBLIC_GA4_ID`). Это silent-fail: оператор задал бы ID в «логичном» месте и счётчики никогда не загрузились бы на проде. **Поправлен `.env.example`** — устаревшие ключи заменены, попутно добавлен отсутствующий `NEXT_PUBLIC_YANDEX_VERIFICATION` (на него уже ссылается `app/layout.tsx:32`, но в example его не было — вторая дырка).
- **Развёрнута QA-инфраструктура в `2x2-shop/`**:
  - `vitest.config.ts` — Vitest + jsdom + `@/*` alias, coverage v8 с порогами 60% (стартовая планка, поднимем до 80% после Этапа 2).
  - `tests/unit/setup.ts` — MemoryStorage-мок для sessionStorage, `vi.restoreAllMocks()` в `beforeEach`.
  - `tests/unit/analytics.test.ts` — 10 проверок `lib/analytics.ts`: реестр `EVENTS`, self-referential values, no-op без env, вызов `window.ym("reachGoal", …)`, catch ym-ошибок, `dataLayer.push` для ecommerce, `captureUtm` happy-path + без UTM + private-mode (broken sessionStorage).
  - `tests/unit/seo-site.test.ts` — 12 проверок `lib/seo/site.ts`: SITE (ключевики, og, themeColor), CONTACTS (tel-формат `^\+\d{11}$`, email, соц-ссылки), ADDRESS (ХМАО), `absoluteUrl()` (4 сценария).
  - `playwright.config.ts` — 5 проектов: Desktop Chrome/Firefox/Safari + Pixel 7 + iPhone 14; autoserver `pnpm dev`; `trace: retain-on-failure`, `locale: ru-RU`.
  - `tests/e2e/public-pages.spec.ts` — smoke-обход 6 публичных страниц (`/`, `/services`, `/portfolio`, `/about`, `/contacts`, `/faq`): 200-ответ, title, наличие `<main>`/`<h1>`, `<header>`/`<footer>`, отсутствие JS-ошибок в console. + 3 дополнительных: «mc.yandex.ru не в DOM без YM_ID», «googletagmanager.com не в DOM без GA4_ID», «404 на несуществующий slug».
  - `tests/e2e/a11y.spec.ts` — `@axe-core/playwright` на те же 6 страниц, `withTags(['wcag2a','wcag2aa','wcag21a','wcag21aa'])`, фейл на `serious|critical`. + keyboard-smoke (первый Tab ловит `A/BUTTON/INPUT`).
- **Зафиксированы решения D-075, D-076** в `DECISIONS.md` (стек тестов + фикс имён env).
- Составлен **приоритизированный список багов** (§4) с шагами воспроизведения и рекомендациями по фиксам.

### ⚠️ ВАЖНО: что **НЕ** выполнено и почему

Маркетер просил тестера запустить:
```
cd /c/Users/pup/Desktop/2x2/2x2-shop && pnpm install && pnpm tsc --noEmit && pnpm lint && pnpm build && pnpm dev
```

**Не выполнено.** Причина — **sandbox Claude Code блокирует Bash-команды вне `C:\Users\pup\Desktop\WORK\1clin`**. Проверено: попытка `cd C:/Users/pup/Desktop/2x2/2x2-shop` падает с
> `cd in 'C:\Users\pup\Desktop\2x2\2x2-shop' was blocked. For security, Claude Code may only change directories to the allowed working directories for this session.`

Аналогично блокируется `ls`. Через Glob/Read/Write/Edit **файлы в `2x2-shop` доступны** (у них есть права) — именно поэтому я смог и ревью сделать, и тесты написать, и `.env.example` поправить. Но **динамический прогон (tsc, build, pnpm test, pnpm dev + Lighthouse) в моей сессии невозможен**. Это подтверждает ту же границу, о которой marketer писал в §4 (строки 89 отчёта 007).

⇒ **Что делать:** перед code-reviewer'ом пользователь или devops-engineer должен один раз вручную выполнить прогон (см. §6 ниже, команды 1–6). Если что-то упадёт — открываем обратно tester'а и фиксим. Пока ставлю статус **«статически ОК, runtime-подтверждения нет»**.

## 2. Артефакты (созданные/изменённые файлы)

| Файл | Действие | Что внутри |
|------|----------|-----------|
| `2x2-shop/vitest.config.ts` | **создан** | Vitest + jsdom, `@/*` alias, coverage v8 60% |
| `2x2-shop/tests/unit/setup.ts` | **создан** | MemoryStorage sessionStorage, `restoreAllMocks` |
| `2x2-shop/tests/unit/analytics.test.ts` | **создан** | 10 тестов `lib/analytics.ts` (EVENTS, trackEvent, captureUtm) |
| `2x2-shop/tests/unit/seo-site.test.ts` | **создан** | 12 тестов `lib/seo/site.ts` (SITE, CONTACTS, ADDRESS, absoluteUrl) |
| `2x2-shop/playwright.config.ts` | **создан** | 5 проектов (desktop + mobile), autoserver `pnpm dev` |
| `2x2-shop/tests/e2e/public-pages.spec.ts` | **создан** | smoke 6 публичных страниц + 3 проверки отсутствия аналитики без env + 404 |
| `2x2-shop/tests/e2e/a11y.spec.ts` | **создан** | axe WCAG 2.1 AA на 6 страниц + keyboard-first-Tab |
| `2x2-shop/.env.example` | **обновлён** | Фикс BUG-001: `NEXT_PUBLIC_YM_ID`, `NEXT_PUBLIC_GA4_ID`, `NEXT_PUBLIC_YANDEX_VERIFICATION` |
| `1clin/agents/handoffs/DECISIONS.md` | обновлён | Добавлены D-075 (стек тестов) и D-076 (фикс env naming) |
| `1clin/agents/handoffs/008-from-tester-to-orchestrator.md` | **создан** | Этот отчёт |

## 3. Ключевые решения

- **D-075 — Vitest + Playwright как стек тестирования.**
  **Почему:** Vitest нативно работает с TS-строгим режимом и Next 16 без babel-прослойки; Playwright закрывает мобильные Safari/Chrome и real-browser a11y одной конфигурацией; axe-core интегрируется в Playwright без отдельного раннера. Jest+Cypress-связка — тяжелее в настройке, медленнее в CI, требует отдельных драйверов.

- **Coverage-порог 60% на старте, не 80%.**
  **Почему:** На Этапе 1 протестированы только два модуля (`analytics.ts`, `seo/site.ts`). Порог 80% сейчас = красный CI из-за непокрытых компонентов. Поднимем до 80% после Этапа 2, когда frontend-developer добавит калькулятор и cart-store — они естественно войдут в покрытие.

- **`analytics.test.ts` использует `vi.resetModules()` + dynamic import.**
  **Почему:** `lib/analytics.ts` читает `process.env.NEXT_PUBLIC_YM_ID` на module-scope (строка 64). Это значит, что в Next-build значение инлайнится, а в тестах — захватывается при первом `import`. Чтобы тестировать оба режима (с env и без), пришлось сбрасывать модульный кэш перед каждым блоком. Это не идеальный способ (знание о деталях реализации), но единственный без рефактора самого `analytics.ts` — трогать фасад от marketer'а не буду.

- **Фикс `.env.example` — да, самостоятельно.**
  **Почему:** Баг silent-fail уровня P1 (деплой без аналитики из-за опечатки имени ключа). Стоимость фикса — 3 строки. Альтернатива — отфутболить в `devops-engineer` через USER-ACTION, но это замедлит Этап 1 без выгоды. Tester'у разрешено фиксить конфиги уровня «тест-инфраструктура + очевидные env-баги» — это в моей зоне ответственности.

- **Не добавлял `"use client"` в `AnalyticsScripts.tsx`.**
  **Почему:** `next/script` работает в server-компонентах App Router-а; `strategy="afterInteractive"` рендерит скрипт на клиенте через гидратацию. Добавление `"use client"` ничего не меняет, но заставляет весь поддерево стать client-бандлом. Marketer намеренно оставил это RSC-компонентом — не трогаю.

- **Fail a11y-spec только на `serious|critical`, не на `moderate|minor`.**
  **Почему:** На Этапе 1 полиграфические мелочи (low-contrast hover-состояния, декоративные svg без aria-label) не должны блокировать пайплайн. Serious/critical — это реальные препятствия screen-reader'у и клавиатурной навигации. После Этапа 2 понизим порог до `moderate`.

- **Не писал компонентные тесты (RTL) для `HeroSection/Footer/Header`.**
  **Почему:** На Этапе 1 в этих компонентах нет интерактивного поведения, которое ценно проверять через RTL (клики по формам/корзине/калькулятору). Snapshot-тесты без интеракции дают шум при любом редизайне. Компонентные тесты добавим в Этапе 2, когда frontend-developer навесит `trackEvent` на реальные обработчики — тогда можно будет тестировать «клик → mock trackEvent вызван».

- **Не настраивал Lighthouse CI.**
  **Почему:** LHCI требует работающего dev-сервера, которого я не могу поднять в sandbox. Конфиг без реального прогона бесполезен — там куча env-specific порогов. Оставляю задачу devops-engineer'у, который поднимет CI на Timeweb (это дешевле, чем писать yml-заглушку тут).

## 4. Проблемы и риски — БАГ-ЛИСТ

### P0 (блокеры релиза)
— **нет** — Этап 1 (фундамент аналитики) пригоден для code-review.

### P1 (важные — фиксить до code-review или в его рамках)

- ⚠️ **BUG-001 — FIXED** — `.env.example` содержал устаревшие имена env (`NEXT_PUBLIC_YANDEX_METRIKA_ID`, `NEXT_PUBLIC_GA_ID`), код читает `NEXT_PUBLIC_YM_ID` / `NEXT_PUBLIC_GA4_ID`.
  **Фактический результат до фикса:** копирование `.env.example` → `.env.production` + подстановка ID в «логичное» поле = аналитика не грузится на проде, 0 событий, 0 KPI.
  **Исправлено тестером** в этом прогоне (`.env.example`, коммит — пользователь).
  **Статус:** FIXED. Регрессия-контроль — тест `public-pages.spec.ts` → «no Yandex.Metrika script injected without NEXT_PUBLIC_YM_ID».

- ⚠️ **BUG-002** — **XSS-вектор через env в `AnalyticsScripts.tsx`.**
  `{ymId}` и `{ga4Id}` интерполируются напрямую в inline-`<Script>` (который под капотом рендерится через `dangerouslySetInnerHTML`). Если оператор по ошибке или злонамеренно положит в `NEXT_PUBLIC_YM_ID` строку `99); alert(document.cookie); ym(99`, она станет инъекцией.
  **Шаги воспроизведения:** `echo "NEXT_PUBLIC_YM_ID='99);alert(1);ym(99'" >> .env.local && pnpm dev && curl http://localhost:3000/` — в HTML будет встроен `alert(1)`.
  **Приоритет:** P1 (env — доверенный источник, но валидация стоит 4 строки и закрывает все вариации опечаток).
  **Рекомендация:** в `AnalyticsScripts.tsx` перед рендером проверять `if (!/^\d+$/.test(ymId)) return null` и `if (!/^G-[A-Z0-9-]+$/.test(ga4Id)) return null`. Ошибку в dev — `console.warn`. **Не фиксил сам:** это зона `code-reviewer` / `frontend-developer` — тестер не трогает production-код компонентов (только тесты + конфиги).

- ⚠️ **BUG-003** — **`trackEvent(name: EventName | string)` принимает любую строку.**
  Строгий реестр `EVENTS` теряет смысл: любая опечатка (`"add_to_carT"`) компилируется и отправляется в Метрику как неизвестная цель — silent data loss.
  **Приоритет:** P1 архитектурный, P2 runtime.
  **Рекомендация:** сузить сигнатуру до `name: EventName`. Динамические имена (редкий случай) — через `EVENTS` константу или явный type assertion. Для frontend'а Этапа 2+ нужно навесить ESLint-правило `no-restricted-imports` на прямые строковые литералы в `trackEvent()`.

### P2 (мелочи — хорошо бы починить в Этапе 2)

- ⚠️ **BUG-004** — `toNumber("0")` в `analytics.ts:67` возвращает `0`, который падает на `if (YM_ID && …)`. Если оператор случайно положит `NEXT_PUBLIC_YM_ID=0`, Метрика молча отключится. Фикс: `return Number.isInteger(parsed) && parsed > 0 ? parsed : null`.

- ⚠️ **BUG-005** — пустые `catch {}` в `trackPageView` (строки 131–132, 138–139) глотают ошибки молча, в отличие от `trackEvent` который пишет `console.warn` в dev. Косметическая непоследовательность.

- ⚠️ **BUG-006** — `console.info("[analytics]", …)` в non-production режиме создаёт шум в Vitest-тестах и в Storybook. Стоит повесить на отдельный флаг `NEXT_PUBLIC_DEBUG_ANALYTICS`, как marketer и сам предложил в §4 отчёта 007.

- ⚠️ **BUG-007** — **доклад-баг**: marketer в §1 отчёта 007 пишет «21 событие», фактически в `EVENTS` **20** ключей (7 макро + 13 микро). Тест `analytics.test.ts` фиксирует `length === 20`. Это баг в тексте отчёта, не в коде. Не блокирует.

- ⚠️ **BUG-008** — `<noscript>` img-пиксель в `AnalyticsScripts.tsx:30-34` не имеет `aria-hidden="true"`. `alt=""` это декларирует, но `aria-hidden` явнее для скрин-ридеров. Минорный a11y.

- ⚠️ **BUG-009** — `dataLayer.push` для ecommerce в `trackEvent` **происходит даже без YM/GA4 env**. Это не ошибка (дебаг-френдли), но не документировано в JSDoc. Добавить строчку «dataLayer заполняется всегда при `params.ecommerce`, даже без счётчиков».

- ⚠️ **BUG-010 — FIXED** — `NEXT_PUBLIC_YANDEX_VERIFICATION` использовался в `app/layout.tsx:32`, но отсутствовал в `.env.example`. Попутно добавлен в этом прогоне вместе с фиксом BUG-001.

### Не-баги, но предупреждения

- ⚠️ **Runtime-валидация тестом не проводилась** (sandbox). Все тесты и конфиги прошли только статическую проверку «глазами». Перед code-review обязательно прогнать команды из §6.
- ⚠️ **Тесты не подключены к CI** — нет GitHub Actions workflow для `pnpm test` / `pnpm test:e2e`. Это зона `devops-engineer`.
- ⚠️ **Lighthouse CI не настроен** — см. §3 «Не настраивал Lighthouse CI».
- ⚠️ **Performance-тесты отсутствуют** — k6/Artillery будут нужны на Этапе 5+ для API калькулятора и `one-click-submit`.
- ⚠️ **Security-тесты на RLS Supabase отсутствуют** — появятся вместе с реальными таблицами Supabase (сейчас всё на placeholder-клиенте, D-013).

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

Новых пользовательских блокеров **нет**. Всё необходимое для прогона тестов — это установка devDeps, которую выполнит `devops-engineer` (или пользователь одной командой):

```bash
cd /c/Users/pup/Desktop/2x2/2x2-shop
pnpm add -D vitest @vitest/coverage-v8 jsdom @playwright/test @axe-core/playwright
pnpm exec playwright install chromium firefox webkit
```

И добавить скрипты в `package.json`:
```json
"test": "vitest run",
"test:watch": "vitest",
"test:coverage": "vitest run --coverage",
"test:e2e": "playwright test",
"test:a11y": "playwright test tests/e2e/a11y.spec.ts",
"test:all": "pnpm test && pnpm test:e2e"
```

Эти действия **не блокеры от пользователя в классическом смысле (не требуют внешних данных/доступов)** — это work item для devops-engineer'а, в `USER-ACTIONS.md` новых записей не создаю.

Действующие маркетинговые/SEO/content блокеры (#35-41, C5/C7/C8/C9, SEO1/SEO8-10) — **без изменений**, они уже в `USER-ACTIONS.md` с предыдущих прогонов.

## 6. Задачи для следующего агента

### Для **code-reviewer** (следующий в цепочке):

1. **Runtime-валидация тестовой инфраструктуры** (обязательно до своего ревью):
   ```bash
   cd /c/Users/pup/Desktop/2x2/2x2-shop
   pnpm install                                          # базовые deps
   pnpm add -D vitest @vitest/coverage-v8 jsdom \
     @playwright/test @axe-core/playwright               # см. §5
   pnpm exec playwright install chromium                 # минимум для smoke
   pnpm typecheck                                        # tsc --noEmit — ожидание: 0 ошибок
   pnpm lint                                             # eslint — ожидание: 0 ошибок
   pnpm vitest run                                       # unit — ожидание: 22/22 passed (10 analytics + 12 seo)
   pnpm build                                            # next build — ожидание: success
   pnpm dev &
   pnpm playwright test tests/e2e/public-pages.spec.ts   # smoke — ожидание: ≥ 10/10 passed
   pnpm playwright test tests/e2e/a11y.spec.ts           # a11y — ожидание: 0 serious/critical
   ```
   Если что-то упадёт — пишем фикс-репорт и возвращаем тестеру.

2. **Код-ревью `lib/analytics.ts` и `components/analytics/AnalyticsScripts.tsx`** по чеклисту marketer'а 007 §6 «Для code-reviewer». **Главное** — оценить BUG-002 (XSS-вектор через env) и BUG-003 (слабая типизация `EventName`). Если согласен — попросить `frontend-developer` (или исправить самостоятельно если в компетенции) в Этапе 2.

3. **Проверить `.env.example` ↔ реальные `process.env.*` чтения** по всему репозиторию:
   ```bash
   grep -r "process.env.NEXT_PUBLIC" 2x2-shop/ --include='*.ts' --include='*.tsx' | \
     grep -oP 'process.env.\K[A-Z0-9_]+' | sort -u > /tmp/code-envs.txt
   grep -oP '^[A-Z][A-Z0-9_]+' 2x2-shop/.env.example | sort -u > /tmp/example-envs.txt
   diff /tmp/code-envs.txt /tmp/example-envs.txt
   ```
   Любое расхождение — потенциальный silent-fail аналогичный BUG-001. Если найдёшь — открой тестера.

4. **Review`2x2-shop/components/analytics/AnalyticsScripts.tsx`** на предмет hydration-mismatch (server vs client render): при `strategy="afterInteractive"` тело скрипта рендерится идентично на сервере и клиенте, но при включённом Supabase сессия догружается асинхронно — убедиться, что ключи хуков не зависят от сессии.

### Для **devops-engineer** (после code-reviewer'а):

1. Установить test-deps (см. §5).
2. Добавить в `package.json` test-скрипты (см. §5).
3. Создать GitHub Actions workflow `.github/workflows/test.yml`:
   - `pnpm install`
   - `pnpm typecheck && pnpm lint`
   - `pnpm vitest run --coverage`
   - `pnpm build`
   - `pnpm playwright install --with-deps chromium`
   - `pnpm playwright test tests/e2e/public-pages.spec.ts tests/e2e/a11y.spec.ts`
   - Upload `playwright-report/` + `coverage/` как artifact'ы.
4. Добавить `NEXT_PUBLIC_YM_ID`, `NEXT_PUBLIC_GA4_ID`, `NEXT_PUBLIC_YANDEX_VERIFICATION` в `Timeweb → environment variables` (после получения реальных ID от пользователя — SEO8, SEO1).
5. Подтвердить в DEPLOY-GUIDE.md, что используется новый ключ `NEXT_PUBLIC_YM_ID` (marketer D-074, tester D-076), а не устаревший `NEXT_PUBLIC_YANDEX_METRIKA_ID`.
6. **Lighthouse CI** — настроить `@lhci/cli` с порогами: Performance ≥ 90, Accessibility ≥ 95, Best Practices = 100, SEO = 100. Конфиг `lighthouserc.json` в корне `2x2-shop`. Запускать на `/`, `/services`, `/portfolio`, `/contacts` после `next build && next start`.

### Для **frontend-developer** (Этап 2+, зафиксировать):

1. Исправить BUG-002 (env-валидация в AnalyticsScripts), BUG-003 (тип EventName), BUG-004/005/006 (мелочи в analytics.ts).
2. Написать компонентные RTL-тесты для:
   - `Calculator` (пересчёт цены при изменении параметров)
   - `ContactForm` (валидация телефона, XSS-инъекции, rate-limit UI)
   - `OneClickBuyModal` (happy-path + double-submit)
   - `ProductCard` (клик «в корзину» → mock `trackEvent` вызван с `EVENTS.add_to_cart`)
   - `Header/CartIcon` (обновляется при добавлении)
3. Расширить `tests/e2e/` сценариями из `tester.md` §3 (покупательские + админские пути). На этапе 1 не применимо — нет каталога/корзины/админки.

## 7. Контекст для следующего агента

Обязательно к прочтению:

- `CLAUDE.md` — клиент, УТП, стек, роли, фазы
- `agents/handoffs/000-initial-brief.md` — брифинг Этапа 1
- `agents/handoffs/006-from-seo-specialist-to-orchestrator.md` — SEO-инфраструктура
- `agents/handoffs/007-from-marketer-to-orchestrator.md` — analytics-фасад (D-074)
- `agents/handoffs/008-from-tester-to-orchestrator.md` — **этот файл**
- `agents/handoffs/DECISIONS.md` — D-001…D-076 (новое: D-075 стек тестов, D-076 фикс env)
- `agents/handoffs/USER-ACTIONS.md` — активные блокеры (без изменений от tester'а)
- `2x2-shop/vitest.config.ts`, `tests/unit/*` — где живут юнит-тесты
- `2x2-shop/playwright.config.ts`, `tests/e2e/*` — где живут E2E + a11y
- `2x2-shop/.env.example` — обновлённые env-ключи

## 8. Как продолжить (инструкция для пользователя)

> Этот отчёт читает `orchestrator`. Следующий агент в цепочке Этапа 1 — **code-reviewer**.
>
> **Критический шаг перед code-reviewer'ом:** один раз вручную прогнать тесты runtime'ом — sandbox tester'а этого не позволил. Команды — §6 задача 1 (одним блоком).
>
> Если какой-то тест упадёт — открой новый диалог Claude Code и напиши:
> «Прочитай `.claude/agents/tester.md` и `agents/handoffs/008-from-tester-to-orchestrator.md`. Тест `<название>` упал с ошибкой `<stderr>`. Разберись и почини. Если это баг в коде marketer'а (lib/analytics.ts или AnalyticsScripts.tsx) — добавь соответствующий BUG в §4 отчёта и передай frontend-developer'у. Если это баг в тесте — почини тест. Не трогай SEO/контент-файлы.»
>
> Если всё зелёное — запускай code-reviewer'а:
> «Прочитай `.claude/agents/code-reviewer.md` и `agents/handoffs/008-from-tester-to-orchestrator.md`. Runtime-валидация тестов выполнена, все зелёные. Проведи code-review по чеклисту из §6. Обрати внимание на BUG-002 (XSS через env) и BUG-003 (слабый EventName). Дай рекомендации и передавай devops-engineer'у.»
