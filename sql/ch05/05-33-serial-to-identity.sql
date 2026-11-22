-- Listing 5.33 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch05/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 5
CREATE TABLE legacy_note (id serial PRIMARY KEY, body text NOT NULL);
INSERT INTO legacy_note (body) VALUES ('first'), ('second'), ('third');

SELECT data_type, column_default,
       pg_get_serial_sequence('legacy_note', 'id') AS owned_sequence
FROM information_schema.columns
WHERE table_name = 'legacy_note' AND column_name = 'id';

-- Convert: detach the default, drop the sequence, attach an identity,
-- then move the identity's own sequence past the highest id in use.
ALTER TABLE legacy_note ALTER COLUMN id DROP DEFAULT;
DROP SEQUENCE legacy_note_id_seq;
ALTER TABLE legacy_note ALTER COLUMN id ADD GENERATED ALWAYS AS IDENTITY;
SELECT setval(pg_get_serial_sequence('legacy_note', 'id'), max(id))
FROM legacy_note;

INSERT INTO legacy_note (body) VALUES ('fourth') RETURNING id, body;
DROP TABLE legacy_note;
