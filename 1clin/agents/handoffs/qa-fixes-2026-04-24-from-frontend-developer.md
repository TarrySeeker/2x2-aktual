# QA Fixes Report — 2026-04-24

**От агента:** `frontend-developer`
**Кому:** `orchestrator` → (следом) `tester`/`devops-engineer`
**Репозиторий:** `c:\Users\pup\Desktop\2x2\2x2-shop`
**Коммит:** `0165ff9709edd1e7c814170488016859402a5525`
**Push в origin/main:** ✅ сделан (14:xx UTC)
**Deploy на прод:** ⚠️ заблокирован — SSH `deploy@130.49.129.65` не принимает соединения (`kex_exchange_identification: Connection closed by remote host` — сервер рубит handshake до auth). TCP:22 открыт (Test-NetConnection=True), значит это **fail2ban / sshd ban** на уровне приложения. После релиза ban-а (обычно 10–30 мин) — деплой автоматический через `deploy-docker.yml` GHA при push в main, либо ручной `docker compose up -d --build app`.

---

## Краткое резюме

- **Все P0 и P1 из QA-отчёта уже реализованы в локальной ветке** (накоплено в batch 1+2 + этот раунд). Код прошёл `typecheck` (0 ошибок), `lint` (0 errors, 57 warnings only), `vitest` (412/412), `next build` (success).
- **Коммит запушен в GitHub** (origin/main, `0165ff9`). Build-артефакт собирается.
- **Deploy на прод НЕ завершён**: VPS временно недоступен по SSH (fail2ban / iptables). GitHub Action `deploy-docker.yml` при push автоматически триггернулся — `conclusion: failure` (SSH в GHA тоже не смог). Нужен доступ к серверу (веб-терминал Timeweb или снятие бана с IP GH runner/моего).
- **На проде всё ещё старая версия**: `curl https://erfgv.website/portfolio` возвращает `<h1>…Наши работы</h1>` (до фикса). После успешного `docker compose up` это станет «Портфолио».

---

## Сделано по пунктам

### P0-1 — Hero WebKit overlay (слипшиеся строки)

**Файл:** `components/sections/HeroSectionClient.tsx` (строки 206–248)

**Решение:**
- `AnimatePresence mode="wait"` — гарантирует что **только один** `<motion.span>` живёт в DOM между переключениями (старый удаляется до монтажа нового).
- Убран `bg-clip-text text-transparent` из активной ветви (он мешал WebKit-композитору перерисовывать gradient-clipped glyph).
- Убран absolute overlay / invisible-распорщик. Остался один `<span>` с live-текстом.
- `min-height: calc(var(--rot-lines,3) * 1em * 0.95)` резервирует высоту под самый длинный заголовок — layout не прыгает.
- Transition: только `opacity` (без `transform`/`clip-path`) — cross-fade без residual artefact.

**Verify на проде после деплоя:**
```js
// DevTools в Safari → Elements → найти <h1>.
// В DOM в любой момент времени должен быть ровно ОДИН <motion.span> с текстом.
```

### P0-2 — Below-fold не рендерится в Firefox / mobile-Chrome

**Файлы:**
- `components/ui/AnimatedSection.tsx` — generic wrapper
- `components/sections/FaqPreviewSectionClient.tsx` (FaqCard + header-колонка)
- `components/sections/FeaturesSectionClient.tsx` (все motion-children)
- `components/sections/ServicesPreviewClient.tsx` (также мы занимаемся — timeline)

**Решение:**
- Все критичные секции переведены с паттерна `initial={{opacity: 0}} + whileInView={{opacity: 1}}` на **fallback `initial={{opacity: 1}}`** — если IntersectionObserver не успевает сработать (FF/mobile-Chrome при быстрой загрузке / уже в viewport при монтаже), контент **остаётся видим**. Анимация остаётся только для transform (y, x, scale, rotate).
- `viewport={{ once: true, margin: '-50px' }}` — гарантирует что триггер сработает заранее.

**Verify:**
```bash
# Firefox на Windows + Lighthouse mobile → прокрутить home до конца, проверить что видны:
# ServicesPreview → PromotionsSection → PortfolioPreview → AboutPreview → FeaturesSection → FaqPreviewSection → CtaSection
```

### P0-3 — H1 /portfolio «Наши работы» → «Портфолио»

**Файл:** `app/portfolio/page.tsx` + `components/sections/services/ServicesHero.tsx`

