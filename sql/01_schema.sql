-- 01_schema.sql
-- Bank reconciliation matcher, SQL version (SQLite 3.25+; window functions and recursive CTEs).
-- Run the numbered files in order: python3 sql/run.py   (or .read each file in the sqlite3 shell)

DROP VIEW  IF EXISTS recon_statement;
DROP VIEW  IF EXISTS unmatched_ledger;
DROP VIEW  IF EXISTS unmatched_bank;
DROP VIEW  IF EXISTS line_token;
DROP TABLE IF EXISTS match_line;
DROP TABLE IF EXISTS ledger_line;
DROP TABLE IF EXISTS bank_line;
DROP TABLE IF EXISTS raw_ledger;
DROP TABLE IF EXISTS raw_bank;
DROP TABLE IF EXISTS setting;

-- Raw staging tables: text in, exactly as exported
CREATE TABLE raw_bank   (txn_date TEXT, description TEXT, amount TEXT);
CREATE TABLE raw_ledger (txn_date TEXT, description TEXT, amount TEXT);

-- Clean, typed tables. Money is held in whole pence so totals never drift.
CREATE TABLE bank_line (
  id            INTEGER PRIMARY KEY,
  txn_date      TEXT    NOT NULL CHECK (txn_date GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'),
  description   TEXT    NOT NULL,
  amount_pence  INTEGER NOT NULL CHECK (amount_pence <> 0)   -- money in > 0, money out < 0
);
CREATE TABLE ledger_line (
  id            INTEGER PRIMARY KEY,
  txn_date      TEXT    NOT NULL CHECK (txn_date GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'),
  description   TEXT    NOT NULL,
  amount_pence  INTEGER NOT NULL CHECK (amount_pence <> 0)
);

-- One row per (bank line, cash book line) pair. A bank line can appear several times (a batched
-- settlement), but UNIQUE(ledger_id) means a cash book line can never be matched twice.
CREATE TABLE match_line (
  bank_id    INTEGER NOT NULL REFERENCES bank_line(id),
  ledger_id  INTEGER NOT NULL REFERENCES ledger_line(id) UNIQUE,
  rule       TEXT    NOT NULL CHECK (rule IN ('Reference', 'Amount + date', 'Batched', 'Manual'))
);

CREATE TABLE setting (key TEXT PRIMARY KEY, value INTEGER NOT NULL);
INSERT INTO setting VALUES
  ('ref_window_days',        14),   -- pass 1: max days apart when a reference number matches
  ('date_tolerance_days',     3),   -- passes 2 and 3: max days apart on amount alone
  ('bank_closing_pence',      0),   -- closing balance per bank statement
  ('cashbook_closing_pence',  0);   -- closing balance per cash book

-- Lines not yet matched
CREATE VIEW unmatched_bank AS
  SELECT b.* FROM bank_line b
  WHERE NOT EXISTS (SELECT 1 FROM match_line m WHERE m.bank_id = b.id);

CREATE VIEW unmatched_ledger AS
  SELECT l.* FROM ledger_line l
  WHERE NOT EXISTS (SELECT 1 FROM match_line m WHERE m.ledger_id = l.id);
