-- 05_match.sql
-- Three matching passes, strictest first. Each pass only looks at lines still unmatched.
-- One-to-one passes use "mutual best match": a pair is accepted only if each line is the other's
-- closest candidate by date (ROW_NUMBER over both sides), so no line is ever claimed twice and
-- the result doesn't depend on row order.

DELETE FROM match_line WHERE rule <> 'Manual';

-- Pass 1: Reference. Same amount, a shared reference number, within ref_window_days.
WITH cand AS (
  SELECT b.id AS bank_id, l.id AS ledger_id,
         ABS(julianday(b.txn_date) - julianday(l.txn_date)) AS gap_days
  FROM unmatched_bank b
  JOIN unmatched_ledger l ON l.amount_pence = b.amount_pence
  WHERE ABS(julianday(b.txn_date) - julianday(l.txn_date)) <= (SELECT value FROM setting WHERE key = 'ref_window_days')
    AND EXISTS (SELECT 1 FROM line_token tb
                JOIN line_token tl ON tl.token = tb.token
                WHERE tb.side = 'B' AND tb.line_id = b.id
                  AND tl.side = 'L' AND tl.line_id = l.id)
),
ranked AS (
  SELECT *, ROW_NUMBER() OVER (PARTITION BY bank_id   ORDER BY gap_days, ledger_id) AS rn_bank,
            ROW_NUMBER() OVER (PARTITION BY ledger_id ORDER BY gap_days, bank_id)   AS rn_ledger
  FROM cand
)
INSERT INTO match_line (bank_id, ledger_id, rule)
SELECT bank_id, ledger_id, 'Reference' FROM ranked WHERE rn_bank = 1 AND rn_ledger = 1;

-- Pass 2: Amount + date. Same amount, within date_tolerance_days.
WITH cand AS (
  SELECT b.id AS bank_id, l.id AS ledger_id,
         ABS(julianday(b.txn_date) - julianday(l.txn_date)) AS gap_days
  FROM unmatched_bank b
  JOIN unmatched_ledger l ON l.amount_pence = b.amount_pence
  WHERE ABS(julianday(b.txn_date) - julianday(l.txn_date)) <= (SELECT value FROM setting WHERE key = 'date_tolerance_days')
),
ranked AS (
  SELECT *, ROW_NUMBER() OVER (PARTITION BY bank_id   ORDER BY gap_days, ledger_id) AS rn_bank,
            ROW_NUMBER() OVER (PARTITION BY ledger_id ORDER BY gap_days, bank_id)   AS rn_ledger
  FROM cand
)
INSERT INTO match_line (bank_id, ledger_id, rule)
SELECT bank_id, ledger_id, 'Amount + date' FROM ranked WHERE rn_bank = 1 AND rn_ledger = 1;

-- Pass 3: Batched. One bank line = the sum of 2 or 3 cash book lines (e.g. card takings per till
-- settled as one credit). Same sign, each within the date tolerance. A bank line takes its first
-- exact combination; if two bank lines would claim the same cash book line, both are left for review.
WITH tol AS (SELECT value AS d FROM setting WHERE key = 'date_tolerance_days'),
ul AS (
  SELECT l.id, l.amount_pence, l.txn_date FROM unmatched_ledger l
),
win AS (            -- unmatched cash book lines that could belong to each unmatched bank line
  SELECT b.id AS bank_id, b.amount_pence AS target, l.id, l.amount_pence
  FROM unmatched_bank b, tol
  JOIN ul l ON (l.amount_pence > 0) = (b.amount_pence > 0)
           AND ABS(l.amount_pence) < ABS(b.amount_pence)
           AND ABS(julianday(b.txn_date) - julianday(l.txn_date)) <= tol.d
),
combo AS (
  SELECT x.bank_id, x.id AS l1, y.id AS l2, NULL AS l3
  FROM win x JOIN win y ON y.bank_id = x.bank_id AND y.id > x.id
  WHERE x.amount_pence + y.amount_pence = x.target
  UNION ALL
  SELECT x.bank_id, x.id, y.id, z.id
  FROM win x JOIN win y ON y.bank_id = x.bank_id AND y.id > x.id
             JOIN win z ON z.bank_id = x.bank_id AND z.id > y.id
  WHERE x.amount_pence + y.amount_pence + z.amount_pence = x.target
),
pick AS (
  SELECT * FROM (
    SELECT *, ROW_NUMBER() OVER (PARTITION BY bank_id ORDER BY (l3 IS NULL) DESC, l1, l2, l3) AS rn FROM combo
  ) WHERE rn = 1
),
item AS (
  SELECT bank_id, l1 AS ledger_id FROM pick
  UNION ALL SELECT bank_id, l2 FROM pick
  UNION ALL SELECT bank_id, l3 FROM pick WHERE l3 IS NOT NULL
),
clash AS (SELECT ledger_id FROM item GROUP BY ledger_id HAVING count(*) > 1)
INSERT INTO match_line (bank_id, ledger_id, rule)
SELECT bank_id, ledger_id, 'Batched' FROM item
WHERE bank_id NOT IN (SELECT i.bank_id FROM item i JOIN clash c ON c.ledger_id = i.ledger_id);
