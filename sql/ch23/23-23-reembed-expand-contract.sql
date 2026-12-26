-- Listing 23.23 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch23/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 23
CREATE TABLE kb_reembed (
    id               bigint PRIMARY KEY,
    title            text NOT NULL,
    embedding        vector(768) NOT NULL,
    embedding_model  text NOT NULL
);

INSERT INTO kb_reembed
SELECT id, title, embedding, embedding_model FROM kb_article;

-- 1. Expand: nullable columns, a metadata-only change.
ALTER TABLE kb_reembed
    ADD COLUMN embedding_v2 vector(384),
    ADD COLUMN embedding_model_v2 text;

-- 2. Deploy dual writes: every INSERT and edit fills both pairs.

-- 3. Backfill the older rows, one batch. Repeat until UPDATE 0.
UPDATE kb_reembed
SET embedding_v2 = subvector(embedding, 1, 384)::vector(384),
    embedding_model_v2 = 'book-fixture-det-v1-384'
WHERE embedding_v2 IS NULL  -- again: an edit may have filled it meanwhile
  AND id IN (SELECT id
             FROM kb_reembed
             WHERE embedding_v2 IS NULL
             ORDER BY id
             LIMIT 1000);

-- 4. Index the finished column without blocking writes.
CREATE INDEX CONCURRENTLY kb_reembed_v2_hnsw
    ON kb_reembed USING hnsw (embedding_v2 vector_cosine_ops);

-- 5. Deploy readers that search the new pair.

-- 6. Relax the old pair, so that writers can stop sending it.
ALTER TABLE kb_reembed
    ALTER COLUMN embedding DROP NOT NULL,
    ALTER COLUMN embedding_model DROP NOT NULL;

-- 7. Deploy writers that send only the new pair.

-- 8. Contract: drop the old pair, and its index with it.
ALTER TABLE kb_reembed
    DROP COLUMN embedding,
    DROP COLUMN embedding_model;

-- 9. The new pair is now the only one, so make it mandatory.
ALTER TABLE kb_reembed
    ALTER COLUMN embedding_v2 SET NOT NULL,
    ALTER COLUMN embedding_model_v2 SET NOT NULL;

DROP TABLE kb_reembed;  -- the scratch copy has done its job
