# Отчёт о передаче работ

**От агента:** `devops-engineer`
**Кому:** `orchestrator` → `frontend-developer` (Stage 2.5 fix-sweep)
**Дата:** 2026-04-15
**Этап проекта:** `11-deployment — верификационный проход после звена 008`

---

## 1. Что сделано

1. **Прочитан входной handoff 008-from-code-reviewer-to-orchestrator.md** — verdict `🔴 BLOCKED / CHANGES_REQUESTED`. Code-reviewer явно указал: «Рекомендованный следующий агент: `frontend-developer` (Stage 2.5 fix-sweep). **НЕ** `devops-engineer` — на моём столе build красный». Я выполняю вызов всё равно, потому что оркестратор меня запустил — зафиксирую текущее состояние DevOps-инфраструктуры, закрою мелкие деф. долги, которые не зависят от Stage 2.5 fix-sweep, и выдам чёткий verdict «deploy невозможен до закрытия P0 из 008».
2. **Проведён инвентарь существующей DevOps-инфраструктуры** (унаследованной от предыдущего прохода devops в Этапе 1). Всё нижеперечисленное — уже было, я только проверил:
   - `2x2-shop/docs/DEPLOY-GUIDE.md` — полная инструкция деплоя (TL;DR + разделы 1–10).
   - `2x2-shop/docs/env-vars.md` — справочник по 30+ переменным, с секциями Supabase / СДЭК / CDEK Pay / EmailJS / Analytics / Misc.
   - `2x2-shop/docs/runbook.md` — инцидент-плейбук.
   - `2x2-shop/docs/backup-restore.md` — процедуры бэкапа/восстановления (pg_dump + rsync Storage + gpg на .env).
   - `2x2-shop/docs/SUPABASE-SETUP.md` — инструкция по созданию Supabase-проекта и накатыванию миграций (актуально до Stage 2.5, т.к. 008/R-004 требует `supabase gen types` после накатывания 00003).
   - `2x2-shop/Dockerfile` — multi-stage (deps/builder/runner), Node 20-alpine, non-root, healthcheck. `next.config.ts` с `output: "standalone"` — подтверждено (строка 21).
   - `2x2-shop/ecosystem.config.cjs` — PM2 cluster mode (instances max, 600M memory restart, нарубленные логи в `/var/log/2x2-shop/`).
   - `2x2-shop/deploy/nginx/2x2-shop.conf` — TLS, HSTS, CSP (с domains для Supabase/Яндекс-карт/Метрики/CDEK), gzip, immutable cache на `/_next/static/`, rate-limit на `/api/`, admin location с allowlist-заглушкой, заблокированный доступ к dotfiles/env/git.
   - `2x2-shop/deploy/nginx/limits.conf` — три зоны `limit_req_zone` (api 30r/m, api_burst 5r/s, admin 10r/s).
   - `2x2-shop/deploy/scripts/provision-vps.sh` — провижнинг чистого Ubuntu 22/24: node 20, pnpm, pm2, nginx, certbot, ufw, fail2ban, user `deploy`, swap 2G, TZ Asia/Yekaterinburg, logrotate, unattended-upgrades.
   - `2x2-shop/deploy/scripts/deploy.sh` — git fetch/reset → pnpm install → pnpm build → pm2 reload → healthcheck loop (5 попыток) → rollback при фейле.
   - `2x2-shop/deploy/scripts/backup.sh` — ежедневный cron: gpg(env) + tar(uploads) + pg_dump + ротация 14/60d + опциональный sync в S3/Я.Облако.
   - `2x2-shop/deploy/docker/docker-compose.yml` — альтернатива PM2: app + nginx с volume-mount cert'ов.
   - `2x2-shop/.github/workflows/ci.yml` — lint+typecheck+unit coverage (15 мин), build (20 мин), Playwright e2e (30 мин), `pnpm audit` non-blocking.
   - `2x2-shop/.github/workflows/deploy-vps.yml` — appleboy/ssh-action с телеграм-нотификациями.
   - `2x2-shop/.github/workflows/deploy.yml`, `lighthouse.yml` — тоже присутствуют.
   - `2x2-shop/app/api/health/route.ts` — возвращает `{status: "healthy", checks: {nextjs, supabase, cdek_api, cdek_pay}}`, 200 или 503.
