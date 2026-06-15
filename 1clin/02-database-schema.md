# Задача 02: Схема базы данных Supabase

## Роль агента
Ты — backend-разработчик и database architect. Твоя задача — спроектировать и развернуть полную схему БД для интернет-магазина в Supabase.

## Контекст
Перед началом работы обязательно прочитай `CLAUDE.md` в корне проекта — там полный контекст.

## Что нужно сделать

### 1. Настройка Supabase

```bash
npm install @supabase/supabase-js @supabase/ssr
```

Создать клиенты:

**`src/core/lib/supabase/server.ts`** — серверный клиент (для Server Components, API Routes):
```typescript
import { createServerClient } from "@supabase/ssr";
import { cookies } from "next/headers";

export async function createClient() {
  const cookieStore = await cookies();
  return createServerClient(
    process.env.NEXT_PUBLIC_SUPABASE_URL!,
    process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY!,
    {
      cookies: {
        getAll() { return cookieStore.getAll(); },
        setAll(cookiesToSet) {
          cookiesToSet.forEach(({ name, value, options }) =>
            cookieStore.set(name, value, options)
          );
        },
      },
    }
  );
}
```

**`src/core/lib/supabase/client.ts`** — клиентский (для Client Components):
```typescript
import { createBrowserClient } from "@supabase/ssr";

export function createClient() {
  return createBrowserClient(
    process.env.NEXT_PUBLIC_SUPABASE_URL!,
    process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY!
  );
}
```

### 2. Полная SQL-схема

Создать файл `schema.sql` в корне проекта. Выполнить в Supabase SQL Editor.

