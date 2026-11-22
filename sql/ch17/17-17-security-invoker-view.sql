-- Listing 17.17 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch17/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 17
BEGIN;
GRANT SELECT ON v_open_ticket TO lumina_app;
SET ROLE lumina_app;
SET app.customer_id = '1';

SELECT count(*) AS own_open FROM ticket WHERE status = 'open';
SELECT count(*) AS through_view FROM v_open_ticket;

RESET ROLE;
ALTER VIEW v_open_ticket SET (security_invoker = true);
SET ROLE lumina_app;

SELECT count(*) AS through_view FROM v_open_ticket;
ROLLBACK;