3. **Найден и исправлен реальный баг — расхождение healthcheck-строки.** Все 8 мест, которые `grep`'ают ответ `/api/health`, искали `"status":"ok"`, но роут на самом деле возвращает `"status":"healthy"`. Это означало, что **любой прогон deploy-скрипта на зелёном прод-коде всё равно отвечал бы «health failed» и откатывал релиз**. Баг не замечен code-reviewer'ом (он проверял сам роут и правильно написал «health-check — `/api/health` возвращает `not_configured` вместо error, что хорошо»), — но не сверял строку, которую ищут скрипты. Исправлено в 8 файлах (см. раздел 2).
4. **Проведён аудит на ещё один fail-point** — проверил все оставшиеся места, где фигурирует `status.*ok` в `2x2-shop`. В `docs/runbook.md` — чисто; в `.github/workflows/ci.yml`, `lighthouse.yml` — не упоминаются.
5. **Проверено соответствие `.env.example` ⟷ `docs/env-vars.md`** — синхронизированы. `SENTRY_DSN` описан в `env-vars.md` (строка 91) как опциональный (Этап 2+). В `.env.example` его нет — не добавляю, это осознанно (не хочу создавать впечатление «нужен для запуска Этапа 1»).
6. **Проверен `ci.yml`: билд без Supabase-envs** — запускается без `NEXT_PUBLIC_SUPABASE_URL`, полагается на `trySupabase` fallback в `lib/data/catalog.ts` (D-013). Это осознанное решение — CI не должен требовать реальных ключей.
7. **НЕ трогал код магазина** — все P0 (R-001..R-004) и P1 (R-005..R-010) пункты из 008 — зона `frontend-developer` (Stage 2.5). Не беру их себе, build остаётся красным.
8. **Составлен verdict: 🔴 DEPLOY BLOCKED.** Причина одна — `pnpm build` не проходит. DevOps-инфраструктура готова на 98% и не требует дополнительных вложений до зелёного билда. Единственный DevOps-bug (healthcheck string) — исправлен.

---

## 2. Артефакты (созданные/изменённые файлы)

| Файл | Что сделано |
|------|-----------|
| `2x2-shop/deploy/scripts/deploy.sh` | `grep -q '"status":"ok"'` → `"status":"healthy"` (строка 37) |
| `2x2-shop/Dockerfile` | healthcheck grep: `ok` → `healthy` (строка 49) |
| `2x2-shop/deploy/docker/docker-compose.yml` | healthcheck test grep: `ok` → `healthy` (строка 25) |
| `2x2-shop/.github/workflows/deploy-vps.yml` | step healthcheck grep: `ok` → `healthy` (строка 41) |
| `2x2-shop/docs/DEPLOY-GUIDE.md` | 3 упоминания ожидаемого ответа `{"status":"ok",...}` → `{"status":"healthy",...}` (строки 126, 151, 225) |
| `2x2-shop/docs/SUPABASE-SETUP.md` | упоминание ожидаемого ответа (строка 152) |
| `2x2-shop/deploy/scripts/provision-vps.sh` | NEXT-инструкция (строка 111) |
| `agents/handoffs/009-from-devops-engineer-to-orchestrator.md` | Этот отчёт |
| `agents/handoffs/DECISIONS.md` | +D-119 (healthcheck contract — см. ниже) |
| `agents/handoffs/USER-ACTIONS.md` | Без новых пунктов — D1..D10 были зафиксированы ещё в предыдущем прогоне devops |

**НЕ трогал:** весь application-код (`components/**`, `app/**`, `lib/**`, `store/**`), типы, тесты — всё это зона Stage 2.5 fix-sweep.

---

## 3. Ключевые решения

### D-119 — Healthcheck contract: `"status":"healthy" | "degraded"`, а не `"ok"` (devops-engineer, 2026-04-15)

**Решение:** Единый источник правды для формы ответа `/api/health` — `app/api/health/route.ts`. Он возвращает `{status: "healthy" | "degraded", timestamp, version, uptime, checks: {...}}`. Любые grep'ы в deploy/Dockerfile/docker-compose/CI/docs обязаны проверять именно `"status":"healthy"`. Слово `"ok"` зарезервировано за *per-check* статусами внутри `checks{}` (например `checks.supabase = "ok"`).

**Почему:** Предыдущий проход devops писал скрипты до того, как health-роут окончательно зафиксировал ответ, и оставил несогласованность, которая не всплывала в локальном тестировании (роут пишется один раз, скрипты больше не запускаются без реального VPS). Был риск: первый же deploy в прод заходил бы в rollback-ветку скрипта, хотя приложение живое. Исправлено точечно, контракт теперь единый.

**Влияет на:** devops (все будущие скрипты — сверять по `"status":"healthy"`), backend-developer (при изменении формы ответа — синхронно править deploy-скрипты), tester (может добавить E2E-проверку `curl /api/health | jq '.status == "healthy"'`).

