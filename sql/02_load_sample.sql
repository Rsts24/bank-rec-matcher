-- 02_load_sample.sql
-- Loads the sample November 2026 data into the raw staging tables, exactly as the CSV exports look
-- (UK dates as text, amounts as text). 03_clean.sql turns them into typed rows.
--
-- To load your own exports instead, in the sqlite3 shell:
--   DELETE FROM raw_bank; DELETE FROM raw_ledger;
--   .import --csv --skip 1 your-bank-statement.csv raw_bank
--   .import --csv --skip 1 your-cash-book.csv raw_ledger

DELETE FROM raw_bank;
DELETE FROM raw_ledger;

INSERT INTO raw_bank (txn_date, description, amount) VALUES
  ('03/11/2026', 'FP HARLOW JOINERY INV 1041', '2400.00'),
  ('06/11/2026', 'BRIGHTWELL PAPER PO883', '-615.40'),
  ('06/11/2026', 'CARD SETTLEMENT 05NOV', '500.70'),
  ('07/11/2026', 'BACS PAYROLL WK45', '-3150.00'),
  ('11/11/2026', 'FP CASTLE DENTAL LTD', '1180.00'),
  ('14/11/2026', 'SO UNIT 4 RENT', '-1750.00'),
  ('15/11/2026', 'CHQ 100214', '-240.00'),
  ('19/11/2026', 'THAMES LOGISTICS INV1047', '3600.00'),
  ('20/11/2026', 'DD BT BUSINESS', '-64.80'),
  ('21/11/2026', 'KESTREL IT SERVICES', '-899.99'),
  ('25/11/2026', 'HMRC VAT', '-4215.36'),
  ('27/11/2026', 'NOBLE CO INV1049', '1045.50'),
  ('30/11/2026', 'ACCOUNT FEE NOV', '-18.50'),
  ('30/11/2026', 'CREDIT INTEREST', '2.14');

INSERT INTO raw_ledger (txn_date, description, amount) VALUES
  ('03/11/2026', 'Receipt INV-1041 Harlow Joinery', '2400.00'),
  ('04/11/2026', 'Brightwell Paper Ltd PO-883', '-615.40'),
  ('05/11/2026', 'Card takings till 1', '312.50'),
  ('05/11/2026', 'Card takings till 2', '188.20'),
  ('07/11/2026', 'Payroll Nov week 1', '-3150.00'),
  ('10/11/2026', 'Receipt INV-1043 Castle Dental', '1180.00'),
  ('12/11/2026', 'Chq 100214 Mercer Cleaning', '-240.00'),
  ('14/11/2026', 'Rent Unit 4 November', '-1750.00'),
  ('18/11/2026', 'Receipt INV-1047 Thames Logistics', '3600.00'),
  ('21/11/2026', 'Kestrel IT PO-891', '-899.99'),
  ('25/11/2026', 'HMRC VAT Q3', '-4215.36'),
  ('26/11/2026', 'Receipt INV-1049 Noble & Co', '1045.50'),
  ('28/11/2026', 'Chq 100219 Oakfield Maintenance', '-385.00'),
  ('29/11/2026', 'Receipt INV-1052 Riverside Florists', '760.00');

-- Closing balances for the period (pence)
UPDATE setting SET value = 1277429 WHERE key = 'bank_closing_pence';
UPDATE setting SET value = 1323045 WHERE key = 'cashbook_closing_pence';