```sql
-- ============================================
-- ИНТЕРНЕТ-МАГАЗИН: ПОЛНАЯ СХЕМА БД
-- ============================================

-- 1. ПОЛЬЗОВАТЕЛИ (админы магазина)
-- ============================================
CREATE TYPE user_role AS ENUM ('owner', 'manager', 'content');

CREATE TABLE profiles (
  id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  email TEXT NOT NULL,
  full_name TEXT,
  role user_role NOT NULL DEFAULT 'manager',
  avatar_url TEXT,
  is_active BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 2. КАТЕГОРИИ ТОВАРОВ
-- ============================================
CREATE TABLE categories (
  id BIGSERIAL PRIMARY KEY,
  parent_id BIGINT REFERENCES categories(id) ON DELETE SET NULL,
  name TEXT NOT NULL,
  slug TEXT NOT NULL UNIQUE,
  description TEXT,
  image_url TEXT,
  is_active BOOLEAN NOT NULL DEFAULT true,
  sort_order INT NOT NULL DEFAULT 0,
  seo_title TEXT,
  seo_description TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_categories_parent ON categories(parent_id);
CREATE INDEX idx_categories_slug ON categories(slug);
CREATE INDEX idx_categories_sort ON categories(sort_order);

-- 3. ТОВАРЫ
-- ============================================
CREATE TYPE product_status AS ENUM ('active', 'draft', 'archived');

CREATE TABLE products (
  id BIGSERIAL PRIMARY KEY,
  category_id BIGINT REFERENCES categories(id) ON DELETE SET NULL,
  name TEXT NOT NULL,
  slug TEXT NOT NULL UNIQUE,
  description TEXT,
  short_description TEXT,
  sku TEXT UNIQUE,
  barcode TEXT,
  price NUMERIC(10,2) NOT NULL DEFAULT 0,
  old_price NUMERIC(10,2),
  cost_price NUMERIC(10,2),
  stock INT NOT NULL DEFAULT 0,
  weight INT, -- граммы
  dimensions JSONB, -- { length, width, height } в см
  brand TEXT,
  status product_status NOT NULL DEFAULT 'draft',
  is_featured BOOLEAN NOT NULL DEFAULT false,
  is_new BOOLEAN NOT NULL DEFAULT false,
  attributes JSONB DEFAULT '{}', -- произвольные характеристики
  seo_title TEXT,
  seo_description TEXT,
  seo_keywords TEXT,
  sort_order INT NOT NULL DEFAULT 0,
  views_count INT NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_products_slug ON products(slug);
CREATE INDEX idx_products_sku ON products(sku);
CREATE INDEX idx_products_category ON products(category_id);
CREATE INDEX idx_products_status ON products(status);
CREATE INDEX idx_products_price ON products(price);
CREATE INDEX idx_products_created ON products(created_at DESC);
CREATE INDEX idx_products_featured ON products(is_featured) WHERE is_featured = true;
CREATE INDEX idx_products_new ON products(is_new) WHERE is_new = true;

-- 4. ИЗОБРАЖЕНИЯ ТОВАРОВ
-- ============================================
CREATE TABLE product_images (
  id BIGSERIAL PRIMARY KEY,
  product_id BIGINT NOT NULL REFERENCES products(id) ON DELETE CASCADE,
  url TEXT NOT NULL,
  alt_text TEXT,
  sort_order INT NOT NULL DEFAULT 0,
  is_primary BOOLEAN NOT NULL DEFAULT false,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_product_images_product ON product_images(product_id);

-- 5. ВАРИАНТЫ ТОВАРОВ
-- ============================================
CREATE TABLE product_variants (
  id BIGSERIAL PRIMARY KEY,
  product_id BIGINT NOT NULL REFERENCES products(id) ON DELETE CASCADE,
  name TEXT NOT NULL, -- например: "Красный / XL"
  sku TEXT UNIQUE,
  price NUMERIC(10,2), -- NULL = цена из products
  old_price NUMERIC(10,2),
  stock INT NOT NULL DEFAULT 0,
  attributes JSONB NOT NULL DEFAULT '{}', -- { color: "red", size: "XL" }
  image_url TEXT,
  sort_order INT NOT NULL DEFAULT 0,
  is_active BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_product_variants_product ON product_variants(product_id);
CREATE INDEX idx_product_variants_sku ON product_variants(sku);

-- 6. ЗАКАЗЫ
-- ============================================
CREATE TYPE order_status AS ENUM (
  'new', 'confirmed', 'assembling', 'shipped', 'delivered', 'completed', 'cancelled', 'returned'
);

CREATE TYPE order_type AS ENUM ('cart', 'one_click');

CREATE TABLE orders (
  id BIGSERIAL PRIMARY KEY,
  order_number TEXT NOT NULL UNIQUE, -- "ORD-000001"
  type order_type NOT NULL DEFAULT 'cart',
  status order_status NOT NULL DEFAULT 'new',
  
  -- Клиент
  customer_name TEXT NOT NULL,
  customer_email TEXT,
  customer_phone TEXT NOT NULL,
  
  -- Суммы
  subtotal NUMERIC(10,2) NOT NULL DEFAULT 0,
  delivery_cost NUMERIC(10,2) NOT NULL DEFAULT 0,
  discount_amount NUMERIC(10,2) NOT NULL DEFAULT 0,
  total NUMERIC(10,2) NOT NULL DEFAULT 0,
  
  -- Промокод
  promo_code_id BIGINT,
  
  -- Доставка СДЭК
  delivery_type TEXT, -- 'office' | 'door'
  delivery_tariff_code INT,
  delivery_tariff_name TEXT,
  delivery_point_code TEXT, -- код ПВЗ
  delivery_point_address TEXT,
  delivery_address JSONB, -- полный адрес для курьерской
  delivery_period_min INT,
  delivery_period_max INT,
  cdek_order_uuid TEXT,
  cdek_order_number TEXT,
  cdek_tracking_url TEXT,
  
  -- Оплата
  payment_status TEXT DEFAULT 'pending', -- pending, paid, failed, refunded
  payment_order_number TEXT, -- номер заказа CDEK Pay
  payment_url TEXT,
  paid_at TIMESTAMPTZ,
  
  -- Менеджер
  manager_comment TEXT,
  assigned_to UUID REFERENCES profiles(id),
  
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_orders_number ON orders(order_number);
CREATE INDEX idx_orders_status ON orders(status);
CREATE INDEX idx_orders_type ON orders(type);
CREATE INDEX idx_orders_created ON orders(created_at DESC);
CREATE INDEX idx_orders_payment ON orders(payment_status);
CREATE INDEX idx_orders_phone ON orders(customer_phone);

-- 7. ПОЗИЦИИ ЗАКАЗА
-- ============================================
CREATE TABLE order_items (
  id BIGSERIAL PRIMARY KEY,
  order_id BIGINT NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
  product_id BIGINT REFERENCES products(id) ON DELETE SET NULL,
  variant_id BIGINT REFERENCES product_variants(id) ON DELETE SET NULL,
  name TEXT NOT NULL, -- сохраняем имя на момент заказа
  sku TEXT,
  price NUMERIC(10,2) NOT NULL,
  quantity INT NOT NULL DEFAULT 1,
  total NUMERIC(10,2) NOT NULL,
  image_url TEXT,
  attributes JSONB DEFAULT '{}', -- сохраняем атрибуты варианта
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_order_items_order ON order_items(order_id);

-- 8. ИСТОРИЯ СТАТУСОВ ЗАКАЗА
-- ============================================
CREATE TABLE order_status_history (
  id BIGSERIAL PRIMARY KEY,
  order_id BIGINT NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
  status order_status NOT NULL,
  comment TEXT,
  changed_by UUID REFERENCES profiles(id),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_order_status_history_order ON order_status_history(order_id);

-- 9. ОТЗЫВЫ
-- ============================================
CREATE TYPE review_status AS ENUM ('pending', 'approved', 'rejected');

CREATE TABLE reviews (
  id BIGSERIAL PRIMARY KEY,
  product_id BIGINT NOT NULL REFERENCES products(id) ON DELETE CASCADE,
  order_id BIGINT REFERENCES orders(id) ON DELETE SET NULL,
  author_name TEXT NOT NULL,
  author_email TEXT,
  rating INT NOT NULL CHECK (rating >= 1 AND rating <= 5),
  title TEXT,
  text TEXT,
  pros TEXT,
  cons TEXT,
  images TEXT[] DEFAULT '{}',
  status review_status NOT NULL DEFAULT 'pending',
  admin_reply TEXT,
  admin_reply_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_reviews_product ON reviews(product_id);
CREATE INDEX idx_reviews_status ON reviews(status);
CREATE INDEX idx_reviews_rating ON reviews(rating);

-- 10. ПРОМОКОДЫ
-- ============================================
CREATE TYPE promo_type AS ENUM ('fixed', 'percent');

CREATE TABLE promo_codes (
  id BIGSERIAL PRIMARY KEY,
  code TEXT NOT NULL UNIQUE,
  type promo_type NOT NULL,
  value NUMERIC(10,2) NOT NULL, -- сумма или процент
  min_order_amount NUMERIC(10,2),
  max_discount_amount NUMERIC(10,2), -- макс. скидка для процентных
  max_uses INT,
  used_count INT NOT NULL DEFAULT 0,
  is_active BOOLEAN NOT NULL DEFAULT true,
  valid_from TIMESTAMPTZ,
  valid_to TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT check_percent CHECK (
    type != 'percent' OR (value > 0 AND value <= 100)
  )
);

CREATE INDEX idx_promo_codes_code ON promo_codes(code);
CREATE INDEX idx_promo_codes_active ON promo_codes(is_active);

-- 11. БЛОГ
-- ============================================
CREATE TYPE post_status AS ENUM ('draft', 'published', 'archived');

CREATE TABLE blog_categories (
  id BIGSERIAL PRIMARY KEY,
  name TEXT NOT NULL,
  slug TEXT NOT NULL UNIQUE,
  sort_order INT NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE blog_posts (
  id BIGSERIAL PRIMARY KEY,
  category_id BIGINT REFERENCES blog_categories(id) ON DELETE SET NULL,
  title TEXT NOT NULL,
  slug TEXT NOT NULL UNIQUE,
  excerpt TEXT,
  content TEXT NOT NULL,
  cover_image_url TEXT,
  author_id UUID REFERENCES profiles(id),
  status post_status NOT NULL DEFAULT 'draft',
  published_at TIMESTAMPTZ,
  seo_title TEXT,
  seo_description TEXT,
  views_count INT NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_blog_posts_slug ON blog_posts(slug);
CREATE INDEX idx_blog_posts_status ON blog_posts(status);
CREATE INDEX idx_blog_posts_published ON blog_posts(published_at DESC);
CREATE INDEX idx_blog_posts_category ON blog_posts(category_id);

-- 12. CMS: БАННЕРЫ
-- ============================================
CREATE TABLE banners (
  id BIGSERIAL PRIMARY KEY,
  title TEXT,
  subtitle TEXT,
  image_url TEXT NOT NULL,
  mobile_image_url TEXT,
  link TEXT,
  button_text TEXT,
  position TEXT NOT NULL DEFAULT 'hero', -- hero, promo, sidebar
  sort_order INT NOT NULL DEFAULT 0,
  is_active BOOLEAN NOT NULL DEFAULT true,
  active_from TIMESTAMPTZ,
  active_to TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_banners_position ON banners(position);
CREATE INDEX idx_banners_active ON banners(is_active);

-- 13. CMS: СТАТИЧЕСКИЕ СТРАНИЦЫ
-- ============================================
CREATE TABLE pages (
  id BIGSERIAL PRIMARY KEY,
  title TEXT NOT NULL,
  slug TEXT NOT NULL UNIQUE,
  content TEXT NOT NULL,
  seo_title TEXT,
  seo_description TEXT,
  is_active BOOLEAN NOT NULL DEFAULT true,
  sort_order INT NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_pages_slug ON pages(slug);

-- 14. CMS: МЕНЮ НАВИГАЦИИ
-- ============================================
CREATE TABLE menu_items (
  id BIGSERIAL PRIMARY KEY,
  parent_id BIGINT REFERENCES menu_items(id) ON DELETE CASCADE,
  position TEXT NOT NULL DEFAULT 'header', -- header, footer
  title TEXT NOT NULL,
  url TEXT NOT NULL,
  sort_order INT NOT NULL DEFAULT 0,
  is_active BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_menu_items_position ON menu_items(position);

-- 15. НАСТРОЙКИ МАГАЗИНА
-- ============================================
CREATE TABLE settings (
  key TEXT PRIMARY KEY,
  value JSONB NOT NULL,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Начальные настройки
INSERT INTO settings (key, value) VALUES
  ('store_name', '"Магазин"'),
  ('store_description', '"Интернет-магазин"'),
  ('store_phone', '""'),
  ('store_email', '""'),
  ('store_address', '""'),
  ('store_inn', '""'),
  ('store_ogrn', '""'),
  ('store_legal_name', '""'),
  ('logo_url', '""'),
  ('favicon_url', '""'),
  ('social_vk', '""'),
  ('social_telegram', '""'),
  ('social_whatsapp', '""'),
  ('promo_bar_text', '""'),
  ('promo_bar_link', '""'),
  ('promo_bar_active', 'false'),
  ('free_delivery_threshold', '5000'),
  ('cdek_from_city_code', '0'),
  ('cdek_from_address', '""'),
  ('seo_title_template', '"{name} — купить в {store}"'),
  ('seo_description_template', '"{name} — {short_description}. Купить с доставкой по России."');

-- 16. SEO: РЕДИРЕКТЫ
-- ============================================
CREATE TABLE redirects (
  id BIGSERIAL PRIMARY KEY,
  from_path TEXT NOT NULL UNIQUE,
  to_path TEXT NOT NULL,
  type INT NOT NULL DEFAULT 301, -- 301 или 302
  is_active BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_redirects_from ON redirects(from_path);

-- ============================================
-- ТРИГГЕРЫ: auto-update updated_at
-- ============================================
CREATE OR REPLACE FUNCTION update_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER tr_profiles_updated BEFORE UPDATE ON profiles FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER tr_categories_updated BEFORE UPDATE ON categories FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER tr_products_updated BEFORE UPDATE ON products FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER tr_product_variants_updated BEFORE UPDATE ON product_variants FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER tr_orders_updated BEFORE UPDATE ON orders FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER tr_reviews_updated BEFORE UPDATE ON reviews FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER tr_promo_codes_updated BEFORE UPDATE ON promo_codes FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER tr_blog_posts_updated BEFORE UPDATE ON blog_posts FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER tr_banners_updated BEFORE UPDATE ON banners FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER tr_pages_updated BEFORE UPDATE ON pages FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER tr_settings_updated BEFORE UPDATE ON settings FOR EACH ROW EXECUTE FUNCTION update_updated_at();

-- ============================================
-- ТРИГГЕР: auto-generate order_number
-- ============================================
CREATE OR REPLACE FUNCTION generate_order_number()
RETURNS TRIGGER AS $$
BEGIN
  NEW.order_number = 'ORD-' || LPAD(NEW.id::TEXT, 6, '0');
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER tr_orders_number BEFORE INSERT ON orders FOR EACH ROW EXECUTE FUNCTION generate_order_number();

-- ============================================
-- ТРИГГЕР: обновление рейтинга товара при добавлении отзыва
-- ============================================
-- (рейтинг вычисляется на лету через AVG, но можно добавить
--  materialized view для производительности при необходимости)

-- ============================================
-- RLS (Row Level Security)
-- ============================================

-- Включаем RLS на всех таблицах
ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE products ENABLE ROW LEVEL SECURITY;
ALTER TABLE product_images ENABLE ROW LEVEL SECURITY;
ALTER TABLE product_variants ENABLE ROW LEVEL SECURITY;
ALTER TABLE orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE order_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE order_status_history ENABLE ROW LEVEL SECURITY;
ALTER TABLE reviews ENABLE ROW LEVEL SECURITY;
ALTER TABLE promo_codes ENABLE ROW LEVEL SECURITY;
ALTER TABLE blog_categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE blog_posts ENABLE ROW LEVEL SECURITY;
ALTER TABLE banners ENABLE ROW LEVEL SECURITY;
ALTER TABLE pages ENABLE ROW LEVEL SECURITY;
ALTER TABLE menu_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE redirects ENABLE ROW LEVEL SECURITY;

-- ПУБЛИЧНОЕ ЧТЕНИЕ (витрина) — для anon пользователей
CREATE POLICY "Public read categories" ON categories FOR SELECT USING (is_active = true);
CREATE POLICY "Public read products" ON products FOR SELECT USING (status = 'active');
CREATE POLICY "Public read product_images" ON product_images FOR SELECT USING (true);
CREATE POLICY "Public read product_variants" ON product_variants FOR SELECT USING (is_active = true);
CREATE POLICY "Public read approved reviews" ON reviews FOR SELECT USING (status = 'approved');
CREATE POLICY "Public read active promos" ON promo_codes FOR SELECT USING (is_active = true);
CREATE POLICY "Public read published posts" ON blog_posts FOR SELECT USING (status = 'published');
CREATE POLICY "Public read blog_categories" ON blog_categories FOR SELECT USING (true);
CREATE POLICY "Public read active banners" ON banners FOR SELECT USING (is_active = true);
CREATE POLICY "Public read active pages" ON pages FOR SELECT USING (is_active = true);
CREATE POLICY "Public read active menu" ON menu_items FOR SELECT USING (is_active = true);
CREATE POLICY "Public read settings" ON settings FOR SELECT USING (true);
CREATE POLICY "Public read redirects" ON redirects FOR SELECT USING (is_active = true);

-- ПУБЛИЧНАЯ ВСТАВКА (витрина — создание заказов и отзывов)
CREATE POLICY "Public insert orders" ON orders FOR INSERT WITH CHECK (true);
CREATE POLICY "Public insert order_items" ON order_items FOR INSERT WITH CHECK (true);
CREATE POLICY "Public insert reviews" ON reviews FOR INSERT WITH CHECK (true);

-- АДМИНСКИЙ ДОСТУП (authenticated users с ролью owner/manager)
-- Функция проверки роли
CREATE OR REPLACE FUNCTION is_admin()
RETURNS BOOLEAN AS $$
BEGIN
  RETURN EXISTS (
    SELECT 1 FROM profiles
    WHERE id = auth.uid()
    AND role IN ('owner', 'manager')
    AND is_active = true
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Функция проверки роли контент-менеджера
CREATE OR REPLACE FUNCTION is_content_manager()
RETURNS BOOLEAN AS $$
BEGIN
  RETURN EXISTS (
    SELECT 1 FROM profiles
    WHERE id = auth.uid()
    AND role IN ('owner', 'manager', 'content')
    AND is_active = true
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Админы: полный доступ к основным таблицам
CREATE POLICY "Admin full access profiles" ON profiles FOR ALL USING (is_admin());
CREATE POLICY "Admin full access categories" ON categories FOR ALL USING (is_admin());
CREATE POLICY "Admin full access products" ON products FOR ALL USING (is_admin());
CREATE POLICY "Admin full access product_images" ON product_images FOR ALL USING (is_admin());
CREATE POLICY "Admin full access product_variants" ON product_variants FOR ALL USING (is_admin());
CREATE POLICY "Admin full access orders" ON orders FOR ALL USING (is_admin());
CREATE POLICY "Admin full access order_items" ON order_items FOR ALL USING (is_admin());
CREATE POLICY "Admin full access order_status_history" ON order_status_history FOR ALL USING (is_admin());
CREATE POLICY "Admin full access reviews" ON reviews FOR ALL USING (is_admin());
CREATE POLICY "Admin full access promo_codes" ON promo_codes FOR ALL USING (is_admin());
CREATE POLICY "Admin full access redirects" ON redirects FOR ALL USING (is_admin());
CREATE POLICY "Admin full access settings" ON settings FOR ALL USING (is_admin());

-- Контент-менеджеры: доступ к блогу, баннерам, страницам, меню
CREATE POLICY "Content full access blog_posts" ON blog_posts FOR ALL USING (is_content_manager());
CREATE POLICY "Content full access blog_categories" ON blog_categories FOR ALL USING (is_content_manager());
CREATE POLICY "Content full access banners" ON banners FOR ALL USING (is_content_manager());
CREATE POLICY "Content full access pages" ON pages FOR ALL USING (is_content_manager());
CREATE POLICY "Content full access menu_items" ON menu_items FOR ALL USING (is_content_manager());

-- Профиль: пользователь видит свой профиль
CREATE POLICY "User read own profile" ON profiles FOR SELECT USING (id = auth.uid());

-- ============================================
-- STORAGE BUCKETS
-- ============================================
-- Создать через Supabase Dashboard или API:
-- 1. bucket: "products" (публичный) — изображения товаров
-- 2. bucket: "blog" (публичный) — изображения блога
-- 3. bucket: "banners" (публичный) — баннеры
-- 4. bucket: "content" (публичный) — логотип, фавикон, прочее

-- Storage policies (выполнить в SQL):
-- INSERT INTO storage.buckets (id, name, public) VALUES ('products', 'products', true);
-- INSERT INTO storage.buckets (id, name, public) VALUES ('blog', 'blog', true);
-- INSERT INTO storage.buckets (id, name, public) VALUES ('banners', 'banners', true);
-- INSERT INTO storage.buckets (id, name, public) VALUES ('content', 'content', true);

-- CREATE POLICY "Authenticated upload products" ON storage.objects FOR INSERT
--   WITH CHECK (bucket_id = 'products' AND auth.role() = 'authenticated');
-- CREATE POLICY "Public read products" ON storage.objects FOR SELECT
--   USING (bucket_id = 'products');
-- (аналогично для blog, banners, content)
```

