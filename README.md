# Bank Reconciliation Matcher

A browser-based tool that does the slow part of a month-end bank reconciliation: matching bank statement lines to cash book entries, then building the reconciliation statement from whatever is left.

Built by Ritesh Shetty from hands-on finance officer work, where bank recs are still mostly done by ticking lines off in Excel.

**Try it live:** [rsts24.github.io/bank-rec-matcher](https://rsts24.github.io/bank-rec-matcher/). Or open `index.html` in any browser. Sample data loads automatically.

## The problem

Matching by eye is slow and easy to get wrong because of the same few things every month:

- **Batched card settlements:** the bank shows one credit, while the cash book has one line per till or terminal.
- **Timing:** cheques and BACS payments clear days after they are posted.
- **Bank-only items:** fees, interest and direct debits that nobody has posted yet.
- **Different wording:** `INV-1041 Harlow Joinery` in the ledger is `FP HARLOW JOINERY INV 1041` on the statement.

## How it works

1. **Load two CSVs:** the bank statement and the cash book. It reads either one `Amount` column, or separate `Paid in` / `Paid out` (or `Credit` / `Debit`) columns. Dates can be `05/11/2026`, `2026-11-05` or `5 Nov 2026`.
2. **Auto-match in three passes:**
   | Pass | Rule |
   |---|---|
   | Reference | Same amount, and a shared invoice, PO or cheque number (3+ digits) in both descriptions, within 14 days |
   | Amount + date | Same amount within a date tolerance you set (default 3 days), closest date wins |
   | Batched | One bank line equals the sum of 2–3 cash book lines in the window |
3. **Reconciliation statement:**
   ```
   Balance per bank statement
   + Outstanding lodgements
   − Unpresented payments
   = Adjusted bank balance

   Balance per cash book
   ± Bank-only items not yet posted
   = Adjusted cash book balance

   Difference (flags a likely transposition error when it is divisible by 9)
   ```
4. **Review what's left:**
   - Each bank-only item gets a suggested posting (bank charges, interest, direct debit, HMRC, unidentified).
   - Cash book items older than 30 days are flagged to chase or reverse.
   - You can match items by hand (one-to-many or many-to-many). This only works when the ticked totals agree to the penny.
   - Copy the statement or the unmatched lists straight into Excel.

Everything runs in the browser. No data is uploaded anywhere.

## Sample data

`sample-data/` holds a made-up November for a small UK business: 14 bank lines and 14 cash book lines. The tool matches 11 automatically, including a two-till card settlement and a cheque that cleared three days late, and reconciles to £0.00.

## Tech

One self-contained HTML file in plain JavaScript, with no build step or dependencies. Amounts are held in pence as integers, so totals never pick up floating-point rounding errors.

The matching rules translate directly to SQL. For example, pass 2 is a self-join on `amount` with `ABS(DATEDIFF(day, b.date, l.date)) <= @tol`, keeping the closest row per bank line with `ROW_NUMBER()`.

## Ideas for later

- Save column mappings for each bank
- Export to an .xlsx working paper
- Fuzzy name matching for payments with no reference number
