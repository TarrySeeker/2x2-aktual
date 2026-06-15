# Отчёт о передаче работ

**От агента:** `devops-engineer`
**Кому:** `orchestrator`
**Дата:** 2026-04-13
**Этап проекта:** `11-deployment` — Деплой на Timeweb VPS

---

## 1. Что сделано

Подготовлена полная инфраструктура деплоя для проекта `2x2-shop`:

- **Next.js standalone**: добавлен `output: "standalone"` в `next.config.ts`, отключён `poweredByHeader`. Сборка проверена — `server.js` генерируется.
- **Healthcheck endpoint**: создан `/api/health` — проверяет Next.js, Supabase, CDEK API, CDEK Pay. Возвращает 200 (healthy) или 503 (degraded).
- **Docker**: создан multi-stage `Dockerfile` (node:22-alpine, 3 стадии: deps → builder → runner), `.dockerignore`, `docker-compose.yml` с healthcheck, resource limits, log rotation.
- **Nginx**: конфиг `nginx/shop.conf` — HTTPS redirect, TLS 1.2+, HSTS, security headers, gzip, rate limiting на API (10r/s general, 5r/min forms), immutable cache для `/_next/static/`, 20 MB upload limit, скрытие Server header, опциональное ограничение admin по IP.
- **PM2**: альтернативный `ecosystem.config.js` (cluster mode, max instances, log rotation, memory restart 512 MB).
- **CI/CD**: 2 GitHub Actions workflow — `ci.yml` (lint → typecheck → unit tests → E2E → build) и `deploy.yml` (SSH deploy на VPS с health check).
- **Скрипты**: `setup-vps.sh` (автоматическая настройка VPS с нуля: Docker, Nginx, certbot, fail2ban, ufw, deploy user, SSH hardening, swap, timezone Yekaterinburg), `deploy.sh` (ручной деплой), `backup.sh` (ежедневный бэкап), `restore.sh` (восстановление из бэкапа).
- **Документация**: 4 файла в `docs/` — `deployment.md`, `runbook.md`, `env-vars.md`, `backup-restore.md`.
- **Env**: обновлён `.env.example` (добавлены SENTRY, NEXTAUTH, YANDEX/GOOGLE verification codes, LOG_LEVEL), обновлён `.gitignore` (добавлены .env.production, test-results, backups).
- **Bugfix**: исправлен `tests/setup.tsx` — `JSX.IntrinsicElements` → `React.JSX.IntrinsicElements` (ошибка типов React 19).

## 2. Артефакты (созданные/изменённые файлы)

| Файл | Что в нём |
|------|-----------|
| `next.config.ts` | Добавлен `output: "standalone"`, `poweredByHeader: false` |
| `src/app/api/health/route.ts` | Health endpoint: Next.js, Supabase, CDEK API, CDEK Pay checks |
| `Dockerfile` | Multi-stage Docker build (node:22-alpine, standalone) |
| `.dockerignore` | Исключения для Docker-сборки |
| `docker-compose.yml` | Production compose с healthcheck, resource limits, logging |
| `nginx/shop.conf` | Nginx reverse proxy: SSL, HSTS, rate limiting, gzip, security headers |
| `ecosystem.config.js` | PM2 cluster config (альтернатива Docker) |
| `.github/workflows/ci.yml` | CI: lint + typecheck + unit tests + E2E + build |
| `.github/workflows/deploy.yml` | CD: SSH deploy на VPS при push в main |
| `scripts/setup-vps.sh` | Автонастройка VPS (Docker, Nginx, certbot, fail2ban, ufw, SSH) |
| `scripts/deploy.sh` | Ручной скрипт деплоя с health check |
| `scripts/backup.sh` | Ежедневный бэкап (.env, uploads, опционально pg_dump) |
| `scripts/restore.sh` | Восстановление из бэкапа |
| `.env.example` | Полный шаблон env-переменных (28 переменных) |
| `.gitignore` | Добавлены .env.production, test-results, backups |
| `docs/deployment.md` | Пошаговая инструкция деплоя с нуля |
| `docs/runbook.md` | Инциденты и решения (9 сценариев) |
| `docs/env-vars.md` | Описание всех 28 env-переменных |
| `docs/backup-restore.md` | Процедуры бэкапа и восстановления |
| `tests/setup.tsx` | Фикс JSX.IntrinsicElements → React.JSX.IntrinsicElements |

## 3. Ключевые решения

### D-040: Docker + Nginx как основной способ деплоя (devops-engineer, 2026-04-13)
**Решение:** Основной деплой через Docker (multi-stage, standalone) + Nginx reverse proxy. PM2 как альтернатива.
**Почему:** Docker обеспечивает воспроизводимость, изоляцию, простой откат. PM2 — fallback для VPS с ограниченными ресурсами.
**Влияет на:** CI/CD, скрипты деплоя, документацию.

### D-041: Node.js 22 LTS в Docker (devops-engineer, 2026-04-13)
**Решение:** Базовый образ `node:22-alpine` вместо `node:20-alpine`.
**Почему:** Node.js 22 — текущий LTS (Active LTS до 2027-10). Проект использует Next.js 15 + React 19, совместимы с Node 22.
**Влияет на:** CI/CD (setup-node@v4 с node-version: 22), VPS.

### D-042: Rate limiting на уровне Nginx (devops-engineer, 2026-04-13)
**Решение:** Nginx rate limiting: 10r/s на общие API, 5r/min на формы (contact, orders, reviews, calculator). Дополняет (не заменяет) рекомендацию D-039 об application-level rate limiting.
**Почему:** Nginx rate limiting — первый рубеж, работает до Node.js, защищает от простого flooding. Application-level (upstash/in-memory) — второй рубеж для бизнес-логики.
**Влияет на:** backend-developer (P1-1 остаётся актуальным), VPS Nginx конфиг.

