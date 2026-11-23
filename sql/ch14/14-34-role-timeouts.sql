-- Listing 14.34 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch14/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 14
BEGIN;

CREATE ROLE lumina_api LOGIN;
ALTER ROLE lumina_api SET statement_timeout = '30s';
ALTER ROLE lumina_api SET idle_in_transaction_session_timeout = '60s';

SELECT rolname, rolconfig FROM pg_roles WHERE rolname = 'lumina_api';

ROLLBACK;
