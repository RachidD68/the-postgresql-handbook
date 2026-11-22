-- Solution to Exercise 12.1 — The PostgreSQL Handbook, Appendix D.
-- Run against: scripts/reset-to-chapter.ps1 -Chapter 12
-- Setup:       sql/ch12/12-15-the-search-column.sql
--              (the chapter's search_tsv column and GIN index)

-- Lowercase, strip everything but letters and digits, guard the empty
-- string, append :* and compile once in the FROM.
SELECT t.reference, t.subject
FROM ticket AS t,
     to_tsquery('english',
                NULLIF(regexp_replace(lower('Webh!'), '[^a-z0-9]', '', 'g'), '')
                || ':*') AS q
WHERE t.search_tsv @@ q
ORDER BY t.reference;

-- Two tickets: LUM-1006 and LUM-1028, both about webhooks.

-- The input !!! cleans down to the empty string. NULLIF turns that into
-- NULL, NULL || ':*' is NULL, and a NULL tsquery matches nothing: no rows,
-- no error.
SELECT t.reference, t.subject
FROM ticket AS t,
     to_tsquery('english',
                NULLIF(regexp_replace(lower('!!!'), '[^a-z0-9]', '', 'g'), '')
                || ':*') AS q
WHERE t.search_tsv @@ q
ORDER BY t.reference;

-- Unguarded, to_tsquery('english', '!!!:*') or to_tsquery('english', ':*')
-- stops with 42601, syntax error in tsquery.
