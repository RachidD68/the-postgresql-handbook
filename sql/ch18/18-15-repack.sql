-- Listing 18.15 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch18/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 18
REPACK vac_scratch;

SELECT pg_size_pretty(pg_relation_size('vac_scratch')) AS on_disk;

-- the online form tracks concurrent changes by primary key:
ALTER TABLE vac_scratch ADD PRIMARY KEY (id);
REPACK (CONCURRENTLY) vac_scratch;

DROP TABLE vac_scratch;
