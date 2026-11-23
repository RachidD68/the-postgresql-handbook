-- Listing 23.32 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch23/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 23
-- Rolled back: the book ran this listing inside BEGIN ... ROLLBACK, and later
-- listings assume its changes were undone. Wrap it the same way to stay in step.
CREATE INDEX kb_article_billing_hnsw
    ON kb_article USING hnsw (embedding vector_cosine_ops)
    WHERE metadata @> '{"area": "billing"}';

EXPLAIN (COSTS OFF)
SELECT id, title
FROM kb_article
WHERE metadata @> '{"area": "billing"}'
ORDER BY embedding <=> (SELECT embedding
                        FROM kb_article
                        WHERE title LIKE 'Document feeder%'
                        ORDER BY id LIMIT 1)
LIMIT 5;