### 3. Seed-данные (тестовые)

Создать файл `seed.sql`:

```sql
-- Тестовые категории
INSERT INTO categories (name, slug, sort_order, is_active) VALUES
  ('Категория 1', 'category-1', 1, true),
  ('Категория 2', 'category-2', 2, true),
  ('Категория 3', 'category-3', 3, true);

-- Тестовые товары (заполнятся после получения данных от клиента)
-- INSERT INTO products (...) VALUES (...);

-- Тестовые баннеры
INSERT INTO banners (title, subtitle, image_url, position, sort_order, is_active) VALUES
  ('Добро пожаловать', 'Описание магазина', '/placeholder-hero.jpg', 'hero', 1, true);

-- Тестовые страницы
INSERT INTO pages (title, slug, content, is_active) VALUES
  ('О нас', 'about', '<p>Информация о магазине</p>', true),
  ('Доставка и оплата', 'delivery', '<p>Информация о доставке</p>', true),
  ('Контакты', 'contacts', '<p>Контактная информация</p>', true),
  ('Политика конфиденциальности', 'privacy', '<p>Политика конфиденциальности</p>', true),
  ('Возврат товара', 'returns', '<p>Условия возврата</p>', true);

-- Тестовые пункты меню
INSERT INTO menu_items (position, title, url, sort_order) VALUES
  ('header', 'Каталог', '/catalog', 1),
  ('header', 'О нас', '/about', 2),
  ('header', 'Доставка', '/delivery', 3),
  ('header', 'Контакты', '/contacts', 4),
  ('header', 'Блог', '/blog', 5),
  ('footer', 'О нас', '/about', 1),
  ('footer', 'Доставка и оплата', '/delivery', 2),
  ('footer', 'Возврат товара', '/returns', 3),
  ('footer', 'Политика конфиденциальности', '/privacy', 4),
  ('footer', 'Контакты', '/contacts', 5);
```

