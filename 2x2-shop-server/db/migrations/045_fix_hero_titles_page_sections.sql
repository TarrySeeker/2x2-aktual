-- ============================================================
-- 045_fix_hero_titles_page_sections.sql — \n в page_sections.hero.titles
-- ============================================================
-- Миграция 040 обновила homepage_sections.hero, но Hero на главной
-- читается из page_sections (page_path='/', section_key='hero',
-- content_type='home_hero') — см. components/sections/HeroSection.tsx.
--
-- Без \n внутри title логика рендера в HeroSectionClient (split('\n'))
-- возвращает 1 элемент → вся фраза одним span с text-brand-orange.
-- С \n — получается 2-3 строки, и вторая (index === 1) рендерится
-- text-brand-dark (чёрная).
--
-- Идемпотентно: jsonb_set перезапишет любое значение.
-- ============================================================

UPDATE page_sections
SET content = jsonb_set(
  content,
  '{titles}',
  '["Региональный оператор\nнаружной рекламы\nХМАО и ЯНАО", "Мы создаём рекламу,\nкоторую замечают"]'::jsonb
)
WHERE page_path = '/' AND section_key = 'hero';
