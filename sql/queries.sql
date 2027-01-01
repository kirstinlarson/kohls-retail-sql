-- Is Kohl's really turning around?
-- Dollar amounts are in millions. Run through src/run_queries.py.

-- name: 01_annual_sales_vs_2019
-- How far is each company from its pre-pandemic sales?
SELECT
    c.name,
    a.fiscal_year,
    ROUND(a.long_run_sales) AS sales_musd,
    ROUND(100.0 * a.long_run_sales
          / LAG(a.long_run_sales) OVER (PARTITION BY a.company_id ORDER BY a.fiscal_year) - 100, 1) AS yoy_pct,
    ROUND(100.0 * a.long_run_sales
          / FIRST_VALUE(a.long_run_sales) OVER (PARTITION BY a.company_id ORDER BY a.fiscal_year), 1) AS index_2019
FROM annual AS a
JOIN companies AS c ON c.company_id = a.company_id
ORDER BY c.name, a.fiscal_year;

-- name: 02_quarterly_revenue_growth
-- Revenue compared with the same quarter one year earlier.
-- Macy's starts in 2023 because its quarterly total revenue is only available from 2022.
WITH growth AS (
    SELECT
        company_id, fiscal_year, fiscal_quarter, total_revenue,
        LAG(total_revenue, 4) OVER (
            PARTITION BY company_id ORDER BY fiscal_year, fiscal_quarter
        ) AS revenue_last_year
    FROM quarterly
    WHERE fiscal_year >= 2021
)
SELECT
    c.name,
    g.fiscal_year,
    g.fiscal_quarter,
    ROUND(g.total_revenue) AS revenue_musd,
    ROUND(100.0 * g.total_revenue / g.revenue_last_year - 100, 1) AS yoy_pct
FROM growth AS g
JOIN companies AS c ON c.company_id = g.company_id
WHERE g.revenue_last_year IS NOT NULL
ORDER BY c.name, g.fiscal_year, g.fiscal_quarter;

-- name: 03_years_with_mostly_falling_quarters
-- Which company-years had at least three quarters of falling revenue?
WITH growth AS (
    SELECT
        company_id, fiscal_year, total_revenue,
        LAG(total_revenue, 4) OVER (
            PARTITION BY company_id ORDER BY fiscal_year, fiscal_quarter
        ) AS revenue_last_year
    FROM quarterly
    WHERE fiscal_year >= 2021
)
SELECT
    c.name,
    g.fiscal_year,
    COUNT(*) AS quarters_reported,
    SUM(CASE WHEN g.total_revenue < g.revenue_last_year THEN 1 ELSE 0 END) AS falling_quarters
FROM growth AS g
JOIN companies AS c ON c.company_id = g.company_id
WHERE g.revenue_last_year IS NOT NULL
GROUP BY c.name, g.fiscal_year
HAVING falling_quarters >= 3
ORDER BY c.name, g.fiscal_year;

-- name: 04_holiday_quarter_share
-- How much of the year's revenue comes from November to January?
SELECT
    c.name,
    ROUND(100.0 * SUM(CASE WHEN q.fiscal_quarter = 4 THEN q.total_revenue END)
          / SUM(q.total_revenue), 1) AS holiday_share_pct
FROM quarterly AS q
JOIN companies AS c ON c.company_id = q.company_id
WHERE q.fiscal_year BETWEEN 2022 AND 2025
GROUP BY c.name
ORDER BY holiday_share_pct DESC;

-- name: 05_annual_margins
-- Of each dollar of revenue, how much is left after product costs, and after all operating costs?
SELECT
    c.name,
    a.fiscal_year,
    ROUND(100.0 * (a.total_revenue - a.cost_of_sales) / a.total_revenue, 1) AS gross_margin_pct,
    ROUND(100.0 * a.operating_income / a.total_revenue, 1) AS operating_margin_pct
FROM annual AS a
JOIN companies AS c ON c.company_id = a.company_id
WHERE a.total_revenue IS NOT NULL AND a.fiscal_year >= 2021
ORDER BY c.name, a.fiscal_year;

