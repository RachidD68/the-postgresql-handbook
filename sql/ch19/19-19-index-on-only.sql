-- Listing 19.19 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch19/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 19
CREATE INDEX event_part_ticket_idx ON ONLY ticket_event (ticket_id);

SELECT format('CREATE INDEX CONCURRENTLY %I ON %I (ticket_id)',
              c.relname || '_ticket_id_idx', c.relname),
       format('ALTER INDEX event_part_ticket_idx ATTACH PARTITION %I',
              c.relname || '_ticket_id_idx')
FROM pg_inherits AS i
JOIN pg_class AS c ON c.oid = i.inhrelid
WHERE i.inhparent = 'ticket_event'::regclass
ORDER BY c.relname \gexec
