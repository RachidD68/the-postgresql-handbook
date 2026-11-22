-- Solution to Exercise 17.2 — The PostgreSQL Handbook, Appendix D.
-- Run against: scripts/reset-to-chapter.ps1 -Chapter 17
-- Setup:       schema/migrations/090-ch17-security.sql
--              (mirrors the chapter's own role/grant/RLS listings)

BEGIN;
GRANT SELECT ON v_agent_workload TO lumina_app;
SET ROLE lumina_app;
SET app.customer_id = '1';

-- The leak: tenant 1's own tickets, then everybody's through the view.
SELECT count(*) AS own_assigned FROM ticket WHERE assigned_agent_id IS NOT NULL;
SELECT sum(assigned_ever) AS through_view FROM v_agent_workload;

RESET ROLE;
ALTER VIEW v_agent_workload SET (security_invoker = true);
SET ROLE lumina_app;

-- The fix: the view now reads ticket as its caller, policies included.
SELECT sum(assigned_ever) AS through_view FROM v_agent_workload;

-- The price: the reporting role has no rights of its own to read with.
RESET ROLE;
SET ROLE lumina_readonly;
-- expect-error 42501
SELECT sum(assigned_ever) AS through_view FROM v_agent_workload;
ROLLBACK;

-- Measured: own_assigned 170; through_view 79,178 before the ALTER VIEW and
-- 170 after it. Then lumina_readonly gets
--   ERROR:  permission denied for table agent     (42501)
-- A view reads its tables as its OWNER by default. That is what lets
-- lumina_readonly use a view over tables it cannot touch, and it is also
-- what let tenant 1 read past its own policy. security_invoker swaps the
-- owner's rights for the caller's: the right trade for the application role,
-- which has its own grants and its own policy, and fatal for the reporting
-- role, which has neither. One view cannot serve both audiences. Give the
-- application its own view with security_invoker set, and leave the
-- reporting view as it is. The ROLLBACK does exactly that here.