### 4. TypeScript типы

Создать файл `src/core/types/database.ts` — сгенерировать через:

```bash
npx supabase gen types typescript --project-id YOUR_PROJECT_ID > src/core/types/database.ts
```

Или вручную создать интерфейсы, соответствующие таблицам.

Также создать `src/core/types/index.ts` с удобными типами:

```typescript
import type { Database } from "./database";

// Shorthand типы
export type Category = Database["public"]["Tables"]["categories"]["Row"];
export type Product = Database["public"]["Tables"]["products"]["Row"];
export type ProductImage = Database["public"]["Tables"]["product_images"]["Row"];
export type ProductVariant = Database["public"]["Tables"]["product_variants"]["Row"];
export type Order = Database["public"]["Tables"]["orders"]["Row"];
export type OrderItem = Database["public"]["Tables"]["order_items"]["Row"];
export type Review = Database["public"]["Tables"]["reviews"]["Row"];
export type PromoCode = Database["public"]["Tables"]["promo_codes"]["Row"];
export type BlogPost = Database["public"]["Tables"]["blog_posts"]["Row"];
export type Banner = Database["public"]["Tables"]["banners"]["Row"];
export type Page = Database["public"]["Tables"]["pages"]["Row"];
export type Settings = Database["public"]["Tables"]["settings"]["Row"];
export type Profile = Database["public"]["Tables"]["profiles"]["Row"];

// Расширенные типы
export type ProductWithImages = Product & {
  images: ProductImage[];
  variants: ProductVariant[];
  category: Category | null;
};

export type OrderWithItems = Order & {
  items: OrderItem[];
  status_history: Database["public"]["Tables"]["order_status_history"]["Row"][];
};

export type ProductFilters = {
  category_slug?: string;
  min_price?: number;
  max_price?: number;
  brands?: string[];
  is_new?: boolean;
  is_featured?: boolean;
  search?: string;
  sort?: "price_asc" | "price_desc" | "newest" | "popular" | "rating";
  page?: number;
  per_page?: number;
};
```