-- name: 06_margin_without_tariff_refunds
-- How much of the 2026 gross margin gain is left after removing tariff refunds?
WITH refunds AS (
    SELECT company_id, fiscal_year, fiscal_quarter, SUM(gross_margin_effect_musd) AS refund_musd
    FROM one_time_items
    WHERE item = 'Tariff refunds'
    GROUP BY company_id, fiscal_year, fiscal_quarter
),
margins AS (
    SELECT
        q.company_id, q.fiscal_year, q.fiscal_quarter,
        COALESCE(r.refund_musd, 0) AS refund_musd,
        100.0 * (q.total_revenue - q.cost_of_sales) / q.total_revenue AS margin,
        100.0 * (q.total_revenue - q.cost_of_sales - COALESCE(r.refund_musd, 0)) / q.total_revenue AS margin_ex
    FROM quarterly AS q
    LEFT JOIN refunds AS r
      ON  r.company_id = q.company_id
      AND r.fiscal_year = q.fiscal_year
      AND r.fiscal_quarter = q.fiscal_quarter
)
SELECT
    c.name,
    now.fiscal_quarter,
    ROUND(last.margin, 1) AS margin_2025_pct,
    ROUND(now.margin, 1) AS margin_2026_pct,
    now.refund_musd,
    ROUND(now.margin_ex, 1) AS margin_2026_ex_refunds_pct,
    ROUND(now.margin - last.margin, 1) AS change_pts,
    ROUND(now.margin_ex - last.margin, 1) AS change_ex_refunds_pts
FROM margins AS now
JOIN margins AS last
  ON  last.company_id = now.company_id
  AND last.fiscal_quarter = now.fiscal_quarter
  AND last.fiscal_year = now.fiscal_year - 1
JOIN companies AS c ON c.company_id = now.company_id
WHERE now.fiscal_year = 2026
ORDER BY c.name, now.fiscal_quarter;

-- name: 07_kohls_underlying_profit
-- Kohl's operating income with one-time gains and costs removed.
WITH items AS (
    SELECT company_id, fiscal_year, fiscal_quarter, SUM(operating_income_effect_musd) AS one_time_musd
    FROM one_time_items
    GROUP BY company_id, fiscal_year, fiscal_quarter
)
SELECT
    q.fiscal_quarter,
    q.fiscal_year,
    ROUND(q.operating_income) AS reported_musd,
    COALESCE(i.one_time_musd, 0) AS one_time_musd,
    ROUND(q.operating_income - COALESCE(i.one_time_musd, 0)) AS underlying_musd
FROM quarterly AS q
LEFT JOIN items AS i
  ON  i.company_id = q.company_id
  AND i.fiscal_year = q.fiscal_year
  AND i.fiscal_quarter = q.fiscal_quarter
WHERE q.company_id = 'KSS' AND q.fiscal_year IN (2025, 2026) AND q.fiscal_quarter <= 3
ORDER BY q.fiscal_quarter, q.fiscal_year;

-- name: 08_inventory_vs_revenue
-- Is inventory growing faster than revenue? A positive gap means stock is building up.
WITH changes AS (
    SELECT
        company_id, fiscal_year, fiscal_quarter,
        100.0 * inventory / LAG(inventory, 4) OVER w - 100 AS inventory_yoy,
        100.0 * total_revenue / LAG(total_revenue, 4) OVER w - 100 AS revenue_yoy
    FROM quarterly
    WHERE fiscal_year >= 2022
    WINDOW w AS (PARTITION BY company_id ORDER BY fiscal_year, fiscal_quarter)
)
SELECT
    c.name,
    x.fiscal_year,
    x.fiscal_quarter,
    ROUND(x.inventory_yoy, 1) AS inventory_yoy_pct,
    ROUND(x.revenue_yoy, 1) AS revenue_yoy_pct,
    ROUND(x.inventory_yoy - x.revenue_yoy, 1) AS gap_pts
FROM changes AS x
JOIN companies AS c ON c.company_id = x.company_id
WHERE x.fiscal_year >= 2025
ORDER BY c.name, x.fiscal_year, x.fiscal_quarter;

