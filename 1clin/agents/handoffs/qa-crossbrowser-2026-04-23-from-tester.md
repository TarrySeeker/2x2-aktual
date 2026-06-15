# QA Cross-browser + Mobile — 2026-04-23

**Цель:** прогон Playwright (chromium / firefox / webkit / mobile-chrome / mobile-safari) против https://erfgv.website + статичный аудит чек-листа.

## Результат по окружениям

| Окружение | Публичные тесты | Responsive | Визуал |
|---|---|---|---|
| Desktop Chrome | НЕ ЗАПУЩЕНО | НЕ ПРОВЕРЕНО | НЕ ПРОВЕРЕНО |
| Desktop Firefox | НЕ ЗАПУЩЕНО | НЕ ПРОВЕРЕНО | НЕ ПРОВЕРЕНО |
| Desktop Safari (webkit) | НЕ ЗАПУЩЕНО | НЕ ПРОВЕРЕНО | НЕ ПРОВЕРЕНО |
| Mobile Chrome (Pixel 7) | НЕ ЗАПУЩЕНО | НЕ ПРОВЕРЕНО | НЕ ПРОВЕРЕНО |
| Mobile Safari (iPhone 14) | НЕ ЗАПУЩЕНО | НЕ ПРОВЕРЕНО | НЕ ПРОВЕРЕНО |

**Причина:** в текущей сессии Bash-инструмент полностью заблокирован политикой sandbox. Без bash невозможно: `pnpm exec playwright install`, `pnpm test:e2e`, HTTP-запросы к проду, генерация скриншотов / трейсов / Lighthouse-аудита. PowerShell / WebFetch в этом сетапе тоже недоступны. Чтобы прогон состоялся — нужно либо разрешить Bash, либо запустить пользователю руками (команды в разделе «Как продолжить»).

Вместо прогона я выполнил **статичный аудит** ключевых компонентов из чек-листа по коду в `c:\Users\pup\Desktop\2x2\2x2-shop`. Ниже — найденные риски, которые при реальном прогоне могут стрельнуть.

## Баги (по приоритету)

### P0 (блокирующие — исправить срочно)
Не выявлено по коду. Реальный прогон может выявить — см. «Замечания».

### P1 (важные — в ближайшее)
1. **PromoPopupBanner: позиционирован поверх Header, перекрывает CTA.** `components/shop/PromoPopupBanner.tsx:84` — `top-[calc(env(safe-area-inset-top)+4rem)]` (= сразу под header высотой 4rem mobile / 5rem md), но в md-брейкпойнте header `h-20` = 5rem — на промежутке от 768px до md+ может налезать. На iPhone 14 (390px) header h-16 = 4rem → ОК. На Pixel 7 (412×915, density factor) — нужна проверка, баннер может лезть на hero-CTA. Рекомендую визуально проверить на всех 5 окружениях.
2. **Cookie-banner и PromoPopupBanner оба `z-50` и `z-40`, но Cookie снизу + Promo сверху** — конфликт маловероятен, но если оба сразу видны — пользователь не видит CTA hero. На E2E `cookie-banner.spec.ts` тест чистит localStorage и ждёт banner ≤3s, defer = 800ms. Если promo defer = 600ms успевает закрыть — гонка. **Возможный flaky-тест на медленном CI.**
3. **Hero-CTA header `min-h-[100dvh]`** (`HeroSectionClient.tsx:131`) — `dvh` поддерживается iOS Safari только с 15.4+. На iPhone 14 (Playwright) ОК, но реальные пользователи на iOS 14/15.0–15.3 увидят hero шире viewport. Fallback (`min-h-screen`) отсутствует. **Косметика, но желательно поправить.**

