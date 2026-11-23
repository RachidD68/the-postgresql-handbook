-- Listing 3.3 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch03/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 3
-- Rolled back: the book ran this listing inside BEGIN ... ROLLBACK, and later
-- listings assume its changes were undone. Wrap it the same way to stay in step.
INSERT INTO tag (name, description)
VALUES
    ('sso',      'Single sign-on and identity-provider setup'),
    ('sandbox',  'Test and staging environment requests'),
    ('training', 'Requests for a walkthrough or workshop');
