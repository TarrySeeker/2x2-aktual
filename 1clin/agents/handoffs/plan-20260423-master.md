# Master Plan 2026-04-23 — клиентские правки + CMS + security

**Статус:** Этап 0 в работе, остальные ждут запуска
**Срок:** 7–8 календарных дней при распараллеливании
**Триггер:** клиент дал пакет правок, требует «всё через админку»

---

## Решения клиента (зафиксировано)

### Правки на витрине
1. `AboutPreview` — убрать слайдер (4 ротирующиеся карточки), оставить ОДНУ статичную «Мы вас понимаем»
2. Промо-попап сверху при первом открытии сайта (1 раз за визит, localStorage), редактируется в админке
3. Блок «3 главные работы портфолио» после Hero, выбор главных в админке
4. Удалить `TestimonialsSection` (отзывы)
5. Новый порядок главной:
   - Hero
   - Услуги (с кнопкой «Заказать» под каждой + мини-блок «Также мы занимаемся» внутри)
   - Акции
   - Наши работы (3 featured)
   - О компании (с «Мы вас понимаем» + 17 городов + блок «Команда»)
   - Почему выбирают нас
   - Частые вопросы
   - CTA (без волны)
6. Кнопка «Заказать» под каждой услугой → открывает QuoteModal (форма обратной связи)
7. «Ваш комментарий» → «Опишите вашу задачу» — везде
8. Stats: 1 город Ханты-Мансийск → 17 городов, ХМАО + ЯНАО
9. **Удалить корзину** полностью (Header, /cart, /checkout, store), удалить старые orders из БД (dev-данные)
10. Вместо корзины в Header — кнопка соцсетей (ВК, Telegram, Дзен)
11. Блок «Наша команда» в `/about` — Фото / Имя / Должность, произвольное количество, через админку
12. ⏸ Категория «Фасады» / текст «фасады, МАФы и прочее» → отложено
13. CTA: убрать SVG-волну (без анимации)

### CMS архитектура
- **Гибридная JSONB-схема**: каждая секция = ключ в `homepage_sections`, JSONB content по фиксированному Zod-шаблону
- Server-component читает `getSection(key)` → передаёт в клиентский рендер; кеш 60 сек, инвалидация на сохранении
- **Все тексты** редактируются (заголовки, подзаголовки, параграфы, иконки, ссылки)
- SEO: автогенерация + ручное переопределение для любой страницы
- Контакты (телефон, email, адрес, часы работы): `site_settings` редактируется через `/admin/content/settings`
- Роли: **только владелец** (1 пользователь, role=owner). Архитектура ролей в БД остаётся как задел, но `content` и `manager` сейчас не используются
- Многоязычность: только русский, без задела на будущее

---

## Этап 0 — Экстренные фиксы (~0.5 дня) — В РАБОТЕ
**Агент:** devops-engineer
- Сменить пароль `admin/admin123` на проде через psql
- cron pg_dump + ротация (14 дней)
- mc mirror для MinIO бэкапа
- кавычки в .env (CDEK_FROM_ADDRESS)

**Не входит:** offsite-бэкапы (P1, нужно решение пользователя), fail2ban, kernel update, MinIO root rotate.

---

## Этап 1 — БД (1.5 дня) — БЛОКИРУЕТ остальное
**Агент:** database-architect
**Файл:** `db/migrations/006_cms_and_security.sql`

### Новые таблицы
- `homepage_sections` — `key TEXT PK, content JSONB, updated_at, updated_by`
- `site_settings` — `key TEXT PK, value JSONB, updated_at, updated_by`
- `team_members` — `id, name, role, photo_url, bio NULLABLE, sort_order, is_active`
- `promotions` — `id, title, body, image_url, link, valid_from, valid_to, is_active, sort_order, show_as_popup BOOL`

