-- Solution to Exercise 14.3 — The PostgreSQL Handbook, Appendix D.
-- Run against: scripts/reset-to-chapter.ps1 -Chapter 14
-- Setup:       sql/ch14/14-21-the-queue-table.sql
--              (a fresh queue, as the exercise asks: reset first, then
--              Listing 14.21 creates the fifty queued jobs)

-- CLAIM: its own transaction, committed before any work happens.
BEGIN;
WITH claimed AS (
    UPDATE ticket_job
    SET job_state = 'running',
        locked_at = '2026-01-15 09:00:00+00',
        locked_by = 'worker-d'
    WHERE id IN (SELECT id
                 FROM ticket_job
                 WHERE job_state = 'queued'
                   AND run_after <= '2026-01-15 09:00:00+00'
                 ORDER BY id
                 FOR UPDATE SKIP LOCKED
                 LIMIT 3)
    RETURNING id, job_kind
)
SELECT id, job_kind FROM claimed ORDER BY id;
-- Claims jobs 1, 2, 3 — all fifty seed jobs have run_after at or before
-- the book's "today", so the three lowest ids win.
COMMIT;

-- WORK: simulated.
SELECT pg_sleep(0.1);

-- COMPLETE: two done, one failed and re-queued ten minutes out.
UPDATE ticket_job
SET job_state = 'done', locked_by = NULL, locked_at = NULL
WHERE id IN (1, 2);

UPDATE ticket_job
SET job_state = 'queued',
    attempts  = attempts + 1,
    run_after = '2026-01-15 09:10:00+00',
    locked_by = NULL, locked_at = NULL
WHERE id = 3;

SELECT id, job_state, attempts, run_after
FROM ticket_job
WHERE id IN (1, 2, 3)
ORDER BY id;

-- The design question. Both designs are sound, and each bills you
-- differently.
--
-- Claim-and-hold does the work inside the claiming transaction and gets
-- crash recovery for free: a dead worker's transaction rolls back and its
-- jobs are claimable again at once, unmarked and unharmed. The price is
-- that the row locks and the transaction live as long as the work does
-- (the long-transaction warning), and anything the job did outside the
-- database, an email or an API call, is not rolled back and runs again on
-- the retry.
--
-- Claim-then-commit keeps the transaction to milliseconds, which is why
-- this worker commits before work of unknown length begins. It obliges two
-- things. The first is a janitor sweep, because a crash now leaves a job
-- marked 'running' that nothing else will release:
--   UPDATE ticket_job
--   SET job_state = 'queued', locked_by = NULL, locked_at = NULL
--   WHERE job_state = 'running'
--     AND locked_at < now() - interval '10 minutes';
-- The second is work that is safe to run twice, because the sweep can also
-- re-queue a job whose worker was only slow.
