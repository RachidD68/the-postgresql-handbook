-- Listing 23.23 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch23/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 23
CREATE TABLE kb_reembed AS
SELECT id, title, embedding, embedding_model FROM kb_article;

-- 1. Expand: nullable columns, a metadata-only change.
ALTER TABLE kb_reembed
    ADD COLUMN embedding_v2 vector(384),
    ADD COLUMN embedding_model_v2 text;

-- 2. Backfill one batch. Repeat until it reports UPDATE 0.
UPDATE kb_reembed
SET embedding_v2 = subvector(embedding, 1, 384)::vector(384),
    embedding_model_v2 = 'book-fixture-det-v1-384'
WHERE id IN (SELECT id
             FROM kb_reembed
             WHERE embedding_v2 IS NULL
             ORDER BY id
             LIMIT 1000);

-- 3. Index the finished column without blocking writes.
CREATE INDEX CONCURRENTLY kb_reembed_v2_hnsw
    ON kb_reembed USING hnsw (embedding_v2 vector_cosine_ops);

-- 4. Deploy the code that reads and writes the new pair. Then contract.
ALTER TABLE kb_reembed
    DROP COLUMN embedding,
    DROP COLUMN embedding_model;

DROP TABLE kb_reembed;  -- the scratch copy has done its job
