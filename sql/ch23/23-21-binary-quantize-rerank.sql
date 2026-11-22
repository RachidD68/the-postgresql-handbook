-- Listing 23.21 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch23/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 23
SELECT pg_column_size(embedding) AS vector_bytes,
       pg_column_size(embedding::halfvec(768)) AS halfvec_bytes,
       pg_column_size(binary_quantize(embedding)) AS bit_bytes
FROM kb_article
WHERE id = 33;

SELECT embedding AS qv
FROM kb_article
WHERE title LIKE 'Document feeder%'
ORDER BY id LIMIT 1 \gset

SELECT id, title, hamming, round(distance::numeric, 4) AS distance
FROM (SELECT id, title,
             binary_quantize(embedding) <~> binary_quantize(:'qv'::vector) AS hamming,
             embedding <=> :'qv'::vector AS distance
      FROM kb_article
      ORDER BY hamming, id
      LIMIT 20) AS candidates
ORDER BY distance
LIMIT 5;
