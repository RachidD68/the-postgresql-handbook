-- Solution to Exercise 19.3 — The PostgreSQL Handbook, Appendix D.
-- Run against: scripts/reset-to-chapter.ps1 -Chapter 19
-- Design only — wrapped in a rolled-back transaction to prove it compiles.

BEGIN;

-- LIKE copies Chapter 2's columns (with their defaults, the identity and
-- the two generated columns) but none of ticket's constraints or indexes,
-- which is the point: both of its identities have to be declared again,
-- widened by the partition key.
CREATE TABLE ticket_regional (
    LIKE ticket INCLUDING DEFAULTS INCLUDING IDENTITY INCLUDING GENERATED,
    region text NOT NULL,
    PRIMARY KEY (id, region),
    UNIQUE (reference, region)
) PARTITION BY LIST (region);

CREATE TABLE ticket_eu   PARTITION OF ticket_regional FOR VALUES IN ('eu');
CREATE TABLE ticket_us   PARTITION OF ticket_regional FOR VALUES IN ('us');
CREATE TABLE ticket_apac PARTITION OF ticket_regional FOR VALUES IN ('apac');
-- Deliberately NO DEFAULT partition: an unknown region should fail loudly,
-- because "EU data separable on demand" means DETACH PARTITION ticket_eu —
-- clean only if nothing EU-shaped can hide anywhere else.

-- The fan-out: a child table can no longer reference a ticket by id alone.
CREATE TABLE comment_regional (
    id            bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    ticket_id     bigint NOT NULL,
    ticket_region text NOT NULL,
    FOREIGN KEY (ticket_id, ticket_region)
        REFERENCES ticket_regional (id, region)
);

-- expect-error 42830
ALTER TABLE comment_regional
    ADD FOREIGN KEY (ticket_id) REFERENCES ticket_regional (id);
-- ERROR:  there is no unique constraint matching given keys for referenced
--         table "ticket_regional"

ROLLBACK;

-- The four sentences:
-- 1. UNIQUE (reference, region) no longer promises global uniqueness —
--    the same reference could exist once per region and the database
--    would shrug. Chapter 6's ticket_open_duplicate_guard pays the same
--    tax: re-created here it must become (customer_id, subject, region),
--    so it too guards per region only.
-- 2. One restoration: a small UNPARTITIONED reference registry
--    (reference text PRIMARY KEY) that every ticket insert writes
--    through; an application-level allocator is the other route.
-- 3. The cost: one extra insert (and its lock) on every ticket, plus a
--    new failure mode you now own. No free lunch; there is a menu.
-- 4. The primary key is now (id, region), and a foreign key must reference
--    a whole unique key. Every table that points at ticket (ticket_comment,
--    ticket_event, ticket_tag, attachment) needs a region column of its
--    own, kept equal to its ticket's, and every join to ticket gains a
--    column. This is the cost that reshapes the data model.
