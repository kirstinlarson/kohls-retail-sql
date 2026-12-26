"""Create the views, run every query in sql/queries.sql and save each result as a CSV.

Usage (from the project folder, after load_data.py):
    python src/run_queries.py
"""
import re
import sqlite3
from pathlib import Path

import pandas as pd

DB = Path("retail.db")
OUT = Path("outputs")


def split_queries(sql_text: str) -> dict:
    """Split the SQL file into {name: query} using the '-- name:' markers."""
    pattern = re.compile(r"^-- name:\s*(\S+)\s*$(.*?)(?=^-- name:|\Z)", re.MULTILINE | re.DOTALL)
    return {name: body.strip() for name, body in pattern.findall(sql_text)}


def main() -> None:
    if not DB.exists():
        raise SystemExit("retail.db not found. Run: python src/load_data.py")
    OUT.mkdir(exist_ok=True)
    queries = split_queries(Path("sql/queries.sql").read_text(encoding="utf-8"))

    with sqlite3.connect(DB) as conn:
        conn.executescript(Path("sql/views.sql").read_text(encoding="utf-8"))
        for name, query in queries.items():
            result = pd.read_sql_query(query, conn)
            result.to_csv(OUT / f"{name}.csv", index=False)
            print(f"\n=== {name} ===")
            print(result.to_string(index=False))


if __name__ == "__main__":
    main()