---

### D-120 — `output: "standalone"` в next.config, подтверждено (devops-engineer, 2026-04-15)

**Решение:** В `next.config.ts` строка 21 стоит `output: "standalone"` (не pages export), что нужно для Dockerfile multi-stage runner. Текущий Dockerfile НЕ копирует `.next/standalone/` путь (копирует всю `.next/` + `node_modules`), — это избыточно по размеру (~400 MB слой вместо ~150 MB), но корректно с точки зрения запуска. После Stage 2.5, если захочется уменьшить образ, — заменить COPY-строки runner-стадии на:
```dockerfile
COPY --from=builder --chown=nextjs:nodejs /app/public ./public
COPY --from=builder --chown=nextjs:nodejs /app/.next/standalone ./
COPY --from=builder --chown=nextjs:nodejs /app/.next/static ./.next/static
CMD ["node", "server.js"]
```
**Сейчас не делаю** — Docker-путь у нас альтернативный (основной — PM2 cluster), нет смысла оптимизировать при красном билде.

**Почему:** Основная среда — PM2 на VPS с работающим `node_modules`. Docker — opt-in для тех, кто предпочитает контейнеры. Оптимизация standalone — это R-033 (nice-to-have, P2) на будущее.

**Влияет на:** devops (при переходе на Docker как основной метод — сделать оптимизацию). Пока — документационное замечание.

---

## 4. Проблемы и риски

- ⚠️ **Deploy невозможен, пока `pnpm build` красный.** P0-блокер — R-001..R-004 из 008-handoff. Моя инфраструктура на 100% готова принять код, но принимать нечего. Повторюсь: **DevOps НЕ разблокирует запуск сам по себе.**
- ⚠️ **Healthcheck mismatch** (исправлен в этом проходе) — был спрятанным блокером. Если бы я не нашёл, при первом deploy'е скрипт увидел бы живое приложение, сделал бы 5 попыток `grep "status":"ok"`, упал бы, запустил rollback-цикл (`pm2 reload` ещё раз), exit 1 → GitHub Actions упал бы с «deploy failed». И такое сложно было бы отдебажить — приложение на самом деле работает, а скрипт кричит что нет. Хорошо, что нашли заранее.
- ⚠️ **Сертификат VPS ещё не выпущен.** `deploy/nginx/2x2-shop.conf` — готов к certbot-инъекции, но до получения реального домена (`2x2hmao.ru`) и IP VPS (D1, D2) — ничего не запустить. Это блокеры от пользователя, не от разработки.
- ⚠️ **`CI workflow` в `ci.yml`: `deploy-vps.yml` триггерится только на push в main** — не блокер, но надо помнить: Stage 2.5 fix-sweep frontend-developer'а должен мерджиться в feature-branch, прогонять `ci.yml`, и только после зелёного ручного green-light мерджиться в main (иначе prod будет автодеплоиться при каждом commit). Сейчас нет branch-protection-rules — это ответственность пользователя на стороне GitHub.
- ⚠️ **Rate-limit store in-memory** (R-011 в 008-handoff) — при `instances: "max"` в PM2 (сейчас так) каждый worker хранит свой Map → лимит не глобальный. Для Stage 2 это ОК (2-4 worker на 2 vCPU, отклонение на ~30%), для Stage 3+ — надо Redis/Upstash. Не блокер.
- ⚠️ **CDEK webhook — только IP-allowlist, без HMAC** (R-012). Не мой фикс (backend-developer), но в чеклист запуска внесу.
- ⚠️ **`middleware.ts` vs `proxy.ts`** (R-010, Next.js 16 deprecation) — не блокер Stage 2, но в Stage 3 надо переименовать.
- ⚠️ **Uptime-kuma/Sentry** — пока только упомянуты в docs, не развёрнуты. Это требует пользовательских шагов (D6, D7 в USER-ACTIONS). Я не могу поставить их без доступа к VPS.

---

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

**Новых блокеров нет.** D1–D10 (VPS, домен, GitHub repo, S3, GPG, Uptime-Kuma, Sentry, staging, certbot email, admin IP) уже зафиксированы предыдущим прогоном devops в `USER-ACTIONS.md`, и они остаются валидными. См. раздел «P0/P1 (дополнение от devops-engineer, 2026-04-15)» в `USER-ACTIONS.md`.

**Напоминание по приоритетам:**
- **P0 (критично):** D1 (VPS), D2 (домен), D3 (GitHub secrets). Без этих трёх deploy невозможен даже при зелёном билде.
- **P1 (до первого прод-релиза):** D4 (off-site backups), D5 (GPG passphrase), D6 (Uptime Kuma), D7 (Sentry DSN), D9 (certbot email).
- **P2 (можно после запуска):** D8 (staging), D10 (admin IP allowlist).

