-- Solution to Exercise 4.2 — The PostgreSQL Handbook, Appendix D.
-- Run against: scripts/reset-to-chapter.ps1 -Chapter 4

-- Filter first, deduplicate second: WHERE runs before DISTINCT ON picks
-- each customer's winner.
SELECT DISTINCT ON (customer_id)
       customer_id, reference, created_at
FROM ticket
WHERE status IN ('open', 'waiting_on_customer')
ORDER BY customer_id, created_at DESC;

-- Eleven rows (customer 3 has nothing open or waiting). Reading the grid:
-- customer 9's LUM-1028 is the oldest row at 2025-12-22. Its status is
-- waiting_on_customer: it has sat since December because the next move is
-- the customer's, not ours.
--
-- The grid does not show who has waited longest overall. DISTINCT ON kept
-- each customer's newest ticket, so customer 7's older LUM-1025 (2025-12-16)
-- lost to LUM-1037 before you ever saw it. To ask that question instead,
-- sort by created_at ASC and each customer's oldest ticket wins.
