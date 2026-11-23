-- Listing 11.31 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch11/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 11
-- Rolled back: the book ran this listing inside BEGIN ... ROLLBACK, and later
-- listings assume its changes were undone. Wrap it the same way to stay in step.
UPDATE ticket
SET custom_fields = jsonb_set(custom_fields, '{status}', '"resolvd"')
WHERE reference = 'LUM-1001';

SELECT reference,
       status                    AS real_status,
       custom_fields->>'status'  AS shadow_status
FROM ticket
WHERE reference = 'LUM-1001';
