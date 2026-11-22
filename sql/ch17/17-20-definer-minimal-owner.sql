-- Listing 17.20 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch17/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 17
BEGIN;
CREATE ROLE ticket_reader NOLOGIN;
GRANT USAGE ON SCHEMA lumina TO ticket_reader;
GRANT SELECT ON ticket TO ticket_reader;
CREATE POLICY definer_read ON ticket FOR SELECT TO ticket_reader USING (true);
ALTER FUNCTION fn_my_tickets() OWNER TO ticket_reader;

ALTER DEFAULT PRIVILEGES REVOKE EXECUTE ON FUNCTIONS FROM PUBLIC;

GRANT EXECUTE ON FUNCTION fn_my_tickets() TO lumina_readonly;
SET ROLE lumina_readonly;
SET app.customer_id = '1';
SELECT count(*) AS my_tickets FROM fn_my_tickets();
ROLLBACK;
