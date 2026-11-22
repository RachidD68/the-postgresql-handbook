-- Listing 11.29 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch11/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 11
SELECT jt.line, jt.ref, jt.minutes, jt.tag
FROM JSON_TABLE(
         '[{"ref": "LUM-1004", "minutes": 25, "tags": ["billing", "mobile"]},
           {"ref": "LUM-1033", "minutes": 40, "tags": ["mobile"]},
           {"ref": "LUM-1036", "minutes": "n/a", "tags": []}]'::jsonb,
         '$[*]'
         COLUMNS (
             line    FOR ORDINALITY,
             ref     text PATH '$.ref',
             minutes int  PATH '$.minutes',
             NESTED PATH '$.tags[*]' COLUMNS (tag text PATH '$')
         )) AS jt
ORDER BY jt.line, jt.tag;