### D-043: Healthcheck endpoint /api/health (devops-engineer, 2026-04-13)
**Решение:** Endpoint проверяет: Next.js alive, Supabase connectivity, CDEK API credentials configured, CDEK Pay credentials configured.
**Почему:** Нужен для Docker HEALTHCHECK, мониторинга (Uptime Kuma / Better Stack), CI/CD post-deploy verification.
**Влияет на:** Docker, Nginx upstream checks, мониторинг.

### D-044: standalone output в next.config.ts (devops-engineer, 2026-04-13)
**Решение:** `output: "standalone"` — Next.js создаёт standalone server.js без node_modules.
**Почему:** Уменьшает размер Docker-образа с ~1 GB до ~150 MB. Стандарт для production Next.js.
**Влияет на:** Dockerfile, PM2, start скрипт.

## 4. Проблемы и риски

- ⚠️ **P0-блокеры от code-reviewer НЕ исправлены.** DevOps-инфраструктура готова, но production deploy ЗАБЛОКИРОВАН до исправления 8 P0 из D-038 (auth на upload, payment, cdek; timing-safe comparison; admin body validation; filter injection; XSS sanitization).
- ⚠️ **Домен не получен.** В Nginx конфиге используется `DOMAIN_PLACEHOLDER` — нужно заменить при настройке VPS. SSL-сертификат certbot требует реальный домен.
- ⚠️ **VPS доступ не получен.** Все скрипты готовы, но не протестированы на реальном VPS.
- ⚠️ **NEXT_PUBLIC_* variables baked at build time.** Docker build args нужны для передачи этих переменных. При смене Supabase URL / Site URL нужна пересборка образа.
- ⚠️ **Nginx `more_clear_headers` требует модуль `nginx-extras`.** Если `nginx-extras` не установлен, удалить строку `more_clear_headers Server` из конфига.
- ⚠️ **tests/setup.tsx** содержал баг (JSX namespace вместо React.JSX) — исправлен, но это сигнал, что тесты не прогонялись на CI.

## 5. ❗ ТРЕБУЕТСЯ ОТ ПОЛЬЗОВАТЕЛЯ

- [ ] **Домен** для нового сайта (P0) — нужен для Nginx, SSL, canonical URL
- [ ] **Доступ к Timeweb VPS** — root SSH или deploy user с sudo (P0)
- [ ] **GitHub репозиторий** — для CI/CD (push → deploy). Создать repo, добавить secrets: `VPS_HOST`, `VPS_USER`, `VPS_SSH_KEY`, `VPS_PORT`
- [ ] **Production ключи** — все из `.env.example`: Supabase, СДЭК (prod, не edu!), CDEK Pay, Yandex Maps, SMTP, Telegram bot
- [ ] **Решение по бэкапам** — хранить только локально на VPS, или дополнительно в S3/Яндекс.Облако?
- [ ] **Решение по мониторингу** — Uptime Kuma (self-hosted, бесплатно) или Better Stack (SaaS, платно)?

## 6. Задачи для следующего агента

### Для orchestrator:
1. **Вернуть backend-developer** для исправления P0-1..P0-7 и P1 из отчёта code-reviewer (012)
2. **Вернуть frontend-developer** для P0-8 (DOMPurify), P1-2 (error boundaries)
3. **После исправлений** — повторный code review
4. **После code review APPROVED** — реальный деплой на VPS

### Для devops-engineer (при наличии VPS):
1. Запустить `scripts/setup-vps.sh` на реальном VPS
2. Заменить `DOMAIN_PLACEHOLDER` в nginx конфиге на реальный домен
3. Заполнить `.env.production` реальными ключами
4. Выполнить `docker compose up -d --build`
5. Проверить `/api/health`, SSL, вебхуки CDEK Pay/СДЭК
6. Настроить cron для бэкапов
7. Настроить мониторинг (Uptime Kuma или аналог)
8. Lighthouse audit на проде (Performance ≥ 90)

## 7. Контекст для следующего агента

Обязательно прочитать:

- `CLAUDE.md` — общий брифинг
- `11-deployment.md` — задача этапа
- `agents/handoffs/012-from-code-reviewer-to-orchestrator.md` — P0-блокеры (deploy заблокирован!)
- `agents/handoffs/013-from-devops-engineer-to-orchestrator.md` — этот файл
- `docs/deployment.md` — пошаговая инструкция деплоя
- `docs/runbook.md` — что делать при инцидентах

### Что замокано / заглушки

| Заглушка | Где | Что нужно |
|----------|-----|-----------|
| `DOMAIN_PLACEHOLDER` | `nginx/shop.conf` | Заменить на реальный домен |
| Тестовые СДЭК ключи | `.env.example` (комментарий) | Использовать prod ключи в `.env.production` |
| GitHub Secrets | `.github/workflows/deploy.yml` | Заполнить VPS_HOST, VPS_USER, VPS_SSH_KEY |
| Sentry DSN | `.env.example` | Создать проект Sentry, вставить DSN |

## 8. Как продолжить (инструкция для пользователя)

> **DevOps-инфраструктура готова.** Все файлы для деплоя созданы и проверены (build проходит).
>
> **Deploy ЗАБЛОКИРОВАН** P0-блокерами из code review (D-038).
>
> Следующие шаги:
> 1. Backend-developer: исправить P0-1..P0-7, P1-1..P1-8
> 2. Frontend-developer: исправить P0-8 (DOMPurify), P1-2 (error boundaries)
> 3. Повторный code review
> 4. При APPROVED: реальный деплой на VPS (нужны домен + SSH-доступ + prod-ключи)
