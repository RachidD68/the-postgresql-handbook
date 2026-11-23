-- Solution to Exercise 14.2 — The PostgreSQL Handbook, Appendix D.
-- Run against: scripts/reset-to-chapter.ps1 -Chapter 14
--
-- A two-connection solution, marked like the chapter's own listings: run the
-- [A] steps in one psql window and the [B] steps in another, in this order,
-- or hand the file to tools/run-two-conn.py.

-- [A]
BEGIN;
SELECT count(*) AS open_tickets FROM ticket WHERE status = 'open';

-- [B] expect-error 55P03
BEGIN;
SET LOCAL lock_timeout = '500ms';
ALTER TABLE ticket ADD COLUMN escalated_at timestamptz;

-- [B]
ROLLBACK;

-- [A]
COMMIT;

-- [B]
BEGIN;
SET LOCAL lock_timeout = '500ms';
ALTER TABLE ticket ADD COLUMN escalated_at timestamptz;
COMMIT;

-- [B]
SHOW lock_timeout;

-- [B]
ALTER TABLE ticket DROP COLUMN escalated_at;

-- The first attempt waits half a second behind A's ACCESS SHARE lock and
-- gives up with 55P03 (lock_not_available). That error aborts B's
-- transaction, so the retry starts with ROLLBACK and a fresh BEGIN. Once A
-- commits, the same three statements go through. SHOW answers 0: SET LOCAL
-- ended with each transaction, and nothing else this session does inherits
-- a half-second limit. The final DROP COLUMN puts ticket back the way
-- later chapters expect it.
--
-- The timeout that would have removed A without anyone's help is
-- idle_in_transaction_session_timeout: A was idle inside an open
-- transaction, and that setting ends such a session with 25P03.
