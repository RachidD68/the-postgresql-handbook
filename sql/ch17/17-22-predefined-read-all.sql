-- Listing 17.22 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch17/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 17
BEGIN;
CREATE ROLE etl_reader NOLOGIN;
GRANT pg_read_all_data TO etl_reader;

SET ROLE etl_reader;
SELECT count(*) AS customers FROM customer;
SELECT count(*) AS tickets FROM ticket;
ROLLBACK;
