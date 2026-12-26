"""Turn the saved query results into three PNG charts.

Run after run_queries.py:
    python src/make_charts.py
"""
from pathlib import Path

import matplotlib

matplotlib.use("Agg")  # draw to files, no window needed
import matplotlib.pyplot as plt
import pandas as pd

OUT = Path("outputs")
COLORS = {"Kohl's": "#C2571A", "Target": "#2F6BB3", "Macy's": "#1BAF7A"}
MUTED = "#A9B4BF"
TEXT = "#1F2933"
GRID = "#D9DEE3"


def style_axes(ax):
    ax.grid(axis="y", color=GRID, linewidth=0.8)
    ax.set_axisbelow(True)
    for side in ("top", "right", "left", "bottom"):
        ax.spines[side].set_visible(False)
    ax.tick_params(colors=TEXT, length=0)


def save(fig, title, subtitle, filename):
    fig.tight_layout(rect=(0, 0, 1, 0.87))
    fig.text(0.015, 0.95, title, ha="left", va="center", fontsize=14, fontweight="bold", color=TEXT)
    fig.text(0.015, 0.895, subtitle, ha="left", va="center", fontsize=10, color=TEXT)
    fig.savefig(OUT / filename)
    plt.close(fig)
    print(f"Saved {OUT / filename}")


def sales_index_chart():
    df = pd.read_csv(OUT / "01_annual_sales_vs_2019.csv")
    fig, ax = plt.subplots(figsize=(8, 4.5), dpi=150)
    for name, group in df.groupby("name"):
        ax.plot(group["fiscal_year"], group["index_2019"], color=COLORS[name], linewidth=2, marker="o", markersize=5)
        last = group.iloc[-1]
        ax.text(last["fiscal_year"] + 0.12, last["index_2019"], f"{name} {last['index_2019']:.0f}",
                va="center", fontsize=10, color=TEXT)
    ax.axhline(100, color=TEXT, linewidth=0.8)
    ax.set_xlim(2018.8, 2026.1)
    ax.set_xticks(range(2019, 2026))
    ax.set_ylabel("Sales index (fiscal 2019 = 100)", color=TEXT)
    style_axes(ax)
    save(fig, "Kohl's sales are still 22% below fiscal 2019",
         "Annual sales, fiscal 2019 = 100. Macy's is net sales; the others are total revenue.",
         "chart_sales_index.png")


def kohls_growth_chart():
    df = pd.read_csv(OUT / "02_quarterly_revenue_growth.csv")
    df = df[df["name"] == "Kohl's"].reset_index(drop=True)
    fig, ax = plt.subplots(figsize=(8, 4.5), dpi=150)
    colors = [COLORS["Kohl's"] if v > 0 else MUTED for v in df["yoy_pct"]]
    bars = ax.bar(df.index, df["yoy_pct"], color=colors, width=0.7)
    ax.bar_label(bars, fmt="{:+.1f}", fontsize=7, color=TEXT, padding=2)
    ax.axhline(0, color=TEXT, linewidth=0.8)
    labels = [f"Q{q}\n{y}" if q == 1 else f"Q{q}" for y, q in zip(df["fiscal_year"], df["fiscal_quarter"])]
    ax.set_xticks(df.index, labels)
    ax.set_ylim(-11, 4)
    ax.set_ylabel("Change from a year earlier (%)", color=TEXT)
    style_axes(ax)
    save(fig, "Kohl's revenue grew after 18 straight quarters of decline",
         "Total revenue compared with the same quarter one year earlier, by fiscal quarter",
         "chart_kohls_growth.png")


def margin_chart():
    df = pd.read_csv(OUT / "06_margin_without_tariff_refunds.csv")
    df = df[df["fiscal_quarter"] >= 2].reset_index(drop=True)
    fig, ax = plt.subplots(figsize=(8, 4.5), dpi=150)
    reported = ax.bar(df.index - 0.2, df["change_pts"], width=0.37, color=MUTED, label="As reported")
    without = ax.bar(df.index + 0.2, df["change_ex_refunds_pts"], width=0.37,
                     color=COLORS["Kohl's"], label="Without tariff refunds")
    for bars in (reported, without):
        ax.bar_label(bars, fmt="{:+.1f}", fontsize=9, color=TEXT, padding=2)
    ax.axhline(0, color=TEXT, linewidth=0.8)
    ax.set_xticks(df.index, [f"{n}\nQ{q}" for n, q in zip(df["name"], df["fiscal_quarter"])])
    ax.set_ylim(-0.8, 5.4)
    ax.set_ylabel("Gross margin change (points)", color=TEXT)
    style_axes(ax)
    ax.legend(loc="upper left", ncols=2, framealpha=1, edgecolor="white", labelcolor=TEXT)
    save(fig, "Tariff refunds explain most of Kohl's margin gain",
         "Change in gross margin (% of total revenue), fiscal 2026 vs. the same quarter of 2025",
         "chart_margin_refunds.png")


if __name__ == "__main__":
    sales_index_chart()
    kohls_growth_chart()
    margin_chart()
