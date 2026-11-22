-- Listing 14.19 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch14/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 14
-- [A]
BEGIN;
INSERT INTO tag (name, description) VALUES ('vip', 'from session A')
ON CONFLICT (name) DO UPDATE SET description = EXCLUDED.description;

-- [B] blocks
INSERT INTO tag (name, description) VALUES ('vip', 'from session B')
ON CONFLICT (name) DO UPDATE SET description = EXCLUDED.description;

-- [A]
COMMIT;

-- [B] resumes

-- [A]
SELECT name, description FROM tag WHERE name = 'vip';

-- [A]
DELETE FROM tag WHERE name = 'vip';
