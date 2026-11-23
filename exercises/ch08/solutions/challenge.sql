-- Solution to Exercise 8.3 — The PostgreSQL Handbook, Appendix D.
-- Run against: scripts/reset-to-chapter.ps1 -Chapter 8

-- percentile_cont returns double precision, and round(x, 1) wants numeric:
-- cast before rounding. The label needs priority::text, because a CASE
-- yields one type and 'ALL' is not a ticket_priority.
SELECT CASE WHEN GROUPING(t.priority) = 1 THEN 'ALL'
            ELSE t.priority::text
       END AS priority,
       count(t.resolution_minutes) AS resolved,
       round(avg(t.resolution_minutes), 1) AS mean,
       round(percentile_cont(0.5) WITHIN GROUP
                 (ORDER BY t.resolution_minutes)::numeric, 1) AS median,
       round(percentile_cont(0.9) WITHIN GROUP
                 (ORDER BY t.resolution_minutes)::numeric, 1) AS p90
FROM ticket AS t
GROUP BY ROLLUP (t.priority)
ORDER BY GROUPING(t.priority), t.priority;

--  priority | resolved |  mean  | median |  p90
--  low      |        6 | 1571.5 | 1214.5 | 3435.0
--  normal   |       10 | 3030.4 | 2895.5 | 5571.1
--  high     |        6 | 3946.7 | 4537.5 | 6163.0
--  urgent   |        4 | 1779.8 |  397.0 | 4509.9
--  ALL      |       26 | 2712.8 | 1545.5 | 6016.5
--
-- The mean that says least is urgent's: its four tickets took 106, 272, 522
-- and 6,219 minutes, so one ticket puts the mean at 1,779.8 while the typical
-- urgent ticket closes in 397. The same ticket is what pulls the p90 up to
-- 4,509.9.
--
-- The t. in ORDER BY ... t.priority matters: bare priority would name the
-- text label in the SELECT list and sort alphabetically.
--
-- The ALL row: a total count is the sum of the counts, and a total mean can
-- be rebuilt from counts and means, but no arithmetic on four medians gives
-- the median of the 26 tickets. The line-up has to be made again over the
-- raw rows, and ROLLUP does that: it aggregates every grouping set from the
-- rows, never from the other groups' answers.