### Изменения существующих таблиц
- `portfolio_works` — добавить `is_featured BOOLEAN DEFAULT false`, `featured_order INT NULL`
- `orders` — `idempotency_key TEXT UNIQUE`, `pd_consent_at TIMESTAMPTZ`, `pd_consent_version TEXT`, `pd_consent_ip INET`
- `leads` (если есть отдельно), `contact_requests`, `calculation_requests` — те же 3 pd_consent_* колонки + idempotency_key
- `users` — `must_change_password BOOLEAN DEFAULT false`, `failed_login_attempts INT DEFAULT 0`, `locked_until TIMESTAMPTZ NULL`
- **DROP TABLE orders / order_items** ИЛИ оставить «как архив» (решение: удалить, dev-данные)

### Сидинг
- Дефолтные значения `homepage_sections` для каждой секции (вытащить из текущего хардкода компонентов)
- Дефолтные `site_settings`: телефон +7-932-424-77-40, email sj_alex86@mail.ru, адрес Парковая 92Б, часы Пн–Пт 09–19
- Соцсети в `site_settings`: vk, telegram, dzen (URL-ы пустые, заполнит клиент)
- 17 городов, регионы ХМАО ЯНАО → в `site_settings.stats`

### Индексы
- `homepage_sections(updated_at)`, `team_members(is_active, sort_order)`, `promotions(is_active, valid_to)`, `portfolio_works(is_featured, featured_order)`

---

## Этап 2 — Backend (2 дня)
**Агенты:** backend-developer

### Data layer (lib/data/)
- `cms.ts` — getSection(key), updateSection(key, content)
- `settings.ts` — getSettings(), getSetting(key), updateSetting(key, value)
- `team.ts` — list/create/update/delete/reorder
- `promotions.ts` — list/list_active/list_for_popup/create/update/delete
- `portfolio.ts` — list/list_featured/setFeatured(ids[])

### Server actions (features/admin/actions/)
- `cms.ts`, `team.ts`, `promotions.ts`, `portfolio.ts`, `settings.ts`
- `account.ts` — changePasswordAction (P0-3 UI часть)

### API routes
- `/api/promotions/active` — публичный, для попапа
- Idempotency-Key для `/api/leads/quote`, `/api/leads/one-click`, `/api/contact` (P1-1)
- HMAC проверка для `/api/cdek/webhook` (P1-4)

### Security в этом же спринте
- `requireAdminRedirect()` во ВСЕ admin pages (P1-5)
- Lockout по аккаунту (users.failed_login_attempts/locked_until) (P1-7)
- TipTap sanitize через DOMPurify в createPage/createBlogPost/update* actions (P1-6)
- Pin `cookie >= 0.7.2` через pnpm overrides (P1-8)

---

## Этап 3 — Admin UI (2 дня)
**Агенты:** frontend-developer + content-manager

Новые страницы админки:
- `/admin/content/homepage` — список секций, форма по каждой (Zod-driven)
- `/admin/content/promotions` — CRUD акций, чекбокс «показать в попапе»
- `/admin/content/team` — CRUD команды, загрузка фото в MinIO
- `/admin/content/portfolio` — список работ, пометка ≤3 featured
- `/admin/content/settings` — контакты, соцсети, города/регионы, часы работы
- `/admin/settings/account/password` — смена своего пароля + force-change при must_change_password

Удалить из навигации админки разделы корзины/заказов (orders) — заменить на «Заявки» (leads).

---

## Этап 4 — Frontend витрины (3 дня)
**Агенты:** frontend-developer + content-manager + backend-developer (security in forms)

### A. 13 правок клиента
См. список выше (1–13).

### B. Переключение секций на CMS
Каждая секция → server component, читает `getSection(key)`, fallback на захардкоженный дефолт:
- HeroSection
- AboutPreview (упростить slider, добавить «Команда» снизу)
- ServicesPreview (добавить «Заказать» + «Также мы занимаемся»)
- PromotionsSection
- PortfolioPreview (3 featured)
- FeaturesSection
- FaqPreviewSection
- CtaSection (без волны)
- Footer (контакты из settings)
- Header (без корзины + соцсети)

### C. Security в формах
- Чекбокс «Согласен с обработкой ПД» во ВСЕ формы (OneClick, Quote, Contact, Checkout) (P0-2 UI)
- Cookie banner внизу (P0-2)
- Idempotency-Key (crypto.randomUUID) в submit формах (P1-1 frontend)
- ContactForm → fetch `/api/contact` (P1-3 frontend)
- OneClickModal → fetch `/api/leads/one-click` (P1-9 frontend)

