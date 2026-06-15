# Задача 11: Деплой на Timeweb VPS

## Роль агента
Ты — DevOps-инженер. Твоя задача — развернуть интернет-магазин на VPS Timeweb и настроить production-окружение.

## Контекст
Прочитай `CLAUDE.md`. Хостинг — Timeweb (VPS или Cloud). Проект: Next.js (standalone mode).

## Что нужно сделать

### 1. Подготовка Next.js для production

**`next.config.ts`:**
```typescript
const nextConfig = {
  output: "standalone", // Для деплоя без node_modules
  images: {
    remotePatterns: [
      {
        protocol: "https",
        hostname: "*.supabase.co", // Supabase Storage
      },
    ],
  },
  // Включить если нужна статическая генерация для каталога:
  // experimental: { isrMemoryCacheSize: 0 },
};
```

**Скрипты в `package.json`:**
```json
{
  "scripts": {
    "build": "next build",
    "start": "node .next/standalone/server.js",
    "lint": "next lint"
  }
}
```

### 2. Docker (рекомендуемый способ)

**`Dockerfile`:**
```dockerfile
FROM node:20-alpine AS base

# Установка зависимостей
FROM base AS deps
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --omit=dev

# Сборка
FROM base AS builder
WORKDIR /app
COPY --from=deps /app/node_modules ./node_modules
COPY . .
ENV NEXT_TELEMETRY_DISABLED=1
RUN npm run build

# Production
FROM base AS runner
WORKDIR /app
ENV NODE_ENV=production
ENV NEXT_TELEMETRY_DISABLED=1

RUN addgroup --system --gid 1001 nodejs
RUN adduser --system --uid 1001 nextjs

COPY --from=builder /app/public ./public
COPY --from=builder --chown=nextjs:nodejs /app/.next/standalone ./
COPY --from=builder --chown=nextjs:nodejs /app/.next/static ./.next/static

USER nextjs
EXPOSE 3000
ENV PORT=3000
ENV HOSTNAME="0.0.0.0"
CMD ["node", "server.js"]
```

**`.dockerignore`:**
```
node_modules
.next
.git
*.md
```

**`docker-compose.yml`:**
```yaml
version: "3.8"
services:
  shop:
    build: .
    restart: always
    ports:
      - "3000:3000"
    env_file:
      - .env.production
    healthcheck:
      test: ["CMD", "curl", "-f", "http://localhost:3000"]
      interval: 30s
      timeout: 10s
      retries: 3
```

### 3. Настройка VPS Timeweb

**Шаг 1: Подключение по SSH**
```bash
ssh root@<IP-адрес>
```

**Шаг 2: Обновление системы**
```bash
apt update && apt upgrade -y
```

**Шаг 3: Установка Docker**
```bash
curl -fsSL https://get.docker.com | sh
apt install -y docker-compose-plugin
```

**Шаг 4: Установка Nginx (reverse proxy)**
```bash
apt install -y nginx certbot python3-certbot-nginx
```

**Шаг 5: Настройка Nginx**

`/etc/nginx/sites-available/shop`:
```nginx
server {
    listen 80;
    server_name yourdomain.ru www.yourdomain.ru;

    location / {
        proxy_pass http://localhost:3000;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_cache_bypass $http_upgrade;

        # Таймауты
        proxy_connect_timeout 60s;
        proxy_send_timeout 60s;
        proxy_read_timeout 60s;
    }

    # Кэширование статики
    location /_next/static {
        proxy_pass http://localhost:3000;
        add_header Cache-Control "public, max-age=31536000, immutable";
    }

    location /images {
        proxy_pass http://localhost:3000;
        add_header Cache-Control "public, max-age=86400";
    }

    # Лимит размера загружаемых файлов
    client_max_body_size 10M;
}
```

```bash
ln -s /etc/nginx/sites-available/shop /etc/nginx/sites-enabled/
nginx -t && systemctl reload nginx
```

