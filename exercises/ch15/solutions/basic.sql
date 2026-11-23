-- Solution to Exercise 15.1 — The PostgreSQL Handbook, Appendix D.
-- Run against: scripts/reset-to-chapter.ps1 -Chapter 15

CREATE INDEX ticket_channel_idx ON ticket (channel);

EXPLAIN (COSTS OFF)
SELECT count(*) FROM ticket WHERE channel = 'phone';
--  Aggregate
--    ->  Index Only Scan using ticket_channel_idx on ticket
--          Index Cond: (channel = 'phone'::text)

EXPLAIN (COSTS OFF)
SELECT reference, subject FROM ticket WHERE channel = 'phone';
--  Index Scan using ticket_channel_idx on ticket
--    Index Cond: (channel = 'phone'::text)

-- The count never touches the heap, so it is an Index Only Scan; fetching
-- reference and subject needs the table, so the plan becomes a plain Index
-- Scan. The deciding property is selectivity: phone is 8,002 of 80,040
-- tickets (10%), email 32,019 (40%), and the more of the table a filter
-- matches, the less an index saves over reading everything. On the book's
-- settings both channels still take the index; Chapter 16 shows the
-- arithmetic that tips the choice.