---

## Этап 5 — Security инфра (2 дня, параллельно с 3-4)
**Агент:** devops-engineer
- fail2ban (защита SSH bruteforce)
- Зафиксить PasswordAuth (cloud-init override → новый drop-in `00-our.conf`)
- CSP в Caddyfile
- Postgres app-role с минимальными правами (вместо superuser)
- MinIO app-user (вместо root creds)
- Kernel update + reboot (окно с пользователем)
- `no-new-privileges`, `cap_drop`, RAM limits в docker-compose
- Rate-limit модуль в Caddy
- Offsite бэкапы (Yandex Object Storage ~50 ₽/мес — нужно подтверждение пользователя)
- Uptime-мониторинг (UptimeRobot free)

---

## Этап 6 — Контент (параллельно с 3, 4, 5)
**Агент:** content-manager
- Дефолтные тексты для каждой секции (для миграции 006 сидинга)
- Тексты ошибок и пустых состояний в админке
- Шаблон политики ПД с реальными реквизитами клиента (требует ИНН/ОГРН)
- Описания акций, сотрудников (получить от клиента)
- SEO meta для всех страниц (через `seo_meta` или `site_settings.seo`)

---

## Этап 7 — Тестирование (1 день)
**Агенты:** tester + code-reviewer + devops-engineer
- E2E (Playwright): логин → CMS-редактирование → публичный сайт
- E2E: формы → согласие → отправка → отображение в админке
- Unit: новые actions
- code-reviewer: повторный аудит после фиксов P0/P1
- devops-engineer: повторный аудит сервера

---

## Этап 8 — Деплой (0.5 дня)
**Агент:** devops-engineer
- rsync на прод
- `docker compose pull && build && up -d`
- Прогон миграций
- Smoke на проде (https://erfgv.website)
- Проверка SSL, headers, бэкапов, мониторинга

---

## Этап 9 — Передача клиенту
**Агент:** content-manager + пользователь
- Запросить: ИНН, ОГРН, юр. адрес, фото команды, описание акций, ссылки на VK/Telegram/Дзен
- Заполнить через админку базовый контент
- Уведомление в РКН (152-ФЗ)
- Демо клиенту: «вот тут меняешь, вот тут добавляешь, вот тут смотришь заявки»

---

## Зависимости

```
Этап 0 (parallel) ────────────────────────────────────────────────────┐
                                                                      │
Этап 1 ─→ Этап 2 ─→ Этап 3 ─┐                                        │
                            │                                         │
                            ├─→ Этап 7 ─→ Этап 8 ─→ Этап 9            │
                            │                                         │
                            └─→ Этап 4 ─┘                             │
                                                                      │
Этап 5 (parallel с 3-4) ──────────────────────────────────────────────┤
                                                                      │
Этап 6 (parallel с 3-5) ──────────────────────────────────────────────┘
```

---

## Что НЕ входит в этот план
- Реальные тексты от клиента (заполняются через админку после деплоя)
- ИНН/ОГРН (требует от клиента)
- Уведомление в РКН (юридическая часть, сам клиент)
- P2 косметика и P3 — отдельный спринт после
- Категория «Фасады» (отложили по решению клиента)
- Реальные prod-ключи (СДЭК prod, Yandex Maps) — заглушки до получения

---

## Контекст для агентов

- Локальный репо: `c:\Users\pup\Desktop\2x2\2x2-shop`
- Прод: https://erfgv.website (130.49.129.65, AdminVPS, Ubuntu 24.04)
- SSH: `ssh deploy@130.49.129.65`
- Секреты: `c:\Users\pup\Desktop\2x2\2x2-shop\.secrets\server-credentials.txt`
- Полный отчёт security-аудита кода: предыдущая сессия code-reviewer (см. inline в основной чат-сессии или summary в memory `phase_progress.md`)
- Полный отчёт security-аудита инфры: `agents/handoffs/security-audit-2026-04-23-from-devops-engineer.md`
