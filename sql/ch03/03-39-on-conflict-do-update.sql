-- Listing 3.39 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch03/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 3
-- Rolled back: the book ran this listing inside BEGIN ... ROLLBACK, and later
-- listings assume its changes were undone. Wrap it the same way to stay in step.
INSERT INTO tag (name, description)
VALUES
    ('refund',     'Refunds, credits, and their status'),
    ('chargeback', 'Card payments disputed through the bank')
ON CONFLICT (name) DO UPDATE
SET description = EXCLUDED.description
RETURNING id, name, old.description AS was, new.description AS now;
