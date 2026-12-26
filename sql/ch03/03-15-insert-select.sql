-- Listing 3.15 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch03/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 3
-- Rolled back: the book ran this listing inside BEGIN ... ROLLBACK, and later
-- listings assume its changes were undone. Wrap it the same way to stay in step.
CREATE TABLE scratch_urgent (
    reference  text NOT NULL,
    subject    text NOT NULL
);

INSERT INTO scratch_urgent (reference, subject)
SELECT reference, subject
FROM ticket
WHERE priority = 'urgent';

SELECT reference, subject FROM scratch_urgent;
