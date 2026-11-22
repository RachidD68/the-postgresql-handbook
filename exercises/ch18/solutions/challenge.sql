-- Solution to Exercise 18.3 — The PostgreSQL Handbook, Appendix D.
-- Run against: the containers of tools/ch18-pitr-drill.ps1 -NoPromote
-- (Shell exercise; commands below, findings as comments.)

-- 0. The drill, stopped before the promote. lumina-pitr-restore is paused
--    at the target time with 1,500 rows, and the volume lumina-pitr-backups
--    holds /backups/base (the base backup) and /backups/wal (the archive).
--      .\tools\ch18-pitr-drill.ps1 -NoPromote
--    $image below is the pinned image named in docker-compose.yml.

-- 1. Step 5 by hand: a new volume, filled by a one-off container.
--      docker run --rm -it -v lumina-pitr-mine:/var/lib/postgresql `
--          -v lumina-pitr-backups:/backups $image bash
--    and inside it:
--      mkdir -p $PGDATA && cp -a /backups/base/. $PGDATA/
--      echo "restore_command = 'cp /backups/wal/%f %p'" >> $PGDATA/postgresql.auto.conf
--      echo "recovery_target = 'immediate'" >> $PGDATA/postgresql.auto.conf
--      touch $PGDATA/recovery.signal
--      chown -R postgres:postgres /var/lib/postgresql && chmod 700 $PGDATA
--      exit

-- 2. A third server on that volume. It recovers as it starts.
--      docker run -d --name lumina-pitr-mine -e POSTGRES_PASSWORD=lumina `
--          -v lumina-pitr-mine:/var/lib/postgresql `
--          -v lumina-pitr-backups:/backups $image
--      docker exec lumina-pitr-mine psql -U postgres -c "SELECT count(*) FROM drill_ticket"
--    1000.
--    'immediate' ends recovery the moment the backup is consistent, so the
--    server holds what the base backup held: the 1,000 rows loaded before
--    it, and none of the 500 that existed only in the WAL. Its log says
--      LOG:  starting point-in-time recovery to earliest consistent point
--      LOG:  recovery stopping after reaching consistency
--      LOG:  pausing at the end of recovery
--    and it waits, read-only, exactly as the timed target did.

-- 3. No target at all: repeat 1 and 2 with another volume and name, leaving
--    out the recovery_target line.
--      SELECT count(*) FROM drill_ticket;                                 -- 0
--      SELECT pg_is_in_recovery(), pg_walfile_name(pg_current_wal_lsn());
--      f | 000000020000000000000005
--    Recovery replayed the whole archive, the DELETE included, ran out of
--    WAL, and promoted itself onto timeline 2 without pausing. A restore
--    with no target is a faithful copy of the mistake, already accepting
--    writes.

-- Three targets from one base backup: 1,000 rows (immediate), 1,500 (the
-- second before the DELETE), 0 (the end of the archive). Only a target
-- gives you the pause in which to count before you promote.

-- 4. Clean up your own pieces first; -Cleanup cannot remove a backups
--    volume that a container of yours still mounts.
--      docker rm -f -v lumina-pitr-mine
--      docker volume rm lumina-pitr-mine
--      .\tools\ch18-pitr-drill.ps1 -Cleanup
