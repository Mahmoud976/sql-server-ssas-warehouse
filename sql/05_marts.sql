-- =============================================================================
-- 05  Reporting views
-- The SSAS tabular model and Power BI read these, not the star schema directly,
-- so the business definitions live in one place.
-- =============================================================================
USE RetailWarehouse;
GO

CREATE OR ALTER VIEW rpt.vw_sales_monthly
AS
SELECT d.year_month,
       d.year_num,
       d.month_num,
       CAST(SUM(CASE WHEN f.is_return = 0 AND f.line_type = 'product' THEN f.revenue ELSE 0 END) AS DECIMAL(18,2)) AS gross_revenue,
       CAST(ABS(SUM(CASE WHEN f.is_return = 1 THEN f.revenue ELSE 0 END)) AS DECIMAL(18,2))                        AS return_value,
       COUNT(DISTINCT CASE WHEN f.is_return = 0 THEN f.invoice_no END)                                             AS orders,
       COUNT(DISTINCT CASE WHEN f.is_return = 0 AND f.customer_key > 0 THEN f.customer_key END)                    AS active_customers,
       SUM(CASE WHEN f.is_return = 0 AND f.line_type = 'product' THEN f.quantity ELSE 0 END)                       AS units_sold
FROM dw.fact_sales f
JOIN dw.dim_date d ON d.date_key = f.date_key
GROUP BY d.year_month, d.year_num, d.month_num;
GO

CREATE OR ALTER VIEW rpt.vw_product_performance
AS
SELECT p.stock_code,
       MAX(p.description) AS description,
       CAST(SUM(CASE WHEN f.is_return = 0 THEN f.revenue ELSE 0 END) AS DECIMAL(18,2)) AS revenue,
       SUM(CASE WHEN f.is_return = 0 THEN f.quantity ELSE 0 END)                       AS units_sold,
       COUNT(DISTINCT CASE WHEN f.is_return = 0 THEN f.invoice_no END)                 AS orders,
       RANK() OVER (ORDER BY SUM(CASE WHEN f.is_return = 0 THEN f.revenue ELSE 0 END) DESC) AS revenue_rank
FROM dw.fact_sales f
JOIN dw.dim_product p ON p.product_key = f.product_key
WHERE f.line_type = 'product'
GROUP BY p.stock_code;
GO

CREATE OR ALTER VIEW rpt.vw_country_monthly
AS
SELECT d.year_month,
       c.region,
       c.country,
       CAST(SUM(CASE WHEN f.is_return = 0 THEN f.revenue ELSE 0 END) AS DECIMAL(18,2)) AS revenue,
       COUNT(DISTINCT CASE WHEN f.is_return = 0 THEN f.invoice_no END)                 AS orders
FROM dw.fact_sales f
JOIN dw.dim_date d    ON d.date_key = f.date_key
JOIN dw.dim_country c ON c.country_key = f.country_key
WHERE f.line_type = 'product'
GROUP BY d.year_month, c.region, c.country;
GO

CREATE OR ALTER VIEW rpt.vw_customer_rfm
AS
WITH as_of AS (
    SELECT MAX(invoice_ts) AS snapshot_ts FROM dw.fact_sales
),
base AS (
    SELECT f.customer_key,
           DATEDIFF(DAY, MAX(f.invoice_ts), (SELECT snapshot_ts FROM as_of)) AS recency_days,
           COUNT(DISTINCT f.invoice_no)                                     AS frequency,
           CAST(SUM(f.revenue) AS DECIMAL(18,2))                            AS monetary
    FROM dw.fact_sales f
    WHERE f.customer_key > 0 AND f.is_return = 0 AND f.line_type = 'product'
    GROUP BY f.customer_key
),
scored AS (
    SELECT b.*,
           NTILE(5) OVER (ORDER BY b.recency_days DESC) AS r_score,
           NTILE(5) OVER (ORDER BY b.frequency ASC)     AS f_score,
           NTILE(5) OVER (ORDER BY b.monetary ASC)      AS m_score
    FROM base b
)
SELECT customer_key, recency_days, frequency, monetary, r_score, f_score, m_score,
       CAST((r_score + f_score + m_score) / 3.0 AS DECIMAL(6,2)) AS rfm_score,
       CASE
           WHEN r_score >= 4 AND f_score >= 4 AND m_score >= 4 THEN 'Champions'
           WHEN r_score >= 4 AND f_score >= 3                   THEN 'Loyal'
           WHEN r_score >= 4 AND f_score <= 2                   THEN 'New / promising'
           WHEN r_score <= 2 AND f_score >= 3                   THEN 'At risk'
           WHEN r_score <= 2 AND f_score <= 2                   THEN 'Lost'
           ELSE 'Needs attention'
       END AS segment
FROM scored;
GO

CREATE OR ALTER VIEW rpt.vw_kpi_summary
AS
SELECT COUNT(*)                                                                       AS lines,
       COUNT(DISTINCT f.invoice_no)                                                   AS orders,
       COUNT(DISTINCT CASE WHEN f.customer_key > 0 THEN f.customer_key END)            AS customers,
       CAST(SUM(CASE WHEN f.is_return = 0 AND f.line_type = 'product' THEN f.revenue ELSE 0 END) AS DECIMAL(18,2)) AS gross_revenue,
       CAST(ABS(SUM(CASE WHEN f.is_return = 1 THEN f.revenue ELSE 0 END)) AS DECIMAL(18,2))                        AS return_value
FROM dw.fact_sales f;
GO
