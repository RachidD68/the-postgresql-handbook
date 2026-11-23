-- Listing 13.34 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch13/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 13
BEGIN;

ALTER TABLE ticket ADD COLUMN search_manual tsvector;

CREATE FUNCTION ticket_search_refresh()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    NEW.search_manual :=
        setweight(to_tsvector('english', coalesce(NEW.subject, '')), 'A') ||
        setweight(to_tsvector('english', coalesce(NEW.body, '')),    'B');
    RETURN NEW;
END;
$$;

CREATE TRIGGER ticket_search_refresh
    BEFORE INSERT OR UPDATE OF subject, body ON ticket
    FOR EACH ROW
    EXECUTE FUNCTION ticket_search_refresh();

UPDATE ticket SET subject = subject || ' (reopened)'
WHERE reference = 'LUM-1001';

SELECT reference,
       search_manual IS NOT NULL AS maintained,
       search_manual = search_tsv AS same_as_generated
FROM ticket
WHERE reference IN ('LUM-1001', 'LUM-1002')
ORDER BY reference;

ROLLBACK;
