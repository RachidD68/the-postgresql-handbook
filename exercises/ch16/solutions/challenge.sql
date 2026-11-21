-- Solution to Exercise 16.3 — The PostgreSQL Handbook, Appendix D.
-- Run against: scripts/reset-to-chapter.ps1 -Chapter 16

-- Page 1 (both paginations agree here):
WITH lb AS (
    SELECT a.full_name, count(t.resolution_minutes) AS resolved
    FROM agent AS a
    LEFT JOIN ticket AS t ON t.assigned_agent_id = a.id
    GROUP BY a.id, a.full_name
)
SELECT full_name, resolved
FROM lb
ORDER BY resolved DESC, full_name DESC
LIMIT 10;
-- Ends at (3080, 'Agent 13') — the keyset anchor.

-- Page 2, keyset: row-comparison against the last row actually served.
-- Works because both sort keys run the same direction (DESC, DESC).
WITH lb AS (
    SELECT a.full_name, count(t.resolution_minutes) AS resolved
    FROM agent AS a
    LEFT JOIN ticket AS t ON t.assigned_agent_id = a.id
    GROUP BY a.id, a.full_name
)
SELECT full_name, resolved
FROM lb
WHERE (resolved, full_name) < (3080, 'Agent 13')
ORDER BY resolved DESC, full_name DESC
LIMIT 10;
-- Starts at Agent 08 (3080).

-- Now shift the ground under both, without keeping the change:
BEGIN;

INSERT INTO ticket (reference, customer_id, assigned_agent_id, team_id,
                    subject, body, status, priority, channel,
                    created_at, first_response_at, resolved_at)
SELECT 'LUM-99999', 1, a.id, a.team_id,
       'Keyset pagination demo', 'Inserted inside a rolled-back transaction.',
       'resolved', 'normal', 'web',
       '2026-01-15 09:00:00+00', '2026-01-15 09:05:00+00',
       '2026-01-15 09:30:00+00'
FROM agent AS a
WHERE a.full_name = 'Agent 08';
-- Agent 08: 3080 -> 3081 resolved, jumping from page 2 into page 1.

-- Page 2 again, keyset (same anchor): begins at Agent 01 and repeats
-- nothing — but Agent 08 now sorts ABOVE the anchor, and it was not on
-- the page 1 the reader was already served, so no page will ever show
-- it: a gap. State the guarantee precisely, because it is narrower than
-- it first looks. Keyset anchors to the last row served rather than to a
-- row count, so it never duplicates, and it never skips a row that merely
-- arrived or left. A row whose own sort key moves back across the cursor
-- is the one case outside it.
WITH lb AS (
    SELECT a.full_name, count(t.resolution_minutes) AS resolved
    FROM agent AS a
    LEFT JOIN ticket AS t ON t.assigned_agent_id = a.id
    GROUP BY a.id, a.full_name
)
SELECT full_name, resolved
FROM lb
WHERE (resolved, full_name) < (3080, 'Agent 13')
ORDER BY resolved DESC, full_name DESC
LIMIT 10;

-- Page 2 again, OFFSET: begins with Agent 13 — a DUPLICATE. The reader saw
-- Agent 13 close page 1; OFFSET re-counts ten from the new top, and the
-- row that slid from rank 10 to 11 is served twice.
WITH lb AS (
    SELECT a.full_name, count(t.resolution_minutes) AS resolved
    FROM agent AS a
    LEFT JOIN ticket AS t ON t.assigned_agent_id = a.id
    GROUP BY a.id, a.full_name
)
SELECT full_name, resolved
FROM lb
ORDER BY resolved DESC, full_name DESC
OFFSET 10 LIMIT 10;

ROLLBACK;

-- Verdict: OFFSET duplicated and keyset gapped. Keyset anchors to the last
-- row the reader actually saw, so it cannot repeat a row; OFFSET anchors to
-- a row COUNT from the top, and the top just changed. Neither survives a
-- row whose sort key moves across the page boundary. (Mixed ASC/DESC sorts
-- need the expanded OR form — row comparison requires all keys to point
-- the same way.)