**Шаг 6: SSL-сертификат (Let's Encrypt)**
```bash
certbot --nginx -d yourdomain.ru -d www.yourdomain.ru
```

**Шаг 7: Деплой проекта**
```bash
# Клонировать репозиторий
cd /opt
git clone <repo-url> shop
cd shop

# Создать .env.production
cp .env.example .env.production
nano .env.production  # Заполнить реальные ключи

# Собрать и запустить
docker compose up -d --build

# Проверить
docker compose logs -f
curl http://localhost:3000
```

### 4. Альтернатива без Docker

Если Docker невозможен:

```bash
# Установить Node.js 20
curl -fsSL https://deb.nodesource.com/setup_20.x | bash -
apt install -y nodejs

# Установить PM2
npm install -g pm2

# Деплой
cd /opt/shop
npm ci
npm run build

# Запуск через PM2
pm2 start .next/standalone/server.js --name shop
pm2 save
pm2 startup
```

### 5. CI/CD (опционально — GitHub Actions)

`.github/workflows/deploy.yml`:
```yaml
name: Deploy
on:
  push:
    branches: [main]

jobs:
  deploy:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4

      - name: Deploy to VPS
        uses: appleboy/ssh-action@v1
        with:
          host: ${{ secrets.VPS_HOST }}
          username: root
          key: ${{ secrets.VPS_SSH_KEY }}
          script: |
            cd /opt/shop
            git pull origin main
            docker compose up -d --build
```

### 6. Мониторинг и логи

```bash
# Логи Docker
docker compose logs -f shop

# Логи Nginx
tail -f /var/log/nginx/access.log
tail -f /var/log/nginx/error.log

# Мониторинг ресурсов
htop
docker stats
```

### 7. Бэкапы

```bash
# Cron-задача для бэкапа (если есть локальные данные)
# Supabase сам делает бэкапы БД (Pro план)

# Бэкап загруженных файлов (если хранятся локально):
0 3 * * * tar -czf /backups/uploads-$(date +\%Y\%m\%d).tar.gz /opt/shop/public/uploads
```

### 8. Чеклист production ENV-переменных

```env
# === ОБЯЗАТЕЛЬНЫЕ ===
NEXT_PUBLIC_SUPABASE_URL=https://xxx.supabase.co
NEXT_PUBLIC_SUPABASE_ANON_KEY=eyJ...
SUPABASE_SERVICE_ROLE_KEY=eyJ...

# CDEK API (БОЕВЫЕ ключи)
CDEK_API_URL=https://api.cdek.ru/v2
CDEK_CLIENT_ID=<боевой client_id>
CDEK_CLIENT_SECRET=<боевой client_secret>

# CDEK Pay (БОЕВЫЕ ключи)
CDEK_PAY_SHOP_LOGIN=<shop_login>
CDEK_PAY_SECRET_KEY=<secret_key>
CDEK_PAY_BASE_URL=https://secure.cdekfin.ru

# Yandex Maps
NEXT_PUBLIC_YANDEX_MAPS_API_KEY=<ключ>

# Site
NEXT_PUBLIC_SITE_URL=https://yourdomain.ru
NODE_ENV=production
```

## Файлы к созданию

```
Dockerfile
.dockerignore
docker-compose.yml
.github/workflows/deploy.yml          # CI/CD (опционально)
nginx/shop.conf                        # Конфиг Nginx (для справки)
.env.example                           # Шаблон ENV
```

## Критерии готовности

- [ ] Next.js настроен в standalone mode
- [ ] Dockerfile собирает образ без ошибок
- [ ] docker-compose запускает приложение
- [ ] Nginx настроен как reverse proxy
- [ ] SSL-сертификат установлен (HTTPS работает)
- [ ] Все ENV-переменные заполнены боевыми ключами
- [ ] Сайт доступен по домену
- [ ] Изображения грузятся из Supabase Storage
- [ ] СДЭК Widget работает (карта, выбор ПВЗ)
- [ ] CDEK Pay принимает платежи
- [ ] Вебхуки СДЭК и CDEK Pay доходят до сервера
- [ ] CI/CD настроен (push to main → деплой)
- [ ] PM2 или Docker restart policy: автоперезапуск при падении

## Зависимости
- **Зависит от:** Все предыдущие задачи (01-10)
- **Блокирует:** ничего — это финальная задача
