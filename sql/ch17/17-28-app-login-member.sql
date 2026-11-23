-- Listing 17.28 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch17/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 17
BEGIN;
CREATE ROLE lumina_api LOGIN;
GRANT lumina_app TO lumina_api;
ALTER ROLE lumina_api SET statement_timeout = '30s';
ROLLBACK;
