-- Solution to Exercise 11.2 — The PostgreSQL Handbook, Appendix D.
-- Run against: scripts/reset-to-chapter.ps1 -Chapter 11

-- Listing 11.29's payload plus the LUM-9999 entry, one row per entry.
-- No NESTED PATH, so no fan-out; the LEFT JOIN keeps the unknown reference.
SELECT jt.ref, t.id AS ticket_id, jt.minutes,
       CASE WHEN t.id IS NULL THEN 'unknown ticket'
            WHEN jt.minutes IS NULL THEN 'bad minutes'
            ELSE 'import'
       END AS verdict
FROM JSON_TABLE(
         '[{"ref": "LUM-1004", "minutes": 25, "tags": ["billing", "mobile"]},
           {"ref": "LUM-1033", "minutes": 40, "tags": ["mobile"]},
           {"ref": "LUM-1036", "minutes": "n/a", "tags": []},
           {"ref": "LUM-9999", "minutes": 15, "tags": []}]'::jsonb,
         '$[*]'
         COLUMNS (
             line    FOR ORDINALITY,
             ref     text PATH '$.ref',
             minutes int  PATH '$.minutes'
         )) AS jt
LEFT JOIN ticket AS t ON t.reference = jt.ref
ORDER BY jt.line;

-- Four rows: LUM-1004 and LUM-1033 import, LUM-1036 has bad minutes ("n/a"
-- arrived as NULL), and LUM-9999 found no ticket. The import itself is this
-- query with WHERE t.id IS NOT NULL AND jt.minutes IS NOT NULL, under an
-- INSERT ... SELECT.