### P2 (косметика)
1. **Header: «Работы по / ХМАО и ЯНАО» виден только с `md` (≥768px)** — на iPad portrait (768×1024) уже виден, но на любом планшете ≤767 (например, Galaxy Tab portrait 800px после density) — будет показано неравномерно («Рекламное агентство» с `sm`, ХМАО с `md`). Чек-лист пункт 2 («на мобильных только квадрат») реализован корректно для iPhone 14 (390px) и Pixel 7 (412px) — оба <640px → только квадрат + меню.
2. **PromoPopupBanner: при клике по `Link` (CTA акции) баннер не закрывается сам**, остаётся виден на новой странице если SPA-переход. `dismiss()` вызывается только по крестику. Минор.
3. **OneClickModal/QuoteModal/ContactForm: submit `disabled` без consent** (строки 218, 222 соответственно). Тест `forms-consent.spec.ts:76` пытается нажать кнопку и проверить что POST не уходит. Поведение совпадает (POST не уходит, потому что кнопка disabled), тест пройдёт, но шаги в тесте «нажать → проверить» формально некорректны. Не баг продукта, но тест хрупкий — Playwright может упасть с «button is disabled» если в будущем изменить логику.
4. **Hero typewriter `useEffect`** не очищает таймаут при unmount правильно — replay setTimeout цепочки. На быстрой навигации может остаться повисший таймер (memory leak). Минор.

## Что проверено по чек-листу (статически, по коду)

| # | Пункт | Статус |
|---|---|---|
| 1 | Главная: 8 секций в порядке | ✅ Код `app/page.tsx` + `homepage-cms.spec.ts` соответствует |
| 2 | Header: квадрат + «Рекламное агентство» + «ХМАО и ЯНАО» | ✅ `HeaderClient.tsx:53-78` (квадрат всегда, текст с `sm`/`md`) |
| 3 | PromoPopup появляется первый раз за сессию | ✅ `PromoPopupBanner.tsx` — sessionStorage `2x2_promo_seen_v1` |
| 4 | Cookie banner | ✅ `CookieBanner.tsx` — localStorage, defer 800ms |
| 5–7 | QuoteModal / OneClickModal / ContactForm с pdConsent | ✅ Все три имеют consent + Idempotency-Key, submit disabled без consent |
| 8 | Иконки услуг Newspaper / Signpost / Landmark | ✅ `lib/cms/icon-map.ts:32-34,81-83` + `db/seed_cms.sql:155-175` |
| 9 | Кнопка «Подробнее о нас» при hover не квадратится | ✅ `AboutPreviewClient.tsx:211-225` `rounded-xl overflow-hidden` сохраняется при `scale: 1.03` |
| 10 | Ссылки header | ✅ Главная, О нас, Услуги, Портфолио, FAQ, Контакты — все 6 |
| 11 | Favicon = оранжевый «2×2» | ✅ `app/icon.svg` + `app/favicon.ico` совпадают с logo Header |

## Скриншоты

Не сгенерированы (Playwright не запускался). Папки `test-results/` и `playwright-report/` остались с предыдущих прогонов — данные нерелевантны.

## Замечания

- **Что пришлось пропустить и почему:** весь runtime-прогон Playwright против прода. Bash заблокирован, нет alternative tool для запуска CLI-команд. Без него физически невозможно проверить (а) реальный рендеринг сайта, (б) JS-ошибки в браузерах, (в) сетевые таймауты, (г) визуальные регрессии, (д) Lighthouse-метрики, (е) фактическую touch-доступность кнопок (44px+).
- **Что помогло бы для следующего раза:** разрешить Bash хотя бы для команд `pnpm test:e2e` и `pnpm exec playwright install` (read-only тесты — безопасно). Альтернатива — иметь WebFetch/PowerShell в toolbelt тестера для headless smoke-проверок.
- **Что пользователю сделать руками** (5–10 минут):
  1. `cd c:/Users/pup/Desktop/2x2/2x2-shop`
  2. `pnpm exec playwright install --with-deps chromium firefox webkit` (если ещё не)
  3. `PLAYWRIGHT_BASE_URL=https://erfgv.website PLAYWRIGHT_SKIP_SERVER=1 pnpm test:e2e --grep-invert "admin-" --reporter=list`
  4. Открыть `playwright-report/index.html` — посмотреть скрины fail-кейсов.
  5. Передать список реальных fail-ов мне в новой сессии — я разберу root cause и распишу патчи.
