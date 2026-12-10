-- 04_tokens.sql
-- Reference numbers inside descriptions: every run of 3+ digits, leading zeros removed.
--   'Receipt INV-1041 Harlow Joinery' -> 1041      'FP HARLOW JOINERY INV 1041' -> 1041
--   'CHQ 100214'                      -> 100214    'CARD SETTLEMENT 05NOV'      -> (none: only 2 digits)
-- Method: a recursive CTE splits each description into characters, a running count of non-digits
-- gives every digit run its own group number (gaps-and-islands), then the runs are glued back together.

DROP VIEW IF EXISTS line_token;
CREATE VIEW line_token AS
WITH RECURSIVE chars(side, line_id, pos, ch, txt) AS (
  SELECT 'B', id, 1, substr(description, 1, 1), description FROM bank_line
  UNION ALL
  SELECT 'L', id, 1, substr(description, 1, 1), description FROM ledger_line
  UNION ALL
  SELECT side, line_id, pos + 1, substr(txt, pos + 1, 1), txt
  FROM chars WHERE pos < length(txt)
),
islands AS (
  SELECT side, line_id, pos, ch,
         ch GLOB '[0-9]' AS is_digit,
         SUM(CASE WHEN ch GLOB '[0-9]' THEN 0 ELSE 1 END)
           OVER (PARTITION BY side, line_id ORDER BY pos) AS grp
  FROM chars
)
SELECT side, line_id, token FROM (
  SELECT side, line_id, ltrim(group_concat(ch, ''), '0') AS token, count(*) AS n_digits
  FROM (SELECT * FROM islands WHERE is_digit ORDER BY side, line_id, pos)   -- ordered input keeps digits in sequence
  GROUP BY side, line_id, grp
)
WHERE n_digits >= 3 AND token <> '';
