-- Solution to Exercise 17.3 — The PostgreSQL Handbook, Appendix D.
-- Run against: scripts/reset-to-chapter.ps1 -Chapter 17,
--              then the chapter's own role/grant/RLS listings
--              (mirrored by schema/migrations/090-ch17-security.sql).

-- Recreate the predecessor's damage:
GRANT ALL ON ALL TABLES IN SCHEMA lumina TO lumina_readonly;

-- The audit: every table, view, and materialized view crossed with every
-- privilege of interest. pg_class rather than pg_tables, because
-- GRANT ... ON ALL TABLES covers views too and pg_tables lists none.
SELECT c.relname, p.privilege
FROM pg_class AS c
CROSS JOIN unnest(ARRAY['SELECT', 'INSERT', 'UPDATE', 'DELETE'])
    AS p(privilege)
WHERE c.relnamespace = 'lumina'::regnamespace
  AND c.relkind IN ('r', 'p', 'v', 'm')
  AND has_table_privilege('lumina_readonly', c.oid, p.privilege)
ORDER BY c.relname, p.privilege;
-- All four privileges on every base table, both views, and the
-- materialized view — a "readonly" role that can DELETE the audit trail.

-- The repair: rebuild the small truth instead of subtracting the large lie.
REVOKE ALL ON ALL TABLES IN SCHEMA lumina FROM lumina_readonly;
GRANT SELECT ON v_open_ticket, v_agent_workload TO lumina_readonly;

-- Re-run the audit: two rows, SELECT on v_agent_workload and v_open_ticket.
-- The base tables are clean, and the two views are the role's whole world.
