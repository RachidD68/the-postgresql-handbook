-- Listing 23.19 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch23/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 23
CREATE TEMP TABLE kb_blend AS
SELECT row_number() OVER (ORDER BY a.id, b.id) AS id,
       (a.embedding + b.embedding)::vector(768) AS embedding
FROM kb_article AS a
JOIN kb_article AS b ON b.id BETWEEN a.id AND a.id + 49;

CREATE INDEX kb_blend_hnsw ON kb_blend
    USING hnsw (embedding vector_cosine_ops) WITH (m = 4, ef_construction = 16);

-- Ground truth for 50 sample queries. The + 0 hides the distance
-- operator from the index, so this scan is exact.
CREATE TEMP TABLE truth AS
SELECT q.id AS query_id, n.id
FROM kb_article AS q
CROSS JOIN LATERAL (SELECT b.id
                    FROM kb_blend AS b
                    ORDER BY (b.embedding <=> q.embedding) + 0
                    LIMIT 10) AS n
WHERE q.id <= 50;

-- The same queries through the graph, joined to the truth.
CREATE TEMP VIEW recall_at_10 AS
SELECT current_setting('hnsw.ef_search') AS ef_search,
       round(count(ann.id)::numeric / count(*), 3) AS recall
FROM truth
LEFT JOIN (SELECT q.id AS query_id, n.id
           FROM kb_article AS q
           CROSS JOIN LATERAL (SELECT b.id
                               FROM kb_blend AS b
                               ORDER BY b.embedding <=> q.embedding
                               LIMIT 10) AS n
           WHERE q.id <= 50) AS ann USING (query_id, id);

BEGIN;
SET LOCAL hnsw.ef_search = 10;
SELECT ef_search, recall FROM recall_at_10;
SET LOCAL hnsw.ef_search = 40;
SELECT ef_search, recall FROM recall_at_10;
SET LOCAL hnsw.ef_search = 200;
SELECT ef_search, recall FROM recall_at_10;
COMMIT;
