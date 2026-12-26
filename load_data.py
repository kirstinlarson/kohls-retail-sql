"""Load SEC company data (JSON) into a SQLite database.

Usage (run from the project folder):
    python src/load_data.py

What it does:
    1. Reads one SEC "companyfacts" file per company from data/raw/.
    2. Keeps the few numbers this project needs, for fiscal 2019 onward.
    3. Labels each number with a fiscal year and quarter.
    4. Writes four tables into retail.db: companies, facts, store_counts, one_time_items.
"""
import json
import sqlite3
from pathlib import Path

import pandas as pd

RAW = Path("data/raw")
DB = Path("retail.db")
FIRST_FISCAL_YEAR = 2019

COMPANIES = [
    # company_id is the stock ticker
    {"company_id": "KSS", "name": "Kohl's", "headquarters": "Menomonee Falls, WI", "file": "kohls.json"},
    {"company_id": "TGT", "name": "Target", "headquarters": "Minneapolis, MN", "file": "target.json"},
    {"company_id": "M", "name": "Macy's", "headquarters": "New York, NY", "file": "macys.json"},
]

CONTRACT_REVENUE = "RevenueFromContractWithCustomerExcludingAssessedTax"

# Our metric name -> the label ("tag") used in the SEC file.
TAGS = {
    "total_revenue": CONTRACT_REVENUE,
    "long_run_sales": CONTRACT_REVENUE,
    "cost_of_sales": "CostOfGoodsAndServicesSold",
    "operating_income": "OperatingIncomeLoss",
    "inventory": "InventoryNet",
}
# Macy's uses the contract tag for NET SALES and a different tag for total revenue.
TAG_OVERRIDES = {("M", "total_revenue"): "Revenues"}


def fiscal_period(period_end: pd.Timestamp):
    """Return (fiscal year, quarter) for a period-end date.

    Retail quarters end near Apr 30, Jul 31, Oct 31 and Jan 31, but the exact day moves.
    Going back 35 days always lands in the quarter's last full month (Mar, Jun, Sep, Dec).
    """
    anchor = period_end - pd.Timedelta(days=35)
    return anchor.year, (anchor.month - 1) // 3 + 1


def period_type(days):
    """Quarter, year, or a single point in time. Six- and nine-month totals return None."""
    if pd.isna(days):
        return "point"
    if 80 <= days <= 100:
        return "quarter"
    if 350 <= days <= 380:
        return "year"
    return None


def read_metric(us_gaap: dict, company_id: str, metric: str) -> pd.DataFrame:
    tag = TAG_OVERRIDES.get((company_id, metric), TAGS[metric])
    df = pd.DataFrame(us_gaap[tag]["units"]["USD"])
    if "start" not in df:  # inventory is a balance on one date, so it has no start
        df["start"] = None

    df["period_end"] = pd.to_datetime(df["end"])
    days = (df["period_end"] - pd.to_datetime(df["start"])).dt.days
    df["period_type"] = days.apply(period_type)
    df = df[df["period_type"].notna()].copy()

    periods = [fiscal_period(d) for d in df["period_end"]]
    df["fiscal_year"] = [p[0] for p in periods]
    df["fiscal_quarter"] = [p[1] for p in periods]
    df = df[df["fiscal_year"] >= FIRST_FISCAL_YEAR]

    # The same period appears in several filings. Keep the most recent version,
    # because companies sometimes correct earlier numbers.
    df = df.sort_values(["filed", "period_end"]).drop_duplicates(
        ["period_type", "fiscal_year", "fiscal_quarter"], keep="last"
    )

    df["company_id"] = company_id
    df["metric"] = metric
    df["value_musd"] = df["val"] / 1_000_000
    df["period_end"] = df["period_end"].dt.strftime("%Y-%m-%d")
    return df[["company_id", "metric", "period_type", "fiscal_year",
               "fiscal_quarter", "period_end", "value_musd", "filed"]]


def main() -> None:
    facts, stores = [], []
    for company in COMPANIES:
        path = RAW / company["file"]
        if not path.exists():
            raise SystemExit(f"Missing {path}. See data/README.md for the download link.")
        us_gaap = json.loads(path.read_text(encoding="utf-8"))["facts"]["us-gaap"]
        for metric in TAGS:
            facts.append(read_metric(us_gaap, company["company_id"], metric))

        # Only Kohl's reports a usable store count in this data.
        if company["company_id"] == "KSS":
            for row in us_gaap["NumberOfStores"]["units"]["Store"]:
                year, _ = fiscal_period(pd.to_datetime(row["end"]))
                if year >= FIRST_FISCAL_YEAR:
                    stores.append({"company_id": "KSS", "fiscal_year": year, "stores": row["val"]})

    tables = {
        "companies": pd.DataFrame(COMPANIES).drop(columns="file"),
        "facts": pd.concat(facts, ignore_index=True),
        "store_counts": pd.DataFrame(stores).drop_duplicates(["company_id", "fiscal_year"], keep="last"),
        "one_time_items": pd.read_csv("data/one_time_items.csv"),
    }
    with sqlite3.connect(DB) as conn:
        for name, table in tables.items():
            table.to_sql(name, conn, index=False, if_exists="replace")
            print(f"{name}: {len(table)} rows")


if __name__ == "__main__":
    main()
