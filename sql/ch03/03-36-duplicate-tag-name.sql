-- Listing 3.36 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch03/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 3
-- Intentionally fails with SQLSTATE 23505
-- 'billing' has been tag 2 since the seed loaded.
INSERT INTO tag (name, description)
VALUES ('billing', 'Invoices, refunds, and payment methods');
