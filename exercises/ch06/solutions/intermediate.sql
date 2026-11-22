-- Solution to Exercise 6.2 — The PostgreSQL Handbook, Appendix D.
-- Run against: scripts/reset-to-chapter.ps1 -Chapter 6

-- Listing 06-17's pattern with a priority where the agent was. The whole
-- experiment sits inside a transaction that is rolled back, so the scratch
-- table leaves no trace.
BEGIN;
CREATE EXTENSION IF NOT EXISTS btree_gist;

CREATE TABLE sla_window (
    priority               ticket_priority NOT NULL,
    in_force               tstzrange NOT NULL,
    first_response_minutes integer NOT NULL,
    CONSTRAINT sla_window_no_overlap
        EXCLUDE USING gist (priority WITH =, in_force WITH &&)
);

INSERT INTO sla_window (priority, in_force, first_response_minutes)
VALUES ('urgent', '[2026-01-01 00:00+00, 2026-02-01 00:00+00)', 30),
       ('urgent', '[2026-02-01 00:00+00,)', 15),  -- back to back, open-ended
       ('high',   '[2026-01-15 00:00+00,)', 60);  -- another priority
-- INSERT 0 3. January's window ends at the instant February's begins, and
-- half-open ranges share no instant; the 'high' window overlaps both, but
-- only rows with an EQUAL priority are compared.

-- The March change, inserted the naive way:
-- expect-error 23P01
INSERT INTO sla_window (priority, in_force, first_response_minutes)
VALUES ('urgent', '[2026-03-01 00:00+00,)', 10);
-- ERROR:  conflicting key value violates exclusion constraint
--         "sla_window_no_overlap"             (SQLSTATE 23P01)
-- DETAIL: Key (priority, in_force)=(urgent, ["2026-03-01 00:00:00+00",))
--         conflicts with existing key
--         (priority, in_force)=(urgent, ["2026-02-01 00:00:00+00",)).
--
-- February's window has no upper bound, so it is in force at every later
-- instant, March included. The constraint is doing its job: scheduling the
-- change means closing the open window first (an UPDATE that gives it an
-- upper bound of March 1), then inserting the new one, in one transaction.

ROLLBACK;

-- To let another table reference "the window in force" with a foreign key,
-- declare the same rule as a temporal key instead (PostgreSQL 18 and later):
--     PRIMARY KEY (priority, in_force WITHOUT OVERLAPS)
-- It is the same GiST-backed exclusion underneath, promoted to a key that a
-- FOREIGN KEY (..., PERIOD ...) may reference.