### 5. ENV-переменные

Файл `.env.local`:

```env
# Supabase
NEXT_PUBLIC_SUPABASE_URL=https://your-project.supabase.co
NEXT_PUBLIC_SUPABASE_ANON_KEY=your-anon-key
SUPABASE_SERVICE_ROLE_KEY=your-service-role-key

# CDEK
CDEK_API_URL=https://api.edu.cdek.ru/v2
CDEK_CLIENT_ID=wqGwiQx0gg8mLtiEKsUinjVSICCjtTEP
CDEK_CLIENT_SECRET=RmAmgvSgSl1yirlz9QupbzOJVqhCxcP5

# CDEK Pay
CDEK_PAY_SHOP_LOGIN=
CDEK_PAY_SECRET_KEY=
CDEK_PAY_BASE_URL=https://secure.cdekfin.ru

# Yandex Maps
NEXT_PUBLIC_YANDEX_MAPS_API_KEY=

# Site
NEXT_PUBLIC_SITE_URL=http://localhost:3000
```

## Критерии готовности

- [ ] Supabase проект создан
- [ ] Все таблицы созданы (schema.sql выполнен без ошибок)
- [ ] Индексы созданы
- [ ] Триггеры работают (updated_at обновляется)
- [ ] RLS настроен: публичные данные читаются anon, админские действия требуют auth
- [ ] Storage buckets созданы (products, blog, banners, content)
- [ ] Seed-данные загружены
- [ ] Supabase клиенты (server + client) настроены
- [ ] TypeScript типы сгенерированы
- [ ] .env.local заполнен (тестовые ключи)
- [ ] Подключение к Supabase работает из Next.js

## Зависимости
- **Зависит от:** Задача 01 (проект инициализирован)
- **Блокирует:** Задачи 03-10