-- name: 09_rolling_12_month_revenue
-- Adding up the latest four quarters removes the holiday spike and shows the trend.
WITH rolling AS (
    SELECT
        company_id, fiscal_year, fiscal_quarter,
        SUM(total_revenue) OVER w AS revenue_12m,
        COUNT(total_revenue) OVER w AS quarters
    FROM quarterly
    WHERE fiscal_year >= 2022
    WINDOW w AS (
        PARTITION BY company_id ORDER BY fiscal_year, fiscal_quarter
        ROWS BETWEEN 3 PRECEDING AND CURRENT ROW
    )
)
SELECT c.name, r.fiscal_year, r.fiscal_quarter, ROUND(r.revenue_12m) AS revenue_12m_musd
FROM rolling AS r
JOIN companies AS c ON c.company_id = r.company_id
WHERE r.quarters = 4
ORDER BY c.name, r.fiscal_year, r.fiscal_quarter;

-- name: 10_kohls_sales_per_store
-- Did Kohl's lose sales because it closed stores?
SELECT
    a.fiscal_year,
    s.stores,
    ROUND(a.long_run_sales) AS sales_musd,
    ROUND(a.long_run_sales / s.stores, 1) AS sales_per_store_musd
FROM annual AS a
JOIN store_counts AS s
  ON  s.company_id = a.company_id
  AND s.fiscal_year = a.fiscal_year
ORDER BY a.fiscal_year;

-- name: 11_growth_rank_by_quarter
-- Who grew fastest each quarter?
WITH growth AS (
    SELECT
        company_id, fiscal_year, fiscal_quarter,
        100.0 * total_revenue / LAG(total_revenue, 4) OVER (
            PARTITION BY company_id ORDER BY fiscal_year, fiscal_quarter
        ) - 100 AS yoy
    FROM quarterly
    WHERE fiscal_year >= 2022
)
SELECT
    g.fiscal_year,
    g.fiscal_quarter,
    RANK() OVER (PARTITION BY g.fiscal_year, g.fiscal_quarter ORDER BY g.yoy DESC) AS growth_rank,
    c.name,
    ROUND(g.yoy, 1) AS yoy_pct
FROM growth AS g
JOIN companies AS c ON c.company_id = g.company_id
WHERE g.yoy IS NOT NULL
ORDER BY g.fiscal_year, g.fiscal_quarter, growth_rank;

-- name: 12_tableau_quarterly
-- One flat table to connect to Tableau. Tableau calculates growth and margins from these columns.
WITH refunds AS (
    SELECT company_id, fiscal_year, fiscal_quarter, SUM(gross_margin_effect_musd) AS refund_musd
    FROM one_time_items
    WHERE item = 'Tariff refunds'
    GROUP BY company_id, fiscal_year, fiscal_quarter
)
SELECT
    c.name AS company,
    q.fiscal_year,
    q.fiscal_quarter,
    q.fiscal_year || ' Q' || q.fiscal_quarter AS period,
    ROUND(q.total_revenue) AS revenue_musd,
    ROUND(ly.total_revenue) AS revenue_last_year_musd,
    ROUND(q.total_revenue - q.cost_of_sales) AS gross_profit_musd,
    COALESCE(r.refund_musd, 0) AS tariff_refund_musd,
    ROUND(q.operating_income) AS operating_income_musd,
    ROUND(q.inventory) AS inventory_musd
FROM quarterly AS q
JOIN companies AS c ON c.company_id = q.company_id
LEFT JOIN quarterly AS ly
  ON  ly.company_id = q.company_id
  AND ly.fiscal_year = q.fiscal_year - 1
  AND ly.fiscal_quarter = q.fiscal_quarter
LEFT JOIN refunds AS r
  ON  r.company_id = q.company_id
  AND r.fiscal_year = q.fiscal_year
  AND r.fiscal_quarter = q.fiscal_quarter
WHERE q.fiscal_year >= 2023
ORDER BY c.name, q.fiscal_year, q.fiscal_quarter;
