#!/usr/bin/env python3
"""Собирает 6 md-файлов документации 2х2 в один PDF."""
import re
import markdown
from pathlib import Path

DOC_DIR = Path("/root/claude-project/2x2/2x2-doc")
OUT_HTML = DOC_DIR / "2x2-документация.html"

FILES = [
    ("README.md", "Введение"),
    ("01-обзор-и-архитектура.md", None),
    ("02-база-данных.md", None),
    ("03-приложение-и-маршруты.md", None),
    ("04-справочник-api.md", None),
    ("05-авторизация-и-роли.md", None),
    ("06-cms-и-контент.md", None),
    ("07-интеграции.md", None),
    ("08-локальный-запуск.md", None),
    ("09-эксплуатация-и-деплой.md", None),
    ("10-папка-1clin.md", None),
]

def strip_internal_links(text: str) -> str:
    """Превращает markdown-ссылки на другие .md-файлы в обычный текст
    (внутри единого PDF файловые ссылки не работают)."""
    # [текст](xxx.md) или [текст](xxx.md#anchor) -> текст
    return re.sub(r"\[([^\]]+)\]\((?:\./)?[^)]*\.md(?:#[^)]*)?\)", r"\1", text)

md_ext = ["tables", "fenced_code", "toc", "sane_lists", "nl2br"]

sections_html = []
for idx, (fname, _) in enumerate(FILES):
    raw = (DOC_DIR / fname).read_text(encoding="utf-8")
    raw = strip_internal_links(raw)
    html = markdown.markdown(raw, extensions=md_ext)
    page_break = ' style="page-break-before: always;"' if idx > 0 else ""
    sections_html.append(f'<section{page_break}>\n{html}\n</section>')

body = "\n".join(sections_html)

CSS = """
@page { size: A4; margin: 18mm 16mm; }
* { box-sizing: border-box; }
body {
  font-family: "DejaVu Sans", "Liberation Sans", sans-serif;
  font-size: 10.5pt; line-height: 1.5; color: #1a1a1a; max-width: 100%;
}
h1 { font-size: 20pt; color: #c2410c; border-bottom: 3px solid #ea580c;
     padding-bottom: 6px; margin-top: 0; }
h2 { font-size: 15pt; color: #9a3412; margin-top: 22px;
     border-bottom: 1px solid #fdba74; padding-bottom: 3px; }
h3 { font-size: 12.5pt; color: #7c2d12; margin-top: 16px; }
p, li { font-size: 10.5pt; }
code { font-family: "DejaVu Sans Mono", "Liberation Mono", monospace;
       background: #f3f4f6; padding: 1px 4px; border-radius: 3px; font-size: 9pt; }
pre { background: #1e293b; color: #e2e8f0; padding: 10px 12px; border-radius: 6px;
      overflow-x: auto; font-size: 8.5pt; line-height: 1.4; }
pre code { background: none; color: inherit; padding: 0; }
table { border-collapse: collapse; width: 100%; margin: 10px 0; font-size: 9pt; }
th, td { border: 1px solid #d1d5db; padding: 5px 7px; text-align: left;
         vertical-align: top; }
th { background: #fff7ed; color: #9a3412; font-weight: 600; }
tr:nth-child(even) td { background: #fafafa; }
blockquote { border-left: 4px solid #ea580c; background: #fff7ed; margin: 10px 0;
             padding: 6px 12px; color: #44403c; }
a { color: #c2410c; text-decoration: none; }
section { page-break-inside: auto; }
hr { border: none; border-top: 1px solid #e5e7eb; margin: 18px 0; }
ul, ol { padding-left: 22px; }
"""

COVER = """
<div style="page-break-after: always; text-align: center; padding-top: 80mm;">
  <div style="font-size: 46pt; font-weight: 800; color: #ea580c; letter-spacing: 2px;">2&times;2</div>
  <div style="font-size: 22pt; color: #9a3412; margin-top: 10px;">Документация проекта</div>
  <div style="font-size: 13pt; color: #57534e; margin-top: 8px;">Сайт и админ-панель рекламного агентства</div>
  <div style="height: 3px; background: #ea580c; width: 60mm; margin: 24px auto;"></div>
  <div style="font-size: 11pt; color: #78716c;">Вводная документация для разработчика</div>
  <div style="font-size: 10pt; color: #a8a29e; margin-top: 60mm;">
     Составлено по исходному коду с production-сервера (ra2x2.ru)<br>и папке спецификаций 1clin &middot; 2026-06-15
  </div>
</div>
"""

full = f"""<!DOCTYPE html>
<html lang="ru"><head><meta charset="utf-8">
<title>2x2 — Документация проекта</title>
<style>{CSS}</style></head>
<body>{COVER}{body}</body></html>"""

OUT_HTML.write_text(full, encoding="utf-8")
print(f"HTML собран: {OUT_HTML} ({len(full)} байт)")
