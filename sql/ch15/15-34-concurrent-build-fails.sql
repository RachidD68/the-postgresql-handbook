-- Listing 15.34 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch15/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 15
-- Intentionally fails with SQLSTATE 23505
CREATE UNIQUE INDEX CONCURRENTLY ticket_one_open_uq
    ON ticket (customer_id)
    WHERE status = 'open';
