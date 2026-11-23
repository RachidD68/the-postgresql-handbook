-- Solution to Exercise 23.3 — The PostgreSQL Handbook, Appendix D.
-- Run against: scripts/reset-to-chapter.ps1 -Chapter 23
--              (needs pgvector: the companion container has it; on a
--              native install see Appendix A)
--
-- Recall@10 of sign bits against exact cosine search, with and without the
-- re-rank of Listing 23.21. Every scan here is exact because the planner
-- prefers a sequential scan at 200 rows. The id tiebreak only makes equal
-- distances repeatable; on a larger table hide the operator with + 0, as
-- Listing 23.19 does.

-- Ground truth, Listing 23.19's way: for each of fifty query articles, its
-- ten nearest OTHER articles by exact cosine distance.
CREATE TEMP TABLE truth AS
SELECT q.id AS query_id, n.id
FROM kb_article AS q
CROSS JOIN LATERAL (SELECT a.id
                    FROM kb_article AS a
                    WHERE a.id <> q.id
                    ORDER BY a.embedding <=> q.embedding, a.id
                    LIMIT 10) AS n
WHERE q.id <= 50;

-- The contender: $1 candidates by Hamming distance over sign bits, re-ranked
-- by the full vectors, ten kept. The candidate count is the parameter.
PREPARE recall_at_10 (int) AS
SELECT $1 AS candidates,
       round(count(r.id)::numeric / count(*), 3) AS recall
FROM truth
LEFT JOIN (SELECT q.id AS query_id, n.id
           FROM kb_article AS q
           CROSS JOIN LATERAL (
               SELECT c.id
               FROM (SELECT a.id, a.embedding
                     FROM kb_article AS a
                     WHERE a.id <> q.id
                     ORDER BY binary_quantize(a.embedding)
                              <~> binary_quantize(q.embedding), a.id
                     LIMIT $1) AS c
               ORDER BY c.embedding <=> q.embedding, c.id
               LIMIT 10) AS n
           WHERE q.id <= 50) AS r USING (query_id, id);

EXECUTE recall_at_10(10);   -- bits alone:        0.884
EXECUTE recall_at_10(20);   -- Listing 23.21's:   1.000
EXECUTE recall_at_10(11);   --                    0.966
EXECUTE recall_at_10(12);   -- the fewest at 1.0: 1.000

-- FINDINGS (real run, chapter state 23):
--
-- Ten candidates IS the bits-only answer. Re-ranking reorders a list and
-- cannot add to it, and recall@10 asks only which ten came back, not in
-- what order; so recall_at_10(10) measures the sign bits by themselves.
-- They find 442 of the 500 true neighbors: 0.884.
--
-- Twenty candidates, re-ranked, reach 1.000: every true neighbor the bits
-- ranked 11th to 20th is pulled back into the ten by the full vectors.
-- That is the whole case for the second pass, as one number.
--
-- Twelve candidates are already enough on this corpus (eleven give 0.966).
-- Do not carry that figure anywhere: the fixture's clusters are far tighter
-- than a real model's, and the over-fetch factor is a dial you set by
-- running exactly this measurement on your own vectors, as you set
-- ef_search in Listing 23.19.
