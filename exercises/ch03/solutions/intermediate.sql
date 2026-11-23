-- Solution to Exercise 3.2 — The PostgreSQL Handbook, Appendix D.
-- Run against: scripts/reset-to-chapter.ps1 -Chapter 3

-- The net first: nothing below is permanent until COMMIT.
BEGIN;

-- Step 1: SELECT with the intended WHERE. Northwind Traders is customer 2 —
-- the id, not the name, belongs in the WHERE.
SELECT reference, status
FROM ticket
WHERE customer_id = 2 AND status = 'closed';
-- One row: LUM-1012. Note the count: 1.

-- Step 2: the UPDATE with the identical WHERE, reporting before and after.
UPDATE ticket
SET status = 'open'
WHERE customer_id = 2 AND status = 'closed'
RETURNING reference, old.status AS was, new.status AS now;
-- LUM-1012 | closed | open, and the command tag: UPDATE 1.

-- Step 3: compare. SELECT saw 1 row; UPDATE touched 1 row. They match, so:
COMMIT;

-- Had the counts disagreed, the answer is ROLLBACK: the data changed between
-- the two statements (another writer got there first), and you no longer
-- know what your UPDATE did. Chapter 14 names the phenomenon (a race under
-- READ COMMITTED) and supplies the cures.
--
-- Two footnotes. A real reopen would also clear resolved_at and closed_at
-- in the same SET; the exercise keeps to status so the count is the only
-- thing to watch. And the change is committed, so LUM-1012 stays open until
-- the reset that opens Chapter 4.
