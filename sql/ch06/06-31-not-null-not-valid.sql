-- Listing 6.31 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch06/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 6
BEGIN;
ALTER TABLE ticket
    ADD CONSTRAINT ticket_satisfaction_not_null
        NOT NULL satisfaction NOT VALID;
ROLLBACK;  -- the rule is still wrong for Lumina; only the mechanics are right
