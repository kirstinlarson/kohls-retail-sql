-- Views that turn the raw facts into one tidy row per company and quarter.

DROP VIEW IF EXISTS quarterly;
DROP VIEW IF EXISTS quarter_values;
DROP VIEW IF EXISTS annual;

-- Companies report quarters 1 to 3, then a full year. Quarter 4 (the holidays)
-- has to be calculated: full year minus the first three quarters.
CREATE VIEW quarter_values AS
SELECT company_id, metric, fiscal_year, fiscal_quarter, value_musd
FROM facts
WHERE period_type = 'quarter' AND fiscal_quarter <= 3

UNION ALL

SELECT y.company_id, y.metric, y.fiscal_year, 4, y.value_musd - SUM(q.value_musd)
FROM facts AS y
JOIN facts AS q
  ON  q.company_id = y.company_id
  AND q.metric = y.metric
  AND q.fiscal_year = y.fiscal_year
  AND q.period_type = 'quarter'
  AND q.fiscal_quarter <= 3
WHERE y.period_type = 'year'
GROUP BY y.company_id, y.metric, y.fiscal_year, y.value_musd
HAVING COUNT(*) = 3          -- only when all three quarters are present

UNION ALL

-- Inventory is a balance on one date, so quarter 4 needs no calculation.
SELECT company_id, metric, fiscal_year, fiscal_quarter, value_musd
FROM facts
WHERE period_type = 'point';

-- One column per metric.
CREATE VIEW quarterly AS
SELECT
    company_id,
    fiscal_year,
    fiscal_quarter,
    MAX(CASE WHEN metric = 'total_revenue'    THEN value_musd END) AS total_revenue,
    MAX(CASE WHEN metric = 'cost_of_sales'    THEN value_musd END) AS cost_of_sales,
    MAX(CASE WHEN metric = 'operating_income' THEN value_musd END) AS operating_income,
    MAX(CASE WHEN metric = 'inventory'        THEN value_musd END) AS inventory
FROM quarter_values
GROUP BY company_id, fiscal_year, fiscal_quarter;

CREATE VIEW annual AS
SELECT
    company_id,
    fiscal_year,
    MAX(CASE WHEN metric = 'long_run_sales'   THEN value_musd END) AS long_run_sales,
    MAX(CASE WHEN metric = 'total_revenue'    THEN value_musd END) AS total_revenue,
    MAX(CASE WHEN metric = 'cost_of_sales'    THEN value_musd END) AS cost_of_sales,
    MAX(CASE WHEN metric = 'operating_income' THEN value_musd END) AS operating_income
FROM facts
WHERE period_type = 'year'
GROUP BY company_id, fiscal_year;
