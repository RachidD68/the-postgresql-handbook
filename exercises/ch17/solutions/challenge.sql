-- Solution to Exercise 17.3 — The PostgreSQL Handbook, Appendix D.
-- Run against: scripts/reset-to-chapter.ps1 -Chapter 17
-- Setup:       schema/migrations/090-ch17-security.sql
--              (mirrors the chapter's own role/grant/RLS listings)

-- Recreate the predecessor's damage:
GRANT ALL ON ALL TABLES IN SCHEMA lumina TO lumina_readonly;

-- The audit: every table, view, and materialized view crossed with every
-- table privilege there is. pg_class rather than pg_tables, because
-- GRANT ... ON ALL TABLES covers views too and pg_tables lists none.
SELECT c.relname, p.privilege
FROM pg_class AS c
CROSS JOIN unnest(ARRAY['SELECT', 'INSERT', 'UPDATE', 'DELETE',
                        'TRUNCATE', 'REFERENCES', 'TRIGGER', 'MAINTAIN'])
    AS p(privilege)
WHERE c.relnamespace = 'lumina'::regnamespace
  AND c.relkind IN ('r', 'p', 'v', 'm')
  AND has_table_privilege('lumina_readonly', c.oid, p.privilege)
ORDER BY c.relname, p.privilege;
-- 112 rows: all eight privileges on each of 14 relations (11 tables, both
-- views, the materialized view). A "readonly" role that can TRUNCATE the
-- audit trail.

-- The other place a grant hides: defaults for tables not created yet.
SELECT defaclrole::regrole          AS created_by,
       defaclnamespace::regnamespace AS in_schema,
       defaclobjtype                 AS kind,
       defaclacl                     AS grants
FROM pg_default_acl;
--  postgres | lumina | r | {lumina_app=arw/postgres}
-- One row, and it is listing 17.06's: lumina_app, as intended. Nothing for
-- lumina_readonly, so the damage stops at the tables that exist today.

-- The repair: rebuild the small truth instead of subtracting the large lie.
REVOKE ALL ON ALL TABLES IN SCHEMA lumina FROM lumina_readonly;
GRANT SELECT ON v_open_ticket, v_agent_workload TO lumina_readonly;

-- The proof: the same audit again.
SELECT c.relname, p.privilege
FROM pg_class AS c
CROSS JOIN unnest(ARRAY['SELECT', 'INSERT', 'UPDATE', 'DELETE',
                        'TRUNCATE', 'REFERENCES', 'TRIGGER', 'MAINTAIN'])
    AS p(privilege)
WHERE c.relnamespace = 'lumina'::regnamespace
  AND c.relkind IN ('r', 'p', 'v', 'm')
  AND has_table_privilege('lumina_readonly', c.oid, p.privilege)
ORDER BY c.relname, p.privilege;
-- Two rows, SELECT on v_agent_workload and SELECT on v_open_ticket.
-- The base tables are clean, and the two views are the role's whole world.
