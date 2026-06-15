# Задача 01: Дизайн-система и UI-kit

## Роль агента
Ты — frontend-разработчик, специализирующийся на дизайн-системах. Твоя задача — создать полную дизайн-систему и UI-kit для интернет-магазина.

## Контекст
Перед началом работы обязательно прочитай `CLAUDE.md` в корне проекта — там полный контекст.

## Что нужно сделать

### 1. Инициализация проекта

```bash
npx create-next-app@latest shop --typescript --tailwind --eslint --app --src-dir
cd shop
```

### 2. Установка зависимостей

```bash
# UI
npx shadcn@latest init
npm install class-variance-authority clsx tailwind-merge
npm install @radix-ui/react-slot

# Анимации
npm install framer-motion gsap @studio-freight/lenis

# 3D (опционально)
npm install three @react-three/fiber @react-three/drei

# Темы
npm install next-themes

# Иконки и уведомления
npm install lucide-react sonner

# Шрифты
# Используются через next/font/google: Inter + Playfair Display
```

### 3. Настройка Tailwind CSS v4

Файл `src/app/globals.css` — настроить CSS-переменные для тёмной и светлой темы:

```css
@import "tailwindcss";

@theme {
  /* Цвета — тёмная тема (основная) */
  --color-background: #09090B;
  --color-foreground: #FAFAFA;
  --color-muted: #27272A;
  --color-muted-foreground: #A1A1AA;
  --color-border: #27272A;
  --color-input: #27272A;
  --color-ring: #D4D4D8;
  --color-primary: #FAFAFA;
  --color-primary-foreground: #09090B;
  --color-secondary: #27272A;
  --color-secondary-foreground: #FAFAFA;
  --color-accent: #27272A;
  --color-accent-foreground: #FAFAFA;
  --color-destructive: #EF4444;
  --color-destructive-foreground: #FAFAFA;
  --color-card: #0A0A0C;
  --color-card-foreground: #FAFAFA;
  --color-popover: #0A0A0C;
  --color-popover-foreground: #FAFAFA;

  /* Фирменный цвет «2х2» — оранжевый */
  --color-brand: #FF6600;
  --color-brand-foreground: #FFFFFF;

  /* Скругления */
  --radius-sm: 8px;
  --radius-md: 12px;
  --radius-lg: 16px;
  --radius-xl: 24px;

  /* Тени */
  --shadow-glow: 0 0 20px rgba(255, 255, 255, 0.05);
  --shadow-intense: 0 10px 40px rgba(0, 0, 0, 0.5);
  --shadow-card: 0 4px 24px rgba(0, 0, 0, 0.3);

  /* Анимации */
  --animate-fade-in: fadeIn 0.5s ease-out;
  --animate-fade-in-up: fadeInUp 0.6s ease-out;
  --animate-scale-in: scaleIn 0.3s ease-out;
  --animate-slide-in-right: slideInRight 0.3s ease-out;
}

/* Светлая тема */
[data-theme="light"] {
  --color-background: #FAFAFA;
  --color-foreground: #09090B;
  --color-muted: #F4F4F5;
  --color-muted-foreground: #71717A;
  --color-border: #E4E4E7;
  --color-input: #E4E4E7;
  --color-ring: #A1A1AA;
  --color-primary: #09090B;
  --color-primary-foreground: #FAFAFA;
  --color-secondary: #F4F4F5;
  --color-secondary-foreground: #09090B;
  --color-accent: #F4F4F5;
  --color-accent-foreground: #09090B;
  --color-card: #FFFFFF;
  --color-card-foreground: #09090B;
  --color-popover: #FFFFFF;
  --color-popover-foreground: #09090B;
  --shadow-glow: 0 0 20px rgba(0, 0, 0, 0.05);
  --shadow-intense: 0 10px 40px rgba(0, 0, 0, 0.1);
  --shadow-card: 0 4px 24px rgba(0, 0, 0, 0.08);
}

/* Keyframes */
@keyframes fadeIn {
  from { opacity: 0; }
  to { opacity: 1; }
}

@keyframes fadeInUp {
  from { opacity: 0; transform: translateY(20px); }
  to { opacity: 1; transform: translateY(0); }
}

@keyframes scaleIn {
  from { opacity: 0; transform: scale(0.95); }
  to { opacity: 1; transform: scale(1); }
}

@keyframes slideInRight {
  from { opacity: 0; transform: translateX(20px); }
  to { opacity: 1; transform: translateX(0); }
}

/* Smooth scroll */
html {
  scroll-behavior: smooth;
}

/* Кастомный скроллбар */
::-webkit-scrollbar {
  width: 6px;
}
::-webkit-scrollbar-track {
  background: var(--color-background);
}
::-webkit-scrollbar-thumb {
  background: var(--color-muted);
  border-radius: 3px;
}
::-webkit-scrollbar-thumb:hover {
  background: var(--color-muted-foreground);
}
```

