-- Solution to Exercise 13.3 — The PostgreSQL Handbook, Appendix D.
-- Run against: scripts/reset-to-chapter.ps1 -Chapter 13

CREATE TABLE team_open_count (
    team_id       bigint PRIMARY KEY,
    open_tickets  bigint NOT NULL
);

-- Seed from the truth:
INSERT INTO team_open_count (team_id, open_tickets)
SELECT tm.id, count(t.id) FILTER (WHERE t.status = 'open')
FROM team AS tm
LEFT JOIN ticket AS t ON t.team_id = tm.id
GROUP BY tm.id;

-- One function, set-based: open tickets leave with old_rows and arrive with
-- new_rows, so a status flip and a team transfer are the same two arms.
-- TG_OP keeps each arm away from a transition table its trigger lacks.
CREATE FUNCTION maintain_team_open_count()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    IF TG_OP IN ('UPDATE', 'DELETE') THEN
        UPDATE team_open_count AS c
        SET open_tickets = c.open_tickets - d.n
        FROM (SELECT team_id, count(*) AS n
              FROM old_rows
              WHERE status = 'open'
              GROUP BY team_id) AS d
        WHERE c.team_id = d.team_id;
    END IF;
    IF TG_OP IN ('INSERT', 'UPDATE') THEN
        UPDATE team_open_count AS c
        SET open_tickets = c.open_tickets + d.n
        FROM (SELECT team_id, count(*) AS n
              FROM new_rows
              WHERE status = 'open'
              GROUP BY team_id) AS d
        WHERE c.team_id = d.team_id;
    END IF;
    RETURN NULL;
END;
$$;

-- A trigger with transition tables takes exactly one event: three bindings.
CREATE TRIGGER ticket_team_open_count_ins
    AFTER INSERT ON ticket
    REFERENCING NEW TABLE AS new_rows
    FOR EACH STATEMENT
    EXECUTE FUNCTION maintain_team_open_count();

CREATE TRIGGER ticket_team_open_count_upd
    AFTER UPDATE ON ticket
    REFERENCING OLD TABLE AS old_rows NEW TABLE AS new_rows
    FOR EACH STATEMENT
    EXECUTE FUNCTION maintain_team_open_count();

CREATE TRIGGER ticket_team_open_count_del
    AFTER DELETE ON ticket
    REFERENCING OLD TABLE AS old_rows
    FOR EACH STATEMENT
    EXECUTE FUNCTION maintain_team_open_count();

-- Prove it tracks two status flips. The first is a bulk one: every open
-- ticket of team 2 in a single statement, a single trigger call.
SELECT team_id, open_tickets FROM team_open_count ORDER BY team_id;

UPDATE ticket SET status = 'waiting_on_customer'
WHERE team_id = 2 AND status = 'open';
SELECT team_id, open_tickets FROM team_open_count ORDER BY team_id;

UPDATE ticket SET status = 'open'
WHERE reference = 'LUM-1036';
SELECT team_id, open_tickets FROM team_open_count ORDER BY team_id;

-- Cross-check against recomputing:
SELECT tm.id, count(t.id) FILTER (WHERE t.status = 'open') AS open_tickets
FROM team AS tm
LEFT JOIN ticket AS t ON t.team_id = tm.id
GROUP BY tm.id
ORDER BY tm.id;

-- The argument this chapter armed: this is derived state you can recompute
-- with one GROUP BY, so it should be a view until that view is PROVEN too
-- slow — and proven means Chapter 16 numbers, not vibes. The trigger version
-- wins only when the count is read vastly more often than tickets change
-- AND the recompute is measurably too slow at read time. Its price is a hot
-- row: every statement that opens or closes a ticket updates its team's one
-- counter row, so concurrent writers on the same team wait on each other
-- until the first commits (Chapter 14), on every ticket write, forever.
