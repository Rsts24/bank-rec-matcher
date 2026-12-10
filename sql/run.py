"""Run the SQL version end to end and print the reports.

    python3 sql/run.py                 # in-memory database, sample data
    python3 sql/run.py bankrec.db      # keep the database file to explore in DB Browser for SQLite

Uses only Python's built-in sqlite3 module (SQLite 3.25+).
"""
import sqlite3
import sys
from pathlib import Path

HERE = Path(__file__).parent
FILES = ["01_schema.sql", "02_load_sample.sql", "03_clean.sql", "04_tokens.sql", "05_match.sql"]


def show(cur, sql, title):
    rows = cur.execute(sql).fetchall()
    cols = [d[0] for d in cur.description]
    widths = [max(len(str(c)), *(len(str(r[i])) for r in rows)) if rows else len(str(c)) for i, c in enumerate(cols)]
    print(f"\n{title}\n" + "  ".join(c.ljust(w) for c, w in zip(cols, widths)))
    print("  ".join("-" * w for w in widths))
    for r in rows:
        print("  ".join(str(v).ljust(w) for v, w in zip(r, widths)))


def main():
    db = sqlite3.connect(sys.argv[1] if len(sys.argv) > 1 else ":memory:")
    for f in FILES:
        db.executescript((HERE / f).read_text(encoding="utf-8"))
    # 06 creates the view, then holds four report queries: run the view, then each SELECT
    text = (HERE / "06_reconciliation.sql").read_text(encoding="utf-8")
    view, _, reports = text.partition("-- Report 1")
    db.executescript(view)
    titles = ["Reconciliation statement", "Matches by rule", "Bank-only items", "Cash book timing differences"]
    queries = [q.split("\n", 1)[1].strip().rstrip(";") for q in ("-- Report 1" + reports).split("-- Report ")[1:]]
    cur = db.cursor()
    print(f"Bank lines: {cur.execute('SELECT count(*) FROM bank_line').fetchone()[0]}   "
          f"Cash book lines: {cur.execute('SELECT count(*) FROM ledger_line').fetchone()[0]}")
    for q, t in zip(queries, titles):
        show(cur, q, t)
    db.commit()


if __name__ == "__main__":
    main()
