-- 03_clean.sql
-- Raw text -> typed rows.
--   Dates:   DD/MM/YYYY (UK export) or YYYY-MM-DD -> YYYY-MM-DD, so date arithmetic and sorting work.
--   Amounts: '£1,250.00', '(615.40)', '-615.40' -> signed whole pence.
-- Blank rows, zero amounts and rows without a readable date are dropped.

DELETE FROM match_line;
DELETE FROM bank_line;
DELETE FROM ledger_line;

DROP VIEW IF EXISTS raw_parsed;
CREATE TEMP VIEW raw_parsed AS
WITH src AS (
  SELECT 'B' AS side, trim(txn_date) AS d, description, trim(amount) AS a FROM raw_bank
  UNION ALL
  SELECT 'L',         trim(txn_date),      description, trim(amount)      FROM raw_ledger
),
split AS (            -- positions of the two slashes in DD/MM/YYYY
  SELECT *, instr(d, '/') AS s1,
            instr(d, '/') + instr(substr(d, instr(d, '/') + 1), '/') AS s2
  FROM src
)
SELECT side,
       CASE
         WHEN s1 > 0 AND s2 > s1 THEN
           CASE WHEN length(substr(d, s2 + 1)) = 2 THEN '20' ELSE '' END || substr(d, s2 + 1)  -- 26 -> 2026
           || '-' || printf('%02d', CAST(substr(d, s1 + 1, s2 - s1 - 1) AS INTEGER))
           || '-' || printf('%02d', CAST(substr(d, 1, s1 - 1) AS INTEGER))
         WHEN d GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]*' THEN substr(d, 1, 10)
       END AS txn_date,
       trim(description) AS description,
       CAST(ROUND(CAST(replace(replace(replace(replace(a, '£', ''), ',', ''), '(', ''), ')', '') AS REAL) * 100) AS INTEGER)
         * CASE WHEN a LIKE '(%)' THEN -1 ELSE 1 END AS amount_pence
FROM split;

INSERT INTO bank_line (txn_date, description, amount_pence)
SELECT txn_date, description, amount_pence FROM raw_parsed
WHERE side = 'B' AND txn_date IS NOT NULL AND amount_pence <> 0
ORDER BY txn_date;

INSERT INTO ledger_line (txn_date, description, amount_pence)
SELECT txn_date, description, amount_pence FROM raw_parsed
WHERE side = 'L' AND txn_date IS NOT NULL AND amount_pence <> 0
ORDER BY txn_date;
