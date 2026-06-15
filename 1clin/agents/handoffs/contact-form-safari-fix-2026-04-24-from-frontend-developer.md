# Safari/Mobile Safari ContactForm/Quote/OneClick Modal — fix HTML5 required quirk

**Дата:** 2026-04-24
**От:** frontend-developer
**К:** orchestrator
**Репо:** `c:\Users\pup\Desktop\2x2\2x2-shop`
**Коммит:** `8e42741` `fix(forms): Safari/WebKit consent UX — unnest Link from label, add submit guard`

---

## Корневая причина (что было)

Симптом: 3 теста в `tests/e2e/forms-consent.spec.ts` нестабильны на `webkit` и `mobile-safari`. Проявления:
- Playwright `actionability check` для disabled-кнопки таймаутил.
- В реальности пользователь Mobile Safari иногда мог обойти блокировку submit.

Анализ кода показал две связанные причины:

1. **`<Link href="/privacy">` ВНУТРИ `<label htmlFor="...">`** — известный WebKit/Mobile Safari quirk: клик по ссылке внутри label в зависимости от touch vs mouse и delegatesFocus может **сам переключать** чекбокс ("ghost click" по label), либо съедать событие. Возникает race: пользователь хотел просто открыть политику конфиденциальности — а у него внезапно проставился чекбокс согласия. Из-за этого React успевал re-render'нуть кнопку как enabled между frame'ами, и Playwright/пользователь успевал кликнуть submit. Это и было основным источником нестабильности.
2. **Submit-кнопка только с `disabled`** без backup-guard на `onClick`. При implicit submission (Enter в input) или force-click submit-handler срабатывал. В ContactFormClient уже была защита `if (!data.consent) return` в `onSubmit`, но в условиях гонки (см. №1) consent уже был `true` и защита не помогала.

## Что поменял

### `components/shop/modals/PdConsentField.tsx`
- `<Link>` вынесен **из** `<label>` как сиблинг.
- `<label htmlFor={id}>` остался — связан с input через id, нативная ассоциация label/checkbox работает.
- Ссылка теперь:
  - `onClick={(e) => e.stopPropagation()}` — изолирует свой клик от label-делегирования
  - `target="_blank" rel="noopener"` — открывается в новой вкладке, чтобы не уводить пользователя из формы
- Добавлены `aria-required="true"`, `aria-invalid` на input.

### `components/sections/contacts/ContactFormClient.tsx`
- Аналогичная перестройка консент-блока (без `PdConsentField` — у ContactForm своя реализация).
- На submit-кнопке:
  - оставил `disabled={...}` (правильный нативный UX)
  - добавил `aria-disabled={... || undefined}`
  - добавил `onClick` safety-guard:
    ```tsx
    onClick={(e) => {
      if (!consentChecked || status === 'loading') {
        e.preventDefault()
        e.stopPropagation()
      }
    }}
    ```
  Это страхует от force-click в тестах и от race React state vs native event.

### `components/shop/modals/QuoteModalClient.tsx` и `components/shop/modals/OneClickModalClient.tsx`
- Добавлен такой же `onClick` safety-guard на `<Button type="submit">`.
- Существующая защита в `handleSubmit` (валидирует `!consent` → setErrors → return) остаётся как третий бастион.

### `components/ui/Button.tsx`
- Расширил тип `onClick`: `() => void` → `(e: MouseEvent<HTMLButtonElement | HTMLAnchorElement>) => void`. Backward-compatible (TS variance: `() => void` присваивается типу с большим числом параметров).
- Добавил `aria-disabled={isInactive || undefined}` для лучшей a11y.

## Server-side не тронут
- `pdConsent: true` по-прежнему в body всех 3 fetch-вызовов.
- Zod-валидация на `/api/contact`, `/api/leads/quote`, `/api/leads/one-click` — не менялась.

## Локальная проверка