### 4. Утилита cn()

Файл `src/core/lib/utils.ts`:

```typescript
import { type ClassValue, clsx } from "clsx";
import { twMerge } from "tailwind-merge";

export function cn(...inputs: ClassValue[]) {
  return twMerge(clsx(inputs));
}
```

### 5. Настройка шрифтов

Файл `src/app/layout.tsx`:

```typescript
import { Inter, Playfair_Display } from "next/font/google";

const inter = Inter({
  subsets: ["latin", "cyrillic"],
  variable: "--font-sans",
});

const playfair = Playfair_Display({
  subsets: ["latin", "cyrillic"],
  variable: "--font-display",
});
```

Использование:
- `font-sans` (Inter) — основной текст, кнопки, навигация
- `font-display` (Playfair Display) — заголовки h1, h2, hero-текст

### 6. Настройка ThemeProvider

Файл `src/shared/providers/ThemeProvider.tsx`:

```typescript
"use client";
import { ThemeProvider as NextThemesProvider } from "next-themes";

export function ThemeProvider({ children }: { children: React.ReactNode }) {
  return (
    <NextThemesProvider
      attribute="data-theme"
      defaultTheme="dark"
      enableSystem
      disableTransitionOnChange={false}
    >
      {children}
    </NextThemesProvider>
  );
}
```

### 7. Настройка LenisProvider

Файл `src/shared/providers/LenisProvider.tsx`:

```typescript
"use client";
import Lenis from "@studio-freight/lenis";
import { useEffect } from "react";

export function LenisProvider({ children }: { children: React.ReactNode }) {
  useEffect(() => {
    const lenis = new Lenis({
      duration: 1.2,
      easing: (t) => Math.min(1, 1.001 - Math.pow(2, -10 * t)),
      orientation: "vertical",
      smoothWheel: true,
    });

    function raf(time: number) {
      lenis.raf(time);
      requestAnimationFrame(raf);
    }
    requestAnimationFrame(raf);

    return () => lenis.destroy();
  }, []);

  return <>{children}</>;
}
```

### 8. Компоненты shadcn/ui для установки

Установить через CLI:

```bash
npx shadcn@latest add button input label textarea select checkbox
npx shadcn@latest add dialog sheet dropdown-menu popover
npx shadcn@latest add card badge separator skeleton
npx shadcn@latest add tabs accordion tooltip
npx shadcn@latest add form command scroll-area slider switch
npx shadcn@latest add avatar breadcrumb navigation-menu
npx shadcn@latest add table pagination
npx shadcn@latest add alert-dialog toast
```

### 9. Кастомные компоненты анимаций

Создать файл `src/shared/ui/AnimatedSection.tsx`:

```typescript
"use client";
import { motion } from "framer-motion";
import { cn } from "@/core/lib/utils";

interface AnimatedSectionProps {
  children: React.ReactNode;
  className?: string;
  delay?: number;
}

export function AnimatedSection({ children, className, delay = 0 }: AnimatedSectionProps) {
  return (
    <motion.div
      initial={{ opacity: 0, y: 20 }}
      whileInView={{ opacity: 1, y: 0 }}
      viewport={{ once: true, margin: "-100px" }}
      transition={{ duration: 0.6, delay, ease: "easeOut" }}
      className={cn(className)}
    >
      {children}
    </motion.div>
  );
}
```

Создать файл `src/shared/ui/GlassCard.tsx`:

```typescript
import { cn } from "@/core/lib/utils";

interface GlassCardProps {
  children: React.ReactNode;
  className?: string;
}

export function GlassCard({ children, className }: GlassCardProps) {
  return (
    <div
      className={cn(
        "rounded-lg border border-white/10 bg-white/[0.02] backdrop-blur-xl",
        "shadow-glow transition-all duration-300",
        "hover:bg-white/[0.04] hover:shadow-intense",
        className
      )}
    >
      {children}
    </div>
  );
}
```

Создать файл `src/shared/ui/TiltCard.tsx`:

```typescript
"use client";
import { motion, useMotionValue, useSpring, useTransform } from "framer-motion";
import { cn } from "@/core/lib/utils";

interface TiltCardProps {
  children: React.ReactNode;
  className?: string;
}

export function TiltCard({ children, className }: TiltCardProps) {
  const x = useMotionValue(0);
  const y = useMotionValue(0);

  const mouseXSpring = useSpring(x, { stiffness: 150, damping: 15 });
  const mouseYSpring = useSpring(y, { stiffness: 150, damping: 15 });

  const rotateX = useTransform(mouseYSpring, [-0.5, 0.5], ["7deg", "-7deg"]);
  const rotateY = useTransform(mouseXSpring, [-0.5, 0.5], ["-7deg", "7deg"]);

  const handleMouseMove = (e: React.MouseEvent<HTMLDivElement>) => {
    const rect = e.currentTarget.getBoundingClientRect();
    const width = rect.width;
    const height = rect.height;
    const mouseX = e.clientX - rect.left;
    const mouseY = e.clientY - rect.top;
    x.set(mouseX / width - 0.5);
    y.set(mouseY / height - 0.5);
  };

  const handleMouseLeave = () => {
    x.set(0);
    y.set(0);
  };

  return (
    <motion.div
      onMouseMove={handleMouseMove}
      onMouseLeave={handleMouseLeave}
      style={{ rotateX, rotateY, transformStyle: "preserve-3d" }}
      className={cn("relative", className)}
    >
      {children}
    </motion.div>
  );
}
```

