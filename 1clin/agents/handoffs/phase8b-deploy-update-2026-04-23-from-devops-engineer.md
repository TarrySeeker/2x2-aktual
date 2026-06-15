# Phase 8b — Deploy update (favicon/header/lint/a11y/consent-gate)

**Дата:** 2026-04-23 17:51 UTC
**Агент:** devops-engineer → orchestrator
**Сервер:** deploy@130.49.129.65, домен https://erfgv.website
**Стек правок:** см. бриф (favicon из логотипа, inline SVG header, иконки услуг, lint/a11y fixes, cookie-consent gate, удаление @emailjs/browser, cleanup stub-файлов)

## Метрики

| Шаг | Результат |
|---|---|
| pg_dump pre-deploy | 188K (`/home/deploy/backups/db/db-20260423-174728.dump`) |
| tar архив проекта | 45 MB (`/tmp/2x2-update.tgz`) |
| scp → сервер | OK (без ошибок) |
| docker compose build app | 2m37s, image `2x2-shop:latest` sha256:03ac2ccab85a |
| docker compose up -d --no-deps app | контейнер пересоздан, healthy через 15s |

## Состояние контейнеров после деплоя

```
2x2-app        Up 15 seconds (healthy)
2x2-caddy      Up 7 hours
2x2-postgres   Up 7 hours (healthy)
2x2-minio      Up 7 hours (healthy)
```

## Smoke-тесты

| URL | HTTP | Размер | Проверка |
|---|---|---|---|
| `/` | 200 | 140549 | OK, есть «Рекламное аген…» и «ХМАО», 7 inline `<svg>` в HTML |
| `/api/health` | 200 | — | `status:healthy`, nextjs/database/cdek_api → ok |
| `/icon.svg` | 200 | 1201 | наш SVG (rect #FF6600 70×70) |
| `/favicon.ico` | 200 | 650 | OK |
| `/contacts` | 200 | 60126 | `for="contact-name|email|phone|service|task|consent"` — все 6 labels на месте |
| client chunk `0n-fk813ixl2w.js` | 200 | — | `cookie-consent-changed` найден (count=2), gate активен |

## Блокеры

Нет. Все проверки прошли с первой попытки, откат не потребовался.

## Что НЕ делалось (по бриф-инструкции)

- Миграции БД — схема не менялась
- Контейнеры nginx/caddy/postgres/minio — не трогались
- Seed CMS — не запускался повторно
