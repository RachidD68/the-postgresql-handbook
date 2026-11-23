-- Listing 6.15 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch06/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 6
-- Rolled back: the book ran this listing inside BEGIN ... ROLLBACK, and later
-- listings assume its changes were undone. Wrap it the same way to stay in step.
INSERT INTO ticket (reference, customer_id, team_id, subject, body,
                    status, priority, channel, created_at)
VALUES ('LUM-9999', 4, 2, 'Data export stuck at 90 percent', 'Filing it again!',
        'open', 'high', 'web', '2026-01-15 09:40:00+00')
ON CONFLICT (customer_id, subject) WHERE status = 'open'
DO UPDATE SET priority = 'urgent'
RETURNING reference, priority;