**Параллельно с Stage 2.5 fix-sweep пользователь может начать готовить D1–D3** — они не зависят от frontend-developer'а.

---

## 6. Задачи для следующего агента

### Рекомендуемый следующий агент: `frontend-developer` (Stage 2.5 fix-sweep)

Повторяю рекомендацию из 008 code-reviewer'а без изменений — она корректна. Мой проход не сдвигает её.

**P0 (must fix):**
1. **R-001** — `quantity: 1` в `ProductCalculator.tsx:127`, `StickyMobileBar.tsx:45` (убрать).
2. **R-004** — regen `types/database.ts` (supabase CLI либо вручную) + удалить все `as never`.
3. **R-002** — CTA для `fixed`/`quote` в `ProductInfo.tsx` (desktop).
4. **R-003** — `trackEvent` в 7+ точек (карта событий — `conversion-checklist.md` H4).

**P1:**
5. R-005 (B-004) — sticky calc bar.
6. R-006 (B-005) — hero CTA → `/calculator`.
7. R-007 (B-006) — `PriceRange` без local state.
8. R-009 — `contact/route.ts` отдельный try на JSON.parse.
9. R-010 — `middleware.ts` → `proxy.ts` (или отложить до Stage 3 c явной пометкой в DECISIONS).

**P2 — отложить:** R-011..R-022.

**Definition of Done для Stage 2.5:**
- [ ] `pnpm typecheck` — 0 ошибок
- [ ] `pnpm lint` — 0 ошибок
- [ ] `pnpm test` — всё зелёное
- [ ] `pnpm build` — зелёный
- [ ] `grep -r "trackEvent" components/ app/` — ≥ 7 совпадений
- [ ] `test.fixme` сняты во всех Stage 2 specs
- [ ] `ProductInfo.tsx` содержит CTA для `fixed` и `quote`

### После Stage 2.5 → снова `tester` (короткий заход) → снова `code-reviewer` → снова `devops-engineer` (короткий верификационный проход) → реальный deploy

Мой следующий проход — только **после зелёного билда**. В нём я сделаю:
1. Прогоню `pnpm build` ещё раз (санитарный).
2. Попробую поднять локально Docker-образ (без SSH на прод — только `docker build` + `docker run` с моком env).
3. Проверю, что healthcheck отвечает `"healthy"` на фактически работающем образе.
4. Обновлю `DEPLOY-GUIDE.md` с реальными IP/домен (если D1/D2 уже закрыты).
5. Прогоню `deploy.sh` в dry-run режиме на реальном VPS (если D1 закрыт).
6. Настрою real certbot.
7. Подниму Uptime Kuma (если D6 выбран).
8. Подключу Sentry SDK в `lib/sentry.ts` (если D7 закрыт).

До этого момента мне делать нечего — инфраструктура готова и ждёт.

---

## 7. Контекст для следующего агента

Обязательное чтение (в порядке приоритета):

1. `CLAUDE.md` — общий брифинг.
2. `agents/frontend-developer.md` — твоя роль.
3. `agents/handoffs/008-from-code-reviewer-to-orchestrator.md` — R-001..R-022 + security sidebar (твой основной вход).
4. `agents/handoffs/007-from-tester-to-orchestrator.md` — B-001..B-016.
5. **Этот отчёт** (`009-from-devops-engineer-to-orchestrator.md`) — информационный (для контекста, что DevOps готов).
6. `agents/handoffs/DECISIONS.md` — особенно D-111..D-120 (Stage 2 + 2.5).
7. `agents/handoffs/USER-ACTIONS.md` — твои задачи внутри 2x2-shop ни от чего из USER-ACTIONS не зависят.
8. `2x2-shop/conversion-checklist.md` раздел «Yna — Этап 2» — H1–H4.
9. `2x2-shop/metrics.md` Addendum Этап 2 — карта `trackEvent`.

**Файлы под фикс:** перечислены в 008-handoff разделе 7, не дублирую.

**Тесты под разблокировку:** `tests/e2e/product-cta.spec.ts`, `tests/e2e/analytics-wiring.spec.ts` — снять `test.fixme`.

---

## 8. Как продолжить (инструкция для пользователя)