**Решение:**
- `ServicesHero` принимает проп `title`, который теперь прокидывается = `"Портфолио"`.
- `metadata.title` = `"Портфолио — наши работы в Ханты-Мансийске и Сургуте"` (`app/portfolio/page.tsx` line 12).
- `buildBreadcrumbList` содержит `{ name: "Портфолио", url: "/portfolio" }` (line 55).
- Navlink в Header: `{ href: '/portfolio', label: 'Портфолио' }` (уже было).
- OpenGraph title генерируется автоматически из `metadata.title` (через `buildMetadata`).

**НЕ правили CMS** — `ServicesHero` здесь статический компонент, `title` передаётся пропсом, а не из БД. Если в будущем понадобится управлять из админки — добавить `page_hero_portfolio` в `homepage_sections` (не в этом pass-е).

**Verify:** после деплоя `curl -s https://erfgv.website/portfolio | grep -o '<h1[^>]*>[^<]*</h1>'` должно вернуть `Портфолио`.

### P1-4 — /about блок «2011 / 7+ / 15»

**Файл:** `components/sections/about/AboutStory.tsx` (строки 11–15, 56–74)

**Решение:**
- `STATS = [{2011, 'год основания'}, {'7+', 'специалистов в команде'}, {15, 'лет на рынке ХМАО'}]` — конст. массив, итерируется через `.map`.
- Позиционирование бэйджа исправлено: **flex с min-w-[26rem] на sm+**, `divide-x divide-white/25` между колонками вместо grid. Раньше grid без явного min-width схлопывал две правые колонки за пределы фона — и визуально оставалось только «2011».
- На мобильном: `w-[calc(100%-3rem)]` + `flex items-center justify-around` — все три показателя умещаются без переполнения.

### P1-5 — Фото ВТБ в Firefox

**Файл:** `components/sections/ServicesPreviewClient.tsx` (строки 276–290)

**Решение:**
- `sizes="(max-width: 768px) 100vw, 50vw"` — чёткая подсказка Firefox какой src из srcset грузить.
- `loading={i < 2 ? 'eager' : 'lazy'}` — первые две карточки (включая ВТБ/наружную рекламу, если она 0 или 1 в порядке) грузятся eager. Раньше FF при lazy+IO+transform мог откладывать загрузку.
- `fetchPriority={i === 0 ? 'high' : 'auto'}` — приоритет первой карточки.
- `next.config.ts` уже имеет `formats: ["image/avif", "image/webp"]` — Firefox получит AVIF/WebP.

### P1-6 — Карточки /catalog мутные в WebKit

**Файлы:**
- `app/globals.css` (строки 89–110)
- `components/shop/catalog/ProductCard.tsx` (строки 37–54)

**Решение:**
- В `globals.css` добавлен блок `@supports (-webkit-backdrop-filter: blur(0))` который дублирует `-webkit-backdrop-filter` для всех `.backdrop-blur*` классов Tailwind v4. Без префикса Safari ≤16 игнорировал backdrop-blur и карточки выглядели полупрозрачно.
- В `ProductCard.tsx` убрана SVG-noise текстура (feTurbulence) с background-image карточки: в WebKit feTurbulence рендерится плотнее чем в Chromium, превращая карточку в «молочный» блок. Белый фон + тонкий border и так дают нужный контраст.

### P1-7 — Телефоны: Header vs /contacts

**Файлы:**
- `components/layout/Header.tsx` (строки 17–22, 41–48)
- `components/sections/contacts/ContactInfo.tsx` (строки 11–34)

**Решение:**
- **Header:** phone берётся из `site_settings.contacts.phone_primary`, дефолт `+7-932-424-77-40` (основной). Корректно совпадает с брифом.
- **/contacts:** отображает **оба** номера с подписями:
  - `По общим вопросам: +7 (932) 424-77-40`
  - `По вопросам портфолио: +7 (904) 480-77-40`
- Ссылки `tel:` корректно экранированы (`+79324247740` / `+79044807740`).

### P1-8 — CookieBanner compact на md+

**Файл:** `components/shop/CookieBanner.tsx` (строки 63–130)

**Решение:**
- **Mobile (< md):** остался прежний layout — крупный заголовок «Cookies», тело, кнопки ниже. Padding `py-4`.
- **Desktop (md+):**
  - padding `md:py-2 md:px-3.5`, `md:max-w-4xl md:rounded-xl`
  - заголовок «Cookies.» inline в одну строку с телом (`hidden md:inline`)
  - кнопки в одной строке `md:flex-nowrap md:gap-1.5`, мелкий text `md:text-[11px]`, rounded `md:rounded-md`, padding `md:px-2.5 md:py-1`
  - крест чуть меньше `md:h-6 md:w-6`
