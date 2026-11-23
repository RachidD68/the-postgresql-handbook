-- Solution to Exercise 12.2 — The PostgreSQL Handbook, Appendix D.
-- Run against: scripts/reset-to-chapter.ps1 -Chapter 12

-- Way 1: the threshold spelled out in the WHERE.
SELECT full_name,
       round(similarity(full_name, 'Dimitri Volkof')::numeric, 3) AS score
FROM agent
WHERE similarity(full_name, 'Dimitri Volkof') > 0.35
ORDER BY score DESC;

-- Way 2: the threshold set once for the session, then the % operator.
SET pg_trgm.similarity_threshold = 0.35;

SELECT full_name
FROM agent
WHERE full_name % 'Dimitri Volkof';

-- Both return exactly one agent: Dmitri Volkov, at 0.526.

-- The surname alone scores 0.31 against the full name: under the bar.
SELECT full_name
FROM agent
WHERE full_name % 'Volkof';

-- No rows. Distance has no threshold, so it always answers:
SELECT full_name,
       round((full_name <-> 'Volkof')::numeric, 2) AS distance
FROM agent
ORDER BY full_name <-> 'Volkof', full_name
LIMIT 3;

RESET pg_trgm.similarity_threshold;

-- Dmitri Volkov at 0.69, then two agents at 1.00: nothing in common with
-- the input at all, listed only because LIMIT asked for three.
--
-- The WHERE version is explicit per query; the SET version moves the
-- threshold out of the query text (use SET LOCAL inside the transaction
-- behind a pooler, for the reason Chapter 20 gives), and it is what the
-- trigram INDEX path serves, since % is indexable and similarity() > x is
-- not.