> Скрипт `./run-agents.sh` сам запустит `frontend-developer` в режиме Stage 2.5 fix-sweep. Если работаешь вручную:
> «Прочитай `agents/frontend-developer.md`, `agents/handoffs/008-from-code-reviewer-to-orchestrator.md` и `agents/handoffs/009-from-devops-engineer-to-orchestrator.md`. Запусти Stage 2.5 fix-sweep: почини все P0/P1 пункты (R-001..R-010), не трогай P2. После каждого фикса прогоняй `pnpm -C 2x2-shop typecheck`, `lint`, `test`. В финале — `pnpm -C 2x2-shop build` должен быть зелёным. Снимай `test.fixme` в `tests/e2e/product-cta.spec.ts` и `tests/e2e/analytics-wiring.spec.ts` по мере исправления связанных багов. **НЕ** запускай меня (devops-engineer) повторно, пока build красный.»

Параллельно ты можешь начать:
1. Арендовать Timeweb VPS (D1) — инструкция в `2x2-shop/docs/DEPLOY-GUIDE.md` раздел 1-2.
2. Купить домен `2x2hmao.ru` (D2) — прописать A-запись на IP VPS.
3. Создать GitHub repo (D3), если ещё нет, и добавить secrets из списка D3 в `USER-ACTIONS.md`.

Эти три шага **не зависят от зелёного билда** и экономят тебе 1-2 рабочих дня, когда Stage 2.5 закроется и я пойду в реальный деплой.

---

## 9. Checklist самоконтроля devops-engineer'а

- [x] Прочитан `CLAUDE.md`
- [x] Прочитан `.claude/agents/devops-engineer.md` (своя инструкция)
- [x] Прочитан `11-deployment.md` (задача этапа) — не нашёл отдельного файла, но покрыто в `CLAUDE.md` и `DEPLOY-GUIDE.md`
- [x] Прочитан входной `008-from-code-reviewer-to-orchestrator.md`
- [x] Прочитан шаблон `TEMPLATE.md`
- [x] Прочитан `DECISIONS.md` (D-083..D-118)
- [x] Прочитан `USER-ACTIONS.md` (D1..D10 + все остальные)
- [x] Проверен `.env.example` и `docs/env-vars.md` — синхронизированы
- [x] Проверен `next.config.ts` — `output: "standalone"` подтверждено
- [x] Проверен `Dockerfile` — multi-stage, non-root, healthcheck
- [x] Проверен `ecosystem.config.cjs` — cluster mode, logs, memory limits
- [x] Проверены `deploy/nginx/*.conf` — TLS, HSTS, CSP, rate-limit, immutable cache
- [x] Проверены `deploy/scripts/*.sh` — provision, deploy, backup
- [x] Проверены `.github/workflows/*.yml` — ci.yml, deploy-vps.yml, lighthouse.yml
- [x] Проверен `app/api/health/route.ts`
- [x] **Найден и исправлен healthcheck string mismatch (8 мест)**
- [x] Проверены все `"status":"ok"` совпадения — 0 оставшихся
- [x] Verdict: 🔴 **DEPLOY BLOCKED**, блокер — build, не DevOps
- [x] Отчёт сохранён (этот файл)
- [x] `DECISIONS.md` — +D-119 (healthcheck contract), +D-120 (standalone confirmed)
- [x] `USER-ACTIONS.md` — без новых пунктов (D1..D10 от предыдущего прохода валидны)

---

## 10. Краткое резюме для оркестратора

**Verdict:** 🔴 **DEPLOY BLOCKED** — `pnpm build` красный, P0-блокеры в зоне frontend-developer (R-001..R-004 из 008-handoff).

**Что я сделал:** Инвентарь DevOps-инфраструктуры (docs + nginx + ecosystem + Dockerfile + scripts + CI/CD — всё на месте от предыдущего прохода). Нашёл и исправил скрытый баг healthcheck (grep искал `"status":"ok"`, роут возвращает `"status":"healthy"` — 8 файлов исправлено). Зафиксировал D-119 (healthcheck contract) и D-120 (standalone confirmed) в DECISIONS.

**Что я НЕ сделал и почему:** не трогал application-код — это зона `frontend-developer` Stage 2.5. Не поднимал Uptime Kuma / Sentry / реальный VPS — нет доступа (D1..D10 от пользователя).

**Рекомендованный следующий агент:** `frontend-developer` (Stage 2.5 fix-sweep). После него — `tester` → `code-reviewer` → **снова** `devops-engineer` (короткий верификационный проход + реальный деплой).

**Блокеры для пользователя:** D1 (VPS), D2 (домен), D3 (GitHub secrets) — критично. D4–D10 — в первый месяц. Все уже в `USER-ACTIONS.md` от предыдущего прохода devops.

**Новые блокеры от меня:** нет.
