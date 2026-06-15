// Удаляет все межфайловые ссылки из MD-инструкций.
// Паттерн: [текст](XX-...md) или [текст](README.md) → «Название раздела»
// Также вырезает финальные блоки "## Что дальше" целиком (там одна сплошная ссылка).
//
// Внешние URL (http/https) и ссылки на якоря (#xxx) НЕ ТРОГАЕМ.

import { readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

const ROOT = import.meta.dirname;

// Маппинг slug → читаемое название (для замены ссылок).
const TITLES = {
  'README': 'README',
  '01-ВХОД-В-АДМИНКУ': 'Вход в админку',
  '02-ДАШБОРД': 'Дашборд',
  '03-ЗАЯВКИ': 'Заявки',
  '04-ПОРТФОЛИО': 'Портфолио',
  '05-УСЛУГИ': 'Услуги',
  '06-БЛОГ': 'Блог',
  '08-АКЦИИ-И-ПРОМОКОДЫ': 'Акции и промокоды',
  '09-ГЛАВНАЯ-И-КОНТЕНТ': 'Главная и контент',
  '10-СТРАНИЦЫ-И-ТЕКСТЫ': 'Страницы и тексты',
  '11-КОМАНДА': 'Команда',
  '12-МЕНЮ-САЙТА': 'Меню сайта',
  '13-SEO-И-ПОИСК': 'SEO и поиск',
  '14-БЕЗОПАСНОСТЬ': 'Безопасность',
  '15-НАСТРОЙКИ-САЙТА': 'Настройки сайта',
  '16-ВОПРОСЫ-И-ОТВЕТЫ': 'Вопросы и ответы',
  '17-СЛОВАРЬ': 'Словарь',
};

const files = readdirSync(ROOT).filter(f => f.endsWith('.md')).sort();

let totalReplaced = 0;
let totalBlocks = 0;

for (const f of files) {
  const path = join(ROOT, f);
  let content = readFileSync(path, 'utf8');
  const before = content;

  // 1. Удаляем блок "## Что дальше" до конца файла.
  //    Блок начинается с заголовка и идёт до конца — там одна одинокая ссылка.
  const dalseMatch = content.match(/\n+##\s+Что дальше\s*\n[\s\S]*$/);
  if (dalseMatch) {
    content = content.replace(/\n+##\s+Что дальше\s*\n[\s\S]*$/, '\n');
    totalBlocks++;
  }

  // 2. Заменяем inline-ссылки на .md → текст в кавычках.
  //    [text](XX-NAME.md) или [text](XX-NAME.md#anchor) → «Название»
  content = content.replace(
    /\[[^\]]+\]\(([A-ZА-Я0-9-]+)\.md(?:#[^)]*)?\)/g,
    (match, slug) => {
      const title = TITLES[slug];
      if (!title) {
        console.warn(`  ⚠ Нет title для slug "${slug}" в ${f}`);
        return match;
      }
      totalReplaced++;
      return `«${title}»`;
    },
  );

  // 3. Чистка артефактов: подряд идущие пустые строки (3+) → 2 пустые.
  content = content.replace(/\n{4,}/g, '\n\n\n');

  if (content !== before) {
    writeFileSync(path, content, 'utf8');
    console.log(`✓ ${f}`);
  }
}

console.log(`\nГотово: заменено ${totalReplaced} inline-ссылок, удалено ${totalBlocks} блоков "Что дальше"`);
