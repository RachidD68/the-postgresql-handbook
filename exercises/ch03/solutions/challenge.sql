-- Solution to Exercise 3.3 — The PostgreSQL Handbook, Appendix D.
-- Run against: scripts/reset-to-chapter.ps1 -Chapter 3

-- First run. The WHERE on the action keeps an identical description from
-- being rewritten; old.description is NULL for a row that was inserted.
INSERT INTO tag (name, description)
VALUES
    ('sso',     'Single sign-on setup and failures'),
    ('refund',  'Refunds, credits, and their status'),
    ('mobile',  'iOS and Android apps'),
    ('sandbox', 'Test accounts and sandbox data')
ON CONFLICT (name) DO UPDATE
SET description = EXCLUDED.description
WHERE tag.description <> EXCLUDED.description
RETURNING id, name, old.description AS was;
-- INSERT 0 3: sso inserted as 21, refund (tag 4) updated, sandbox inserted
-- as 24. mobile matched the table already and is not in the grid.

-- Second run: the same statement, and nothing left to do.
INSERT INTO tag (name, description)
VALUES
    ('sso',     'Single sign-on setup and failures'),
    ('refund',  'Refunds, credits, and their status'),
    ('mobile',  'iOS and Android apps'),
    ('sandbox', 'Test accounts and sandbox data')
ON CONFLICT (name) DO UPDATE
SET description = EXCLUDED.description
WHERE tag.description <> EXCLUDED.description
RETURNING id, name, old.description AS was;
-- INSERT 0 0, and an empty grid.

INSERT INTO tag (name, description)
VALUES ('audit-log', 'Who changed what, and when')
RETURNING id, name;
-- 29, in a table of 23 tags. The first run drew 21 to 24, one id per
-- proposed row: refund spent 22 and mobile spent 23 before their conflicts
-- were found. The second run spent 25 to 28 on four rows that all existed.
-- An id is drawn before the conflict check, and a sequence never takes a
-- number back.
