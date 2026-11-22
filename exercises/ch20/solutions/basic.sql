-- Solution to Exercise 20.1 — The PostgreSQL Handbook, Appendix D.
-- Run against: the db and replica services (docker compose --profile replica)
-- (Shell exercise; commands below, findings as comments.)

-- 1. A standby, then the failover:
--      .\tools\ch20-failover-drill.ps1 -Step setup
--      .\tools\ch20-failover-drill.ps1 -Step failover
--    The standby is promoted and writes WAL file 00000002...: timeline 2.

-- 2. Your own write, on the server that is the primary now:
--      docker compose exec replica psql -U postgres -d lumina -c "UPDATE lumina.ticket SET subject = 'Written to the new primary' WHERE id = 2"
--    UPDATE 1

-- 3. The old primary returns, takes the script's write to ticket 1, and is
--    rewound:
--      .\tools\ch20-failover-drill.ps1 -Step rejoin
--    pg_rewind: servers diverged at WAL location 0/1A132590 on timeline 1
--    pg_rewind: need to copy 55 MB (total source directory size is 250 MB)

-- 4. Both subjects, read on db (now a standby):
--      docker compose exec db psql -U postgres -d lumina -c "SELECT pg_is_in_recovery(), id, subject FROM lumina.ticket WHERE id IN (1, 2) ORDER BY id"
--       pg_is_in_recovery | id |             subject
--      -------------------+----+----------------------------------
--       t                 |  1 | API returns 429 for batch export
--       t                 |  2 | Written to the new primary

-- 5. The planned switch back, and the same query once more:
--      .\tools\ch20-failover-drill.ps1 -Step failback
--    Same two subjects, pg_is_in_recovery now f, WAL file 00000003...

-- Ticket 2's write survived both moves: it was made on the promoted server,
-- on timeline 2, and the old primary received it when it rejoined as a
-- standby. Ticket 1's write is gone. The old primary accepted it on
-- timeline 1 AFTER the standby had forked off to timeline 2, so no other
-- server ever had it, and pg_rewind wound the data directory back to the
-- fork and threw away everything past it.

-- What allowed it: nothing fenced the old primary. It started up still
-- believing it was in charge and took the write without complaint, and it
-- would have taken a client's just as readily (db is first in the host
-- list of listing 20.09). Keeping a returning primary from accepting
-- writes is the part of failover the drill leaves out and Patroni's leader
-- lease supplies. The failback lost nothing because it was planned: the
-- primary was stopped cleanly and shipped its last WAL before it exited.
