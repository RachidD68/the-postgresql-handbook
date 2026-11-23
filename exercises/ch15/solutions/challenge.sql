-- Solution to Exercise 15.3 — The PostgreSQL Handbook, Appendix D.
-- Run against: scripts/reset-to-chapter.ps1 -Chapter 15

-- Cure one, alone: the operator class from Listing 15.17.
CREATE INDEX ticket_reference_pattern_idx
    ON ticket (reference text_pattern_ops);

EXPLAIN (COSTS OFF)
SELECT id FROM ticket WHERE reference LIKE 'LUM-4210%';
--  Index Scan using ticket_reference_pattern_idx on ticket
--    Index Cond: ((reference ~>=~ 'LUM-4210'::text) AND (reference ~<~ 'LUM-4211'::text))
-- The prefix is served, through the ~>=~ and ~<~ operators.

EXPLAIN (COSTS OFF)
SELECT id FROM ticket
WHERE reference COLLATE "C" >= 'LUM-4210'
  AND reference COLLATE "C" <  'LUM-4211';
--  Seq Scan on ticket
-- The same rows asked for as a range: text_pattern_ops does not answer the
-- ordinary >= and <, in any collation.

EXPLAIN (COSTS OFF)
SELECT reference FROM ticket ORDER BY reference COLLATE "C" LIMIT 3;
--  Limit -> ... Sort -> Index Only Scan using ticket_reference_pattern_idx
-- A Sort node: the index is read end to end as a narrow copy of the column,
-- and its order is not one ORDER BY can ask for.

SELECT pg_size_pretty(pg_relation_size('ticket_reference_pattern_idx'));
-- 2488 kB

DROP INDEX ticket_reference_pattern_idx;

-- Cure two, alone: the same B-tree declared with the C collation.
CREATE INDEX ticket_reference_c_idx ON ticket (reference COLLATE "C");

EXPLAIN (COSTS OFF)
SELECT id FROM ticket WHERE reference LIKE 'LUM-4210%';

EXPLAIN (COSTS OFF)
SELECT id FROM ticket
WHERE reference COLLATE "C" >= 'LUM-4210'
  AND reference COLLATE "C" <  'LUM-4211';

EXPLAIN (COSTS OFF)
SELECT reference FROM ticket ORDER BY reference COLLATE "C" LIMIT 3;
--  Index Scan using ticket_reference_c_idx   (the prefix)
--  Index Scan using ticket_reference_c_idx   (the range)
--  Limit -> Index Only Scan using ticket_reference_c_idx   (no Sort)

SELECT pg_size_pretty(pg_relation_size('ticket_reference_c_idx'));
-- 2488 kB, the same: both trees hold the same keys in the same byte order.

DROP INDEX ticket_reference_c_idx;

-- The grid: text_pattern_ops serves one question of the three, COLLATE "C"
-- serves all three, at the same size and the same write cost. Ship the
-- COLLATE "C" index. Neither replaces ticket_reference_key, the UNIQUE
-- constraint's index: it enforces the rule, and it is still the only one
-- that serves ORDER BY reference in the database's own collation.
