-- Solution to Exercise 23.2 — The PostgreSQL Handbook, Appendix D.
-- Run against: scripts/reset-to-chapter.ps1 -Chapter 23
--              (needs pgvector: the companion container has it; on a
--              native install see Appendix A)

-- The scanner question's query vector, exactly as Listing 23.24 obtained it:
SELECT embedding AS qv
FROM kb_article
WHERE title LIKE 'Document feeder%'
ORDER BY id LIMIT 1 \gset

-- Semantic search, restricted to articles distilled from team 1's tickets.
-- A view, so the same statement can run three times below; psql writes the
-- query vector into the view's definition as a literal.
CREATE TEMP VIEW team1_search AS
SELECT kb.id, kb.title,
       round((kb.embedding <=> :'qv'::vector)::numeric, 3) AS distance
FROM kb_article AS kb
JOIN ticket AS t ON t.id = kb.ticket_id
WHERE t.team_id = 1
ORDER BY kb.embedding <=> :'qv'::vector
LIMIT 5;

-- 1. As the planner prefers it: five rows.
SELECT id, title, distance FROM team1_search;

BEGIN;
SET LOCAL enable_seqscan = off;     -- diagnostic only, as Listing 23.30:
SET LOCAL enable_bitmapscan = off;  -- leave the planner nothing but the HNSW
SET LOCAL hnsw.iterative_scan = off;  -- the default before pgvector 1.0

-- 2. Forced through the graph: three rows, though team 1 owns twenty articles.
SELECT id, title, distance FROM team1_search;

SET LOCAL hnsw.iterative_scan = strict_order;

-- 3. The walk resumes until LIMIT is met: five rows again.
SELECT id, title, distance FROM team1_search;
COMMIT;

-- What happened to the query's shape: almost nothing — a Chapter 7 join
-- and a WHERE slid in beside the ORDER BY ... LIMIT, so the filter and
-- the ranking run in one statement. That is the chapter's promised payoff: no
-- second system to keep in sync.
--
-- What the three runs show: the planner picks ONE access path. Unforced,
-- at 200 rows, it joins and filters first and sorts the twenty survivors
-- exactly, so LIMIT 5 is honored. Walking the HNSW instead, it collects
-- about ef_search (40) candidates and filters afterward: only three of
-- those forty belong to team 1, and three rows come back with no error.
-- hnsw.iterative_scan repairs it by resuming the walk. On a corpus large
-- enough that the planner chooses the graph by itself, run 2 is what your
-- users get on pgvector 0.8 unless you set it; 1.0 turns it on by default.
--
-- The inner join also dropped every article whose ticket_id is
-- NULL (133 of the 200: general knowledge distilled from no ticket).
-- Decide whether that is a feature before your users decide for you — a
-- LEFT JOIN with "t.team_id = 1 OR kb.ticket_id IS NULL" is the other
-- defensible answer.
