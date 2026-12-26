-- Listing 23.30 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch23/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 23
SELECT embedding AS qv
FROM kb_article
WHERE title LIKE 'Document feeder%'
ORDER BY id LIMIT 1 \gset

BEGIN;
SET LOCAL enable_seqscan = off;     -- diagnostic only: leave the
SET LOCAL enable_bitmapscan = off;  -- planner nothing but the HNSW
SET LOCAL hnsw.iterative_scan = off;  -- the 0.8.x default, spelled out

SELECT id, title,
       round((embedding <=> :'qv'::vector)::numeric, 4) AS distance
FROM kb_article
WHERE metadata @> '{"area": "billing"}'
ORDER BY embedding <=> :'qv'::vector
LIMIT 5;

SET LOCAL hnsw.iterative_scan = strict_order;

SELECT id, title,
       round((embedding <=> :'qv'::vector)::numeric, 4) AS distance
FROM kb_article
WHERE metadata @> '{"area": "billing"}'
ORDER BY embedding <=> :'qv'::vector
LIMIT 5;
COMMIT;
