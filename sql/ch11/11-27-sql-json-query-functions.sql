-- Listing 11.27 — The PostgreSQL Handbook
-- Generated from Book/chapters/Ch11/render.js — DO NOT EDIT BY HAND
-- Requires: scripts/reset-to-chapter.ps1 -Chapter 11
SELECT reference,
       JSON_VALUE(custom_fields, '$.device.os')  AS as_text,
       JSON_QUERY(custom_fields, '$.device.os')  AS as_jsonb,
       JSON_VALUE(custom_fields, '$.device.os_version' RETURNING numeric) AS version,
       JSON_EXISTS(custom_fields, '$.po_number') AS has_po
FROM ticket
WHERE id IN (1, 4, 33)
ORDER BY reference;
