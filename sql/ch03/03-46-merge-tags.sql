-- Listing 3.46 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch03/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 3
MERGE INTO tag AS t
USING (
    VALUES
        ('webhook', 'Outbound webhook delivery and retries'),
        ('webinar', 'Live training sessions')
) AS s (name, description)
ON t.name = s.name
WHEN MATCHED THEN
    UPDATE SET description = s.description
WHEN NOT MATCHED THEN
    INSERT (name, description)
    VALUES (s.name, s.description)
RETURNING merge_action(), t.id, t.name, t.description;