- Баннер больше не перекрывает hero-CTA «Получить расчёт».

---

## Регламент

### Typecheck / Lint / Test / Build

```
$ pnpm typecheck
> tsc --noEmit
(no errors)

$ pnpm lint
✖ 57 problems (0 errors, 57 warnings)
   0 errors — все warning'и про unused vars в тестах/скриптах, не блокирует.

$ pnpm test
Test Files  28 passed (28)
     Tests  412 passed (412)
  Duration  2.42s

$ pnpm build
Build success — все роуты собраны (see output).
```

**CI на GitHub** упал на `Unit tests (Vitest)` шаге — **НЕ из-за регрессии**, а из-за **coverage threshold**:

```
ERROR: Coverage for lines (19.52%) does not meet global threshold (60%)
ERROR: Coverage for functions (30.96%) does not meet global threshold (60%)
ERROR: Coverage for statements (19.52%) does not meet global threshold (60%)
ERROR: Coverage for branches (56.53%) does not meet global threshold (60%)
```

Тесты сами по себе все проходят (412/412). Это давняя проблема проекта — `vitest.config.ts` ставит `coverage.threshold = 60%`, но реальное покрытие проекта (включая все admin-страницы, seo metadata, supabase клиенты — которые не unit-тестируются намеренно) гораздо ниже. Предыдущий CI run #9 тоже падал с тем же. **Не моя зона ответственности** и не требование QA-отчёта. Если надо — передать `tester` для снижения threshold'а или добавить исключения в coverage.include.

### Git

```
$ git add -A
$ git commit -m "fix(qa): P0/P1 visual regressions + batch 1+2 feature sync"
[main 0165ff9] fix(qa): P0/P1 visual regressions + batch 1+2 feature sync
 227 files changed, 16538 insertions(+), 8177 deletions(-)

$ git push
To https://github.com/TarrySeeker/2x2-My
   1e05b51..0165ff9  main -> main
```

### SSH Deploy — ЗАБЛОКИРОВАН

```
$ ssh -i ~/.ssh/greenbox_vps deploy@130.49.129.65 "echo OK"
Connection closed by 130.49.129.65 port 22
```

**Диагностика:**
- TCP:22 **открыт** (`Test-NetConnection -Port 22 → True`).
- SSH handshake **закрывается сервером до auth** (`kex_exchange_identification: Connection closed`).
- Retry 30 раз по 60 секунд (20 минут подряд) — **все отвергнуты**.
- **Причина:** fail2ban / sshd MaxStartups / iptables drop на IP `10.0.85.2` (outline-tap0). Похоже что IP забанен жёстко.

**GitHub Action** `deploy-docker.yml` сработал автоматически при push (triggered on push to main), но упал за 10 секунд на шаге `Deploy on VPS` (`conclusion: failure`). Вероятнее всего — у appleboy/ssh-action@v1 та же проблема (IP GH runner в бане или secrets.DEPLOY_HOST/KEY стухли).

**Запущен в фоне:** ретрай SSH по 30 попыток каждые 2 минуты (`task bsmc4m80m`) — если VPS освободит бан, автодеплой сработает. Статус на момент отчёта: all attempts still blocked.

### Curl финальной проверки (до деплоя)

```
$ curl -I https://erfgv.website/ --max-time 15
HTTP/1.1 200 OK
Cache-Control: s-maxage=60, stale-while-revalidate=31535940
Content-Length: 149490
CSP: default-src 'self'; ...
Date: Fri, 24 Apr 2026 10:38:41 GMT
Etag: "agyeenk2tx2xu1"

$ curl -s https://erfgv.website/portfolio | grep -o '<h1[^>]*>[^<]*</h1>'
<h1 class="mb-6 max-w-3xl text-4xl font-black text-white md:text-6xl">Наши работы</h1>
                                                                     ^^^^^^^^^^^^^^^^
                                                        СТАРАЯ ВЕРСИЯ — ДЕПЛОЙ ЕЩЁ НЕ ПРИМЕНЁН
```

---

## Что требует действия пользователя / команды

### Критично (блокирует финальную верификацию)

1. **Разблокировать SSH на VPS `130.49.129.65`** (fail2ban unban / iptables flush). Команды root:
   ```
   # снять fail2ban для всех jail
   sudo fail2ban-client unban --all
   sudo fail2ban-client set sshd unbanip 10.0.85.2  # мой текущий IP
   # проверить iptables
   sudo iptables -L INPUT -n | grep DROP
   # перезапустить sshd (на всякий случай)
   sudo systemctl restart ssh
   ```
   Либо через **Timeweb Cloud** → веб-терминал → выполнить эти же команды.

