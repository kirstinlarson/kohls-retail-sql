# Is Kohl's Really Turning Around? (SQL)

A SQL + Tableau analysis of Kohl's results from fiscal 2019 to the third quarter of fiscal 2026, compared with Target and Macy's.

> Independent student project. Not affiliated with or endorsed by Kohl's, Target or Macy's. Not investment advice.

## Business question
Kohl's, based in Menomonee Falls, Wisconsin, reported growing sales and higher margins in late 2026. Is the business recovering, or do one-time gains make it look better than it is?

## Answer
**It is stabilizing, but it has not turned around yet.** Revenue has stopped falling, but most of the margin gain came from tariff refunds, and sales are still far below 2019.
## Tableau dashboard
![Tableau dashboard showing revenue growth for Kohl's, Macy's and Target, and Kohl's margin change with and without tariff refunds](outputs/tableau_dashboard.png)

Growth is back, but without tariff refunds, Kohl's margin barely improved. To explore the dashboard, download the [Tableau workbook](outputs/Kohls%20Turnaround.twbx).
## Key findings
1. **Growth is back, barely.** Kohl's revenue rose 1.8% in Q3 2026, after 18 straight quarters of decline. Target grew 7.1% in the same quarter and Macy's 0.3%.
2. **Refunds explain most of the margin gain.** Gross margin rose 2.9 points in Q2 and 1.6 points in Q3. Without tariff refunds, the gains were 0.0 and 0.4 points. Target's margin still rose 0.9 and 1.2 points without its refunds.
3. **Underlying profit is up slightly.** Operating income for the first three quarters rose from $412M to $524M. Without one-time items, it rose from $298M to $318M.
4. **The long-term gap is large.** Fiscal 2025 sales were 22% below fiscal 2019. Macy's was 11% below, and Target was 34% above.
5. **Store closures are not the reason.** Kohl's had 1,159 stores in 2019 and 1,153 in 2025, but sales per store fell from $17.2M to $13.5M.
6. **Inventory is under control.** Inventory has grown more slowly than revenue for five quarters in a row.

![Kohl's quarterly revenue growth](outputs/chart_kohls_growth.png)

![Margin change with and without tariff refunds](outputs/chart_margin_refunds.png)

![Sales compared with fiscal 2019](outputs/chart_sales_index.png)

## Recommendation
Kohl's should focus on **sales per store** rather than store count, and should leave refunds out when it judges progress. The next real test is the holiday quarter, which brings in about a third of its yearly revenue (33.5%).

## Data
- **Source:** [SEC EDGAR](https://www.sec.gov/search-filings/edgar-application-programming-interfaces), the public filings of all three companies. The files are in `data/raw/`, so the project runs as soon as you download it.
- **One-time items** were entered by hand from company earnings reports, with a source link for each. See `data/README.md`.

### Data decisions
- **Quarter 4 is calculated.** Companies report three quarters and a full year, so Q4 is the year minus the first three quarters. Where a company also reported Q4 itself, the results matched within $2 million.
- **Corrected numbers win.** When a figure appears in several filings, the latest one is used.
- **Macy's reports revenue differently.** Its main revenue figure leaves out credit card and media income, so a separate total revenue figure is used for quarterly growth and margins. That figure is only available from fiscal 2021 (by quarter from 2022), so the comparison with 2019 uses net sales for Macy's.
- **Margins are a share of total revenue**, so all three companies are measured the same way. Kohl's and Macy's publish theirs as a share of net sales, so their own percentages are lower.

## Tools
Python (pandas) to load and clean, **SQLite** for analysis, matplotlib for charts, **Tableau** for the dashboard.

## How to run
```bash
pip install -r requirements.txt
python src/load_data.py
python src/run_queries.py
python src/make_charts.py
```

## SQL skills shown
Joins across four tables (including `LEFT JOIN` and self-joins), views, `HAVING`, CTEs, `COALESCE`, and window functions (`LAG`, `FIRST_VALUE`, `RANK`, rolling 12-month totals).

## Limitations
- This is company-level data. It cannot show which customers or products drove the change.
- Kohl's and Macy's refund amounts are approximate, so margins without refunds could be off by about 0.1 point.
- Fiscal 2023 had an extra week, which lifts Q4 2023 growth and lowers Q4 2024 growth.
- Sales per store is total revenue divided by store count, so it includes online sales.
- One quarter of growth is not a trend.

## Project structure
```
data/raw/      SEC files, one per company
data/          one_time_items.csv, with sources
sql/           views.sql, queries.sql (12 named queries)
src/           load_data.py, run_queries.py, make_charts.py
outputs/       query results (CSV) and charts (PNG)
```
