-- Solution to Exercise 10.2 — The PostgreSQL Handbook, Appendix D.
-- Run against: scripts/reset-to-chapter.ps1 -Chapter 10

-- Listing 10-19's first step, then all three numberings side by side.
-- ROW_NUMBER needs the id tiebreak to be repeatable; RANK and DENSE_RANK
-- must not have it, or nothing would ever tie.
WITH agent_months AS (
    SELECT date_trunc('month', t.resolved_at)::date AS month_of,
           a.id, a.full_name, count(*) AS resolved
    FROM ticket AS t
    JOIN agent AS a ON a.id = t.assigned_agent_id
    WHERE t.resolved_at IS NOT NULL
    GROUP BY month_of, a.id
),
placed AS (
    SELECT month_of, full_name, resolved,
           row_number() OVER (PARTITION BY month_of
                              ORDER BY resolved DESC, id) AS by_row_number,
           rank()       OVER m AS by_rank,
           dense_rank() OVER m AS by_dense_rank
    FROM agent_months
    WINDOW m AS (PARTITION BY month_of ORDER BY resolved DESC)
)
SELECT month_of,
       count(*) FILTER (WHERE by_row_number <= 2) AS row_number_keeps,
       count(*) FILTER (WHERE by_rank <= 2)       AS rank_keeps,
       count(*) FILTER (WHERE by_dense_rank <= 2) AS dense_rank_keeps
FROM placed
GROUP BY month_of
ORDER BY month_of;

--   month_of  | row_number_keeps | rank_keeps | dense_rank_keeps
--  2025-11-01 |                2 |          3 |                6
--  2025-12-01 |                2 |          4 |                4
--
-- To see who is behind each count, replace the final SELECT with
--     SELECT * FROM placed ORDER BY month_of, by_row_number;
--
--   ROW_NUMBER: exactly two rows a month. In November that is Priya Nair
--     and Sofia Ramos but not Amara Diallo, who resolved as many (three
--     each); the id decided.
--   RANK: the top two agents. November's three-way tie fills the podium
--     (the next rank is 4); December has a winner and three agents tied
--     for second.
--   DENSE_RANK: everyone holding one of the two best results, however many
--     share them. In November that is all six agents.