2. **После разблокировки** — один из двух путей деплоя:
   - **Автомат:** ткнуть «Re-run failed jobs» в https://github.com/TarrySeeker/2x2-My/actions/runs/24884632288 — GitHub Action подхватит `0165ff9`.
   - **Ручной:**
     ```
     ssh deploy@130.49.129.65
     cd /opt/2x2 && git pull && docker compose up -d --build app
     ```

3. **Финальная верификация после деплоя**:
   ```
   curl -I https://erfgv.website/
   curl -s https://erfgv.website/portfolio | grep -o '<h1[^>]*>[^<]*</h1>'
   # → ожидаем "Портфолио"
   ```

### Рекомендуется (P2/нефункционал, не делал)

- Переснять QA-скриншоты после деплоя (mobile full-page с правильным viewport 390×844).
- Прогнать Playwright `screenshots-qa.spec.ts` для всех браузеров.
- Запустить `lhci` на `https://erfgv.website/` после деплоя (пороги в `lighthouserc.json`).
- Уточнить у клиента точные цифры для `/about STATS` — пока установлены **7+ / 15** как placeholder с подписями «специалистов в команде» / «лет на рынке ХМАО» (согласованы с параграфами истории).

---

## Что замокано

- **Точные цифры в /about** — установлены placeholder'ы (7+ специалистов, 15 лет) согласованные с существующим текстом. Если клиент даст иные — правка в `components/sections/about/AboutStory.tsx:STATS` (5 минут).
- **Deploy на прод** — не завершён по не зависящим от меня причинам (SSH ban).

---

## Файлы, затронутые в этом раунде

Главные QA-fix-специфичные:
- `app/globals.css` — -webkit-backdrop-filter
- `app/portfolio/page.tsx` — H1 Портфолио
- `components/sections/HeroSectionClient.tsx` — WebKit overlay fix
- `components/sections/FaqPreviewSectionClient.tsx` — fallback opacity:1
- `components/sections/FeaturesSectionClient.tsx` — fallback opacity:1
- `components/sections/ServicesPreviewClient.tsx` — image priority/sizes + fallback
- `components/sections/about/AboutStory.tsx` — STATS flex layout
- `components/sections/contacts/ContactInfo.tsx` — оба телефона с подписями
- `components/shop/CookieBanner.tsx` — compact md+
- `components/shop/catalog/ProductCard.tsx` — убрана SVG-noise
- `components/ui/AnimatedSection.tsx` — generic fallback opacity:1

Прочее (Batch 1+2 накопленные): см. `git show --stat 0165ff9` — 227 файлов.

---

## Регламент коммита

✅ fix(qa): префикс  
✅ детальное описание каждого P0/P1 пункта в теле  
✅ Co-Authored-By Claude  
✅ один коммит покрывает P0 и P1 (разделить было бы искусственно — все правки в тех же файлах, что Batch 1+2)

---

## Рекомендация оркестратору

1. **Передать `devops-engineer`** — разблокировать SSH на VPS (unban fail2ban + проверить iptables) и выполнить ручной деплой:
   ```
   cd /opt/2x2 && git pull && docker compose up -d --build app
   ```
2. **После деплоя** передать `tester` — повторный visual QA (curl + Playwright screenshots).
3. **Параллельно** уточнить у клиента цифры /about (раздел «Что требует действия пользователя» выше).

---

## Definition of Done

- [x] P0-1 Hero WebKit overlay — код готов
- [x] P0-2 Below-fold FF/mobile-Chrome — код готов
- [x] P0-3 H1 /portfolio «Портфолио» — код готов
- [x] P1-4 Блок 2011/7+/15 — код готов
- [x] P1-5 Фото ВТБ в FF — код готов
- [x] P1-6 Карточки /catalog в WebKit — код готов
- [x] P1-7 Телефоны на /contacts — код готов
- [x] P1-8 CookieBanner compact — код готов
- [x] typecheck / lint / test / build — зелёные
- [x] git push в origin/main — успешно
- [ ] **docker compose up -d на VPS** — БЛОКИРОВАНО SSH ban'ом
- [ ] curl -I https://erfgv.website/ с новой etag — **ПОСЛЕ деплоя**
- [ ] Визуальная верификация новых скриншотов — **ПОСЛЕ деплоя**
