-- Listing 15.21 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch15/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 15
CREATE INDEX ticket_custom_fields_path
    ON ticket USING gin (custom_fields jsonb_path_ops);

SELECT pg_size_pretty(pg_relation_size('ticket_custom_fields_gin'))  AS jsonb_ops,
       pg_size_pretty(pg_relation_size('ticket_custom_fields_path')) AS path_ops;

DROP INDEX ticket_custom_fields_path;
