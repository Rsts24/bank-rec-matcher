# Case study: automating the month-end bank reconciliation

**Ritesh Shetty** · Finance officer, AAT Level 3, BSc (Hons) Business Computer Systems (First)

## The problem

Every month-end, someone in finance ticks bank statement lines against the cash book, line by line, in Excel. In my own work most lines are easy. The time goes on the same few awkward cases every month:

| Awkward case | Example from the sample data |
|---|---|
| The same reference is written differently on each side | `Receipt INV-1041 Harlow Joinery` in the cash book vs `FP HARLOW JOINERY INV 1041` on the bank |
| Timing: cheques and BACS clear days after posting | `Chq 100214` posted 12 Nov, cleared 15 Nov |
| Batched settlements | One card settlement of £500.70 on the bank = till 1 (£312.50) + till 2 (£188.20) in the cash book |
| Items only the bank knows about | Bank fee £18.50, interest £2.14, a BT direct debit nobody posted |

## The approach

Three matching passes, strictest first. Each line can be matched only once, and anything left over becomes a line on the reconciliation statement.

1. **Reference:** same amount, and the same reference number (3+ digits) appears in both descriptions, within 14 days.
2. **Amount + date:** same amount within a date tolerance (default 3 days).
3. **Batched:** one bank line equals the sum of 2 or 3 cash book lines of the same sign within the tolerance.

Then the standard statement:

```
Balance per bank statement  + outstanding lodgements − unpresented payments  = adjusted bank balance
Balance per cash book       ± bank-only items not yet posted                 = adjusted cash book balance
Difference (should be £0.00)
```

## Built three ways

I built the same logic in three tools, so it fits however a finance team works:

| Version | Where | Key techniques |
|---|---|---|
| **SQL** | [`sql/`](sql/) (SQLite) | Staging tables and text cleaning (UK dates, `£`, brackets); a **recursive CTE** that splits descriptions into characters and finds digit runs (gaps-and-islands); **window functions** (`ROW_NUMBER() OVER (PARTITION BY …)`) for "mutual best match", so neither side is claimed twice; self-joins for batched pairs and triples; a `UNIQUE` constraint that makes double-matching impossible |
| **Excel** | [`excel/bank-rec-matcher.xlsx`](excel/bank-rec-matcher.xlsx) | Formula-only (no macros), Excel 2007+; `SMALL(IF())` array formulas with a running `COUNTIF` so each cash book line is used once; `SUMPRODUCT` digit extraction for references; `SUMPRODUCT` masks for batches; `SUMIFS` statement |
| **Web** | [`index.html`](index.html), [live demo](https://rsts24.github.io/bank-rec-matcher/) | The same rules in plain JavaScript, with manual matching and copy-to-Excel |

## The result

On the sample month (14 bank lines, 14 cash book lines), all three versions produce **the identical result**:

| | Bank lines |
|---|---|
| Matched by reference | 5 |
| Matched by amount + date | 5 |
| Matched as a batch | 1 (2 cash book lines) |
| Bank-only: to post to the cash book | 3 (fee, interest, direct debit) |
| **Matched automatically** | **11 of 14 (79%)** |

The reconciliation balances to **£0.00**. Only 5 items are left for a person to look at: the 3 bank-only items and 2 timing differences (an uncleared cheque and an uncleared receipt).

## What I'd check before using it on live data

- **Sign convention.** Both files must use money in = positive. A cash book exported with payments as positive numbers needs flipping first.
- **Two reference numbers in one description.** The Excel version joins all the digits together, so such a line falls through to amount + date matching. The SQL and web versions handle each number separately.
- **The difference proves nothing on its own.** A reconciliation always balances when every unmatched item is listed. The real test is whether the *leftover* items are genuine. I caught a bug while building the Excel version this way: the statement said £0.00 while two matching passes had silently matched nothing.

## Run it

```bash
python3 sql/run.py              # SQL version: prints the statement and the exception reports
```

Or open `excel/bank-rec-matcher.xlsx`, or the [live web version](https://rsts24.github.io/bank-rec-matcher/).
