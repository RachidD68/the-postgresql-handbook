-- Listing 13.20 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch13/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 13
-- Intentionally fails with SQLSTATE 42P17
CREATE INDEX ticket_created_day_idx ON ticket ((created_at::date));
