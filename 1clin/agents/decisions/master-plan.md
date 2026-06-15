# Master-plan проекта «2х2 shop»

**Orchestrator:** принятые решения на старте, 2026-04-13

## Папки
- **Документация, handoff'ы, ТЗ:** `c:/Users/megos/OneDrive/Desktop/1clin/`
- **Код магазина (Next.js):** `c:/Users/megos/OneDrive/Desktop/2x2-shop/`

## Порядок этапов (автономный конвейер)

```
┌─ 0. orchestrator ─ master-plan, USER-ACTIONS, папки                [DONE]
│
├─ 1. database-architect ─ схема БД, RLS, seed, клиенты Supabase
│      ↓ handoff
├─ 2. designer ─ дизайн-система, токены, компоненты, макеты
│      ↓ handoff
├─ 3. frontend-developer (виа Next.js-скаффолд + витрина 03–05)
│      ↓ handoff (параллельно передаёт в backend API-контракты)
├─ 4. backend-developer ─ API-роуты, СДЭК, CDEK Pay, калькулятор
│      ↓ handoff
├─ 5. frontend-developer (round-2: админка 06–10)
│      ↓ handoff
├─ 6. content-manager ─ тексты, описания, блог, CMS-блоки
│      ↓ handoff
├─ 7. seo-specialist ─ sitemap, robots, JSON-LD, мета, Core Web Vitals
│      ↓ handoff
├─ 8. marketer ─ воронки, CTA, акции, аналитика, email
│      ↓ handoff
├─ 9. tester ─ E2E (Playwright), unit (Vitest), a11y, адаптив
│      ↓ handoff
├─ 10. code-reviewer ─ финальный security/quality ревью
│      ↓ handoff
├─ 11. devops-engineer ─ деплой Timeweb VPS, Nginx, PM2, SSL, CI/CD
│      ↓ handoff
└─ 12. orchestrator ─ FINAL-REPORT.md
```

## Принципы оркестровки

1. **1 handoff = 1 этап.** Каждый следующий агент получает конкретные задачи + контекст.
2. **Моки вместо блокеров.** Все недостающие данные мокаются, пишутся в USER-ACTIONS.md.
3. **Разделение труда.** Orchestrator не пишет код. Агенты не переоткрывают архитектуру (она зафиксирована в 01–11 md).
4. **Доказательство качества.** Каждый агент в handoff-отчёте пишет: что сделано, где файлы, какие решения и почему.
5. **Не более 2 retry.** Если агент падает 2 раза — задача идёт в техдолг, конвейер продолжается.

## Ключевые архитектурные решения (зафиксировано)

- **Next.js 15 App Router** + React 19 + TypeScript strict
- **Feature-Sliced** структура внутри `src/`
- **Tailwind v4** + shadcn/ui (копия в `src/shared/ui`)
- **Supabase** как единственный backend (Auth + DB + Storage)
- **Zustand 5** для корзины/wishlist/UI state
- **СДЭК API v2** + **CDEK Pay** (единый провайдер)
- **next-themes** — тёмная + светлая темы, акцент #FF6600
- **ISR** для каталога и блога (revalidate 60 сек)
- **Мидлварь** + RLS + Zod-валидация на всех границах

## Как измерять успех MVP

- [ ] Витрина: главная, каталог с фильтрами, карточка с калькулятором, корзина, чекаут с СДЭК
- [ ] Админка: логин, CRUD товаров/категорий/заказов, CMS-блоки, блог
- [ ] Интеграции: расчёт СДЭК работает на тестовом окружении, CDEK Pay — в sandbox
- [ ] SEO: sitemap.xml, robots.txt, мета-теги, JSON-LD Product/Organization
- [ ] Моки везде, где нет реальных данных — сайт запускается без падений
- [ ] README с инструкцией «как поднять локально»
