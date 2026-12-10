-- 06_reconciliation.sql
-- The month-end reconciliation statement and the reports that go with it.

DROP VIEW IF EXISTS recon_statement;
CREATE VIEW recon_statement AS
WITH v AS (
  SELECT
    (SELECT value FROM setting WHERE key = 'bank_closing_pence')                         AS bank_close,
    (SELECT value FROM setting WHERE key = 'cashbook_closing_pence')                     AS cb_close,
    (SELECT COALESCE(SUM(amount_pence), 0) FROM unmatched_ledger WHERE amount_pence > 0) AS outstanding_lodgements,
    (SELECT COALESCE(SUM(amount_pence), 0) FROM unmatched_ledger WHERE amount_pence < 0) AS unpresented_payments,
    (SELECT COALESCE(SUM(amount_pence), 0) FROM unmatched_bank)                          AS bank_only
)
SELECT 1 AS line_no, 'Balance per bank statement'          AS item, bank_close AS pence FROM v UNION ALL
SELECT 2, '  Add outstanding lodgements',                   outstanding_lodgements      FROM v UNION ALL
SELECT 3, '  Less unpresented payments',                    unpresented_payments        FROM v UNION ALL
SELECT 4, 'Adjusted bank balance',                          bank_close + outstanding_lodgements + unpresented_payments FROM v UNION ALL
SELECT 5, 'Balance per cash book',                          cb_close                    FROM v UNION ALL
SELECT 6, '  Bank-only items not yet posted',               bank_only                   FROM v UNION ALL
SELECT 7, 'Adjusted cash book balance',                     cb_close + bank_only        FROM v UNION ALL
SELECT 8, 'Difference (should be 0.00)',
          (bank_close + outstanding_lodgements + unpresented_payments) - (cb_close + bank_only) FROM v;

-- Report 1: the statement
SELECT item, printf('%,.2f', pence / 100.0) AS amount_gbp FROM recon_statement ORDER BY line_no;

-- Report 2: match summary by rule
SELECT rule, count(DISTINCT bank_id) AS bank_lines, count(*) AS cash_book_lines
FROM match_line GROUP BY rule
ORDER BY CASE rule WHEN 'Reference' THEN 1 WHEN 'Amount + date' THEN 2 WHEN 'Batched' THEN 3 ELSE 4 END;

-- Report 3: bank-only items, with a suggested posting
SELECT txn_date, description, printf('%.2f', amount_pence / 100.0) AS amount_gbp,
       CASE
         WHEN upper(description) LIKE '%FEE%' OR upper(description) LIKE '%CHARGE%' THEN 'Bank charges'
         WHEN upper(description) LIKE '%INTEREST%' THEN CASE WHEN amount_pence > 0 THEN 'Interest received' ELSE 'Interest paid' END
         WHEN upper(description) LIKE 'DD %' THEN 'Direct debit: post if expected'
         WHEN upper(description) LIKE 'SO %' THEN 'Standing order: post if expected'
         WHEN upper(description) LIKE '%HMRC%' THEN 'HMRC: check with tax team'
         ELSE 'Unidentified: investigate'
       END AS suggested
FROM unmatched_bank ORDER BY txn_date;

-- Report 4: timing differences in the cash book, oldest first, aged against the statement end date
SELECT txn_date, description, printf('%.2f', amount_pence / 100.0) AS amount_gbp,
       CASE WHEN amount_pence < 0 THEN 'Unpresented payment' ELSE 'Outstanding lodgement' END AS type,
       CAST(julianday((SELECT max(txn_date) FROM bank_line)) - julianday(txn_date) AS INTEGER) AS age_days
FROM unmatched_ledger ORDER BY txn_date;
