// Конвертирует все MD-файлы инструкции в PDF (отдельные + объединённый).
// Запуск: node _build-pdf.mjs

import { mdToPdf } from 'md-to-pdf';
import { readdirSync, readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { join, basename } from 'node:path';

const ROOT = import.meta.dirname;
const OUT = join(ROOT, 'pdf');
mkdirSync(OUT, { recursive: true });

const files = readdirSync(ROOT)
  .filter(f => f.endsWith('.md'))
  .sort(); // README первый, потом 01..17 по порядку

console.log(`Найдено ${files.length} MD-файлов`);

const css = `
  @page { size: A4; margin: 20mm 18mm; }
  body {
    font-family: 'Segoe UI', 'Arial', sans-serif;
    font-size: 11pt;
    line-height: 1.55;
    color: #1a1a1a;
  }
  h1 { color: #FF6600; font-size: 22pt; border-bottom: 2px solid #FF6600; padding-bottom: 6px; margin-top: 0; }
  h2 { color: #FF6600; font-size: 16pt; margin-top: 22pt; }
  h3 { color: #444; font-size: 13pt; margin-top: 16pt; }
  h4 { color: #555; font-size: 11pt; }
  code {
    background: #f4f4f5; padding: 2px 5px; border-radius: 3px;
    font-family: 'Consolas', 'Courier New', monospace; font-size: 10pt;
  }
  pre {
    background: #f4f4f5; padding: 10px 12px; border-radius: 5px;
    border-left: 3px solid #FF6600; overflow-x: auto;
  }
  pre code { background: transparent; padding: 0; font-size: 9.5pt; }
  blockquote {
    border-left: 4px solid #FF6600; margin: 12pt 0; padding: 6pt 14pt;
    background: #fff7f0; color: #4a4a4a;
  }
  table { border-collapse: collapse; margin: 12pt 0; width: 100%; font-size: 10pt; }
  th, td { border: 1px solid #d4d4d8; padding: 6px 10px; text-align: left; vertical-align: top; }
  th { background: #FF6600; color: white; font-weight: 600; }
  tr:nth-child(even) td { background: #fafafa; }
  ul, ol { padding-left: 24px; }
  li { margin: 3px 0; }
  a { color: #FF6600; text-decoration: none; }
  hr { border: none; border-top: 1px solid #e4e4e7; margin: 18pt 0; }
  strong { color: #1a1a1a; }
`;

const pdfOptions = {
  format: 'A4',
  printBackground: true,
  margin: { top: '20mm', bottom: '20mm', left: '18mm', right: '18mm' },
};

/**
 * Заменяет ссылки на локальные `.md` файлы → `.pdf`, чтобы в PDF
 * перекрёстные ссылки между разделами работали (PDF-viewer открывает
 * соседний файл вместо несуществующего .md).
 * Внешние URL (http/https) и якоря (#xxx) не трогаем.
 */
function rewriteLinks(content) {
  return content.replace(
    /\]\((?!https?:\/\/|#)([^)]+)\.md(#[^)]*)?\)/g,
    (_match, path, hash) => `](${path}.pdf${hash ?? ''})`,
  );
}

// 1. Каждый MD → отдельный PDF
for (const f of files) {
  const src = join(ROOT, f);
  const dst = join(OUT, basename(f, '.md') + '.pdf');
  process.stdout.write(`  ${f} → pdf/${basename(dst)} ... `);
  try {
    const content = rewriteLinks(readFileSync(src, 'utf8'));
    await mdToPdf({ content }, { dest: dst, css, pdf_options: pdfOptions });
    console.log('OK');
  } catch (e) {
    console.log('FAIL', e.message);
  }
}

// 2. Объединённый PDF (один файл со всем содержимым)
console.log('\nСобираю объединённый PDF...');
let combined = '';
for (const f of files) {
  // В объединённом PDF ссылки на .md/.pdf не нужны — все разделы внутри.
  // Удалим их к простому тексту, иначе будут битые internal-anchors.
  const content = readFileSync(join(ROOT, f), 'utf8')
    .replace(/\]\((?!https?:\/\/|#)([^)]+)\.md\)/g, ']($1)');
  combined += content + '\n\n<div style="page-break-before: always;"></div>\n\n';
}
const tmpCombined = join(ROOT, '_combined-tmp.md');
writeFileSync(tmpCombined, combined, 'utf8');
const combinedDst = join(OUT, '00-ВСЯ-ИНСТРУКЦИЯ.pdf');
await mdToPdf({ path: tmpCombined }, { dest: combinedDst, css, pdf_options: pdfOptions });
console.log(`OK → pdf/00-ВСЯ-ИНСТРУКЦИЯ.pdf`);

// Удалим временный файл
import('node:fs').then(fs => fs.unlinkSync(tmpCombined));

console.log(`\n✅ Готово. Файлы в ${OUT}`);
