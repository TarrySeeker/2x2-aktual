-- ============================================================
-- 046_hero_cover_image.sql — добавить cover_image в hero
-- ============================================================
-- Правка клиента 2026-05-12: на десктопе справа от заголовка должна
-- быть картинка (фото примера работы). Управляется через CMS-блок Hero
-- (page_sections.hero.content.cover_image).
--
-- Дефолтная картинка — обложка работы vtb-rooftop-khm (крышная
-- вывеска ВТБ), берём её cover_url из portfolio_items.
--
-- Идемпотентно: jsonb_set перезапишет существующее значение.
-- ============================================================

UPDATE page_sections
SET content = jsonb_set(
  content,
  '{cover_image}',
  to_jsonb(COALESCE(
    (SELECT cover_url FROM portfolio_items WHERE slug = 'vtb-rooftop-khm' LIMIT 1),
    '/port/1.webp'
  ))
)
WHERE page_path = '/' AND section_key = 'hero';
