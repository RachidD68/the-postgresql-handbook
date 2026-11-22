-- Solution to Exercise 16.2 — The PostgreSQL Handbook, Appendix D.
-- Run against: scripts/reset-to-chapter.ps1 -Chapter 16

-- Team 2 owns 40,021 of the 80,040 tickets; team 1 has 24,012, team 3 16,007.
PREPARE tickets_by_team (bigint) AS
SELECT subject FROM ticket WHERE team_id = $1;

-- Runs one to five: custom plans, each with the value in its Index Cond.
EXPLAIN (COSTS OFF) EXECUTE tickets_by_team(2);
EXPLAIN (COSTS OFF) EXECUTE tickets_by_team(2);
EXPLAIN (COSTS OFF) EXECUTE tickets_by_team(2);
EXPLAIN (COSTS OFF) EXECUTE tickets_by_team(2);
EXPLAIN (COSTS OFF) EXECUTE tickets_by_team(2);
--  Index Scan using ticket_team_idx on ticket
--    Index Cond: (team_id = '2'::bigint)

-- Run six: the Index Cond now reads (team_id = $1). A generic plan.
EXPLAIN (COSTS OFF) EXECUTE tickets_by_team(2);

SELECT name, generic_plans, custom_plans
FROM pg_prepared_statements;
--  tickets_by_team |             1 |            5

DEALLOCATE tickets_by_team;

-- The same statement, fed the smallest team instead.
PREPARE tickets_by_team (bigint) AS
SELECT subject FROM ticket WHERE team_id = $1;

EXPLAIN (COSTS OFF) EXECUTE tickets_by_team(3);
EXPLAIN (COSTS OFF) EXECUTE tickets_by_team(3);
EXPLAIN (COSTS OFF) EXECUTE tickets_by_team(3);
EXPLAIN (COSTS OFF) EXECUTE tickets_by_team(3);
EXPLAIN (COSTS OFF) EXECUTE tickets_by_team(3);
EXPLAIN (COSTS OFF) EXECUTE tickets_by_team(3);
--  Index Cond: (team_id = '3'::bigint), all six times.

SELECT name, generic_plans, custom_plans
FROM pg_prepared_statements;
--  tickets_by_team |             0 |            6

DEALLOCATE tickets_by_team;

-- Why. After five custom plans, plan_cache_mode = auto builds the generic
-- plan and compares its estimated cost with the average of those five.
-- The generic plan cannot know the value, so it is priced for an average
-- team: a third of the table, 26,680 rows. Against team 2's 40,021 rows
-- that looks cheaper, and the generic plan takes over. Against team 3's
-- 16,007 it looks dearer, and the statement keeps planning every execution.
-- The plan shape is the same either way here (one index, one path), so
-- nothing got slower. The lesson is that the switch depends on which values
-- happened to arrive first, and on a table where the generic plan is a
-- different shape, that is the difference between fast and slow.