### 10. Структура файлов к созданию

```
src/
  app/
    globals.css              # Тема, переменные, keyframes
    layout.tsx               # Root layout с провайдерами и шрифтами
  core/
    lib/
      utils.ts               # cn() и утилиты
    config/
      site.ts                # Название магазина, описание, URL (заглушки)
  shared/
    ui/
      AnimatedSection.tsx     # Анимированная секция (Framer Motion)
      GlassCard.tsx           # Glassmorphism карточка
      TiltCard.tsx            # 3D-наклон при наведении
      ThemeToggle.tsx         # Кнопка переключения темы (sun/moon)
      Logo.tsx                # Компонент логотипа (заглушка)
      PriceTag.tsx            # Компонент цены (цена + старая цена + скидка)
      Rating.tsx              # Компонент рейтинга (звёзды)
      QuantitySelector.tsx    # Селектор количества (+/-)
      ImageZoom.tsx           # Зум изображения при наведении
    providers/
      ThemeProvider.tsx       # next-themes
      LenisProvider.tsx       # Smooth scroll
    layout/
      # Будет в задаче 03
```

### 11. ThemeToggle компонент

Файл `src/shared/ui/ThemeToggle.tsx`:

```typescript
"use client";
import { useTheme } from "next-themes";
import { Sun, Moon } from "lucide-react";
import { motion, AnimatePresence } from "framer-motion";
import { Button } from "@/shared/ui/button";

export function ThemeToggle() {
  const { theme, setTheme } = useTheme();

  return (
    <Button
      variant="ghost"
      size="icon"
      onClick={() => setTheme(theme === "dark" ? "light" : "dark")}
      className="relative"
    >
      <AnimatePresence mode="wait">
        {theme === "dark" ? (
          <motion.div key="sun" initial={{ rotate: -90, opacity: 0 }} animate={{ rotate: 0, opacity: 1 }} exit={{ rotate: 90, opacity: 0 }}>
            <Sun className="h-5 w-5" />
          </motion.div>
        ) : (
          <motion.div key="moon" initial={{ rotate: 90, opacity: 0 }} animate={{ rotate: 0, opacity: 1 }} exit={{ rotate: -90, opacity: 0 }}>
            <Moon className="h-5 w-5" />
          </motion.div>
        )}
      </AnimatePresence>
    </Button>
  );
}
```

### 12. PriceTag компонент

Файл `src/shared/ui/PriceTag.tsx`:

```typescript
import { cn } from "@/core/lib/utils";

interface PriceTagProps {
  price: number;
  oldPrice?: number;
  className?: string;
}

export function formatPrice(price: number): string {
  return new Intl.NumberFormat("ru-RU", {
    style: "currency",
    currency: "RUB",
    minimumFractionDigits: 0,
    maximumFractionDigits: 0,
  }).format(price);
}

export function PriceTag({ price, oldPrice, className }: PriceTagProps) {
  const discount = oldPrice ? Math.round(((oldPrice - price) / oldPrice) * 100) : 0;

  return (
    <div className={cn("flex items-center gap-2", className)}>
      <span className="text-lg font-bold">{formatPrice(price)}</span>
      {oldPrice && (
        <>
          <span className="text-sm text-muted-foreground line-through">
            {formatPrice(oldPrice)}
          </span>
          <span className="rounded-sm bg-destructive/10 px-1.5 py-0.5 text-xs font-medium text-destructive">
            -{discount}%
          </span>
        </>
      )}
    </div>
  );
}
```

## Критерии готовности

- [ ] Проект инициализирован (Next.js + TypeScript + Tailwind)
- [ ] Все зависимости установлены
- [ ] Tailwind настроен с CSS-переменными для тёмной и светлой темы
- [ ] Шрифты подключены (Inter + Playfair Display)
- [ ] shadcn/ui инициализирован и все перечисленные компоненты установлены
- [ ] ThemeProvider + LenisProvider настроены в root layout
- [ ] Кастомные компоненты созданы: AnimatedSection, GlassCard, TiltCard, ThemeToggle, PriceTag
- [ ] Утилита cn() работает
- [ ] Проект запускается без ошибок (`npm run dev`)
- [ ] Тёмная и светлая тема переключаются корректно

## Зависимости от других задач
- **Нет зависимостей** — эта задача выполняется первой
- После выполнения: задачи 02-11 зависят от этого фундамента
