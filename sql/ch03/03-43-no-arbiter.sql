-- Listing 3.43 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch03/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 3
-- Intentionally fails with SQLSTATE 42P10
-- Nothing declares descriptions unique, so nothing can arbitrate.
INSERT INTO tag (name, description)
VALUES ('printer', 'Print layouts and printer-friendly views')
ON CONFLICT (description) DO NOTHING;
