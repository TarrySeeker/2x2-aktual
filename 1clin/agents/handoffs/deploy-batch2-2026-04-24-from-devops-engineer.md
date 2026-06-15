# Deploy batch 2 (клиентские правки) — 2026-04-24

**От:** devops-engineer
**Кому:** orchestrator
**Источник:** `client-edits-batch2-2026-04-24-from-frontend-developer.md`
**Сервер:** `deploy@130.49.129.65`, стек Docker Compose (app + postgres + caddy + minio).

## Pre-deploy backup
- `scripts/backup-db.sh` → `/home/deploy/backups/db/db-20260424-073815.dump` (188K / 189297 bytes). Ротация старше 14 дней — 0 удалений.

## Что применено
- **Код:** tar-архив проекта (45M, без .git/node_modules/.next/.env) залит в `~/2x2-shop`, `docker compose build app` → образ `2x2-shop:latest` пересобран, `docker compose up -d --no-deps app` → контейнер пересоздан, статус `Up (healthy)`.
- **Миграция 007** (`db/migrations/007_promotions_dedup.sql`): `DELETE 2` дублей + `CREATE UNIQUE INDEX idx_promotions_title_unique`.
- **SQL-блок из отчёта FE** (`/tmp/client-edits-batch2.sql` на VPS) — применён одной транзакцией. `psql` вывел: `UPDATE 1` × 5 (hero, services, portfolio, features, faq) + `COMMIT`. Уникальный индекс уже был — `NOTICE ... skipping`, это ожидаемо (идемпотентно).

## Smoke-результаты
- `GET /` → 200, 140677 B. В HTML присутствуют обе строки из `hero.titles` («Региональный оператор…», «Мы создаём рекламу, которую замечают»), «Портфолио» встречается, «наши работы» в заголовках отсутствует.
- `GET /api/health` → 200 `{"status":"healthy","checks":{"nextjs":"ok","database":"ok","cdek_api":"ok"}}`.
- `GET /about` → 200, 63276 B. Содержит: «Наша история», «2011», «7 специалистов», «15 лет».
- БД-проверки:
  - `hero.titles` = `["Региональный оператор наружной рекламы ХМАО и ЯНАО","Мы создаём рекламу, которую замечают"]` ✓
  - `SELECT count(*) FROM promotions WHERE title ILIKE '%замер%'` = **1** ✓
  - `portfolio.headline` = «Портфолио» ✓
  - `services.items[2].title` = «Световые буквы» ✓
  - `promotions`: 2 строки / 2 уникальных title (без дублей) ✓
- Контейнеры: app / postgres / caddy / minio — все `Up`, app и postgres `healthy`.

## Блокеры
Нет. Все 11 правок выкачены, БД на ожидаемом состоянии, сайт отвечает 200.

## Что замокано
Ничего. Полный деплой продовых данных.

## Рекомендация оркестратору
Опционально — **tester** для ручного smoke-тура по 11 пунктам клиента (скролл, ротация Hero на 2 сек, inline promo-полоса, admin `/admin/content/homepage/hero` — поле titles). Либо закрывать пакет и отдавать клиенту.