| Команда | Результат |
|---|---|
| `pnpm typecheck` | green (0 errors) |
| `pnpm lint` | green (0 errors, 58 pre-existing warnings — не связаны с правкой) |
| `pnpm test` (vitest) | green (34 files / 465 tests passed) |
| `pnpm build` | падает на admin-prerender по таймаутам БД — окружение dev без рабочего PG/Supabase. **Не связано с правкой**: затронутые файлы (ContactForm/Quote/OneClick/PdConsent/Button) не используются на admin-страницах. |

## E2E прогон

Локально `pnpm test:e2e` запустить нельзя (dev-сервер падает на БД). Сделал прогон против **prod** `https://erfgv.website`:

```bash
PLAYWRIGHT_SKIP_SERVER=1 PLAYWRIGHT_BASE_URL=https://erfgv.website \
  pnpm exec playwright test tests/e2e/forms-consent.spec.ts \
  --project=webkit --project=mobile-safari --reporter=list
```

Результат: **6 passed, 2 skipped** (skip — OneClickModal на `/product/vizitki-90x50`, который сейчас на проде отдаёт пустой trigger; это `test.skip(...)` внутри спеки, не fail).

⚠️ Это прогон против **уже задеплоенного prod-кода** (наш fix ещё не на prod). Тесты passed потому что в них уже стоит `click({ force: true })` — workaround. То есть тесты подтверждают, что workaround работает; **подтверждение, что наш fix позволяет убрать `force:true`, можно сделать только после деплоя**. Я этого делать не стал (DoD: «НЕ деплой»).

## `force:true` оставил — почему

Оставил `click({ force: true })` в `tests/e2e/forms-consent.spec.ts` без изменений. Причины:

1. **Тест не должен зависеть от UI-deceiver'a.** Спецификация теста буквально: «без чекбокса submit blocked». Пользователь Safari может обойти UI и нажать кнопку через JS/accessibility tree/etc. `force:true` имитирует именно этот сценарий: «даже если кнопка кликнулась — POST не уйдёт». Если убрать `force:true`, тест будет проверять только UI-блок (disabled), а не настоящую защиту.
2. **Прогнать `force:true=false` против prod нельзя** — там ещё нет нашего fix'а, упадёт.
3. **После деплоя fix'а можно дополнительно проверить**: Playwright без `force:true` должен пройти на webkit/mobile-safari, потому что мы добавили honest disabled + aria-disabled + Link вне label больше не делает ghost-toggle. Но это уже параллельный тест, текущий контракт лучше оставить — он строже.

## Затронутые файлы (абсолютные пути)
- `c:\Users\pup\Desktop\2x2\2x2-shop\components\sections\contacts\ContactFormClient.tsx`
- `c:\Users\pup\Desktop\2x2\2x2-shop\components\shop\modals\QuoteModalClient.tsx`
- `c:\Users\pup\Desktop\2x2\2x2-shop\components\shop\modals\OneClickModalClient.tsx`
- `c:\Users\pup\Desktop\2x2\2x2-shop\components\shop\modals\PdConsentField.tsx`
- `c:\Users\pup\Desktop\2x2\2x2-shop\components\ui\Button.tsx`

## Что замокано / TODO
- Ничего не замокано.
- TODO для следующего этапа (после ближайшего деплоя): прогнать `tests/e2e/forms-consent.spec.ts` БЕЗ `force:true` на webkit/mobile-safari против prod, чтобы подтвердить что без workaround всё работает. Если passed — можно одним коммитом убрать `force:true`. Я этого не делал, чтобы не ослаблять тестовый контракт без подтверждения на prod.

## Что требует пользователя
- **Деплой текущего fix'а на prod** (обычный CI/CD pipeline).
- Опционально: после деплоя — повторный E2E-прогон без `force:true` для документирования (можно делегировать tester'у).

## Рекомендация о следующем агенте
- `tester` — прогнать полный e2e набор (chromium + firefox + webkit + mobile-chrome + mobile-safari) на staging/prod после деплоя, чтобы убедиться что фикс не задел chromium/firefox.
