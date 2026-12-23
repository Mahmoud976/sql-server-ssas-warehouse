-- =============================================================================
-- 06  Data quality checks
-- Written as a view, not a loop, so the checks are a query: CI can run them
-- without SQL Server, and SSIS fails the package when a critical check returns
-- more than zero failures.
-- =============================================================================
USE RetailWarehouse;
GO

CREATE OR ALTER VIEW rpt.vw_quality_checks
AS
SELECT 'fact_has_rows' AS check_name, 'critical' AS severity,
       CASE WHEN (SELECT COUNT(*) FROM dw.fact_sales) = 0 THEN 1 ELSE 0 END AS failures,
       'the fact table loaded something' AS detail
UNION ALL
SELECT 'no_duplicate_invoice_lines', 'critical',
       (SELECT COUNT(*) FROM (
           SELECT invoice_no, line_no FROM dw.fact_sales
           GROUP BY invoice_no, line_no HAVING COUNT(*) > 1) d),
       'one row per invoice line'
UNION ALL
SELECT 'no_orphan_foreign_keys', 'critical',
       (SELECT COUNT(*) FROM dw.fact_sales f
        LEFT JOIN dw.dim_date d     ON d.date_key = f.date_key
        LEFT JOIN dw.dim_product p  ON p.product_key = f.product_key
        LEFT JOIN dw.dim_customer c ON c.customer_key = f.customer_key
        LEFT JOIN dw.dim_country o  ON o.country_key = f.country_key
        WHERE d.date_key IS NULL OR p.product_key IS NULL
           OR c.customer_key IS NULL OR o.country_key IS NULL),
       'every key resolves to a dimension member'
UNION ALL
SELECT 'revenue_equals_quantity_times_price', 'critical',
       (SELECT COUNT(*) FROM dw.fact_sales WHERE ABS(revenue - quantity * price) > 0.011),
       'the stored measure matches the arithmetic'
UNION ALL
SELECT 'one_current_product_version', 'critical',
       (SELECT COUNT(*) FROM (
           SELECT stock_code FROM dw.dim_product WHERE is_current = 1
           GROUP BY stock_code HAVING COUNT(*) <> 1) m),
       'exactly one current version per product'
UNION ALL
SELECT 'product_versions_do_not_overlap', 'critical',
       (SELECT COUNT(*) FROM dw.dim_product a
        JOIN dw.dim_product b
          ON a.stock_code = b.stock_code AND a.product_key < b.product_key
        WHERE a.valid_from <= COALESCE(b.valid_to, CAST('2999-12-31' AS DATETIME2))
          AND b.valid_from <= COALESCE(a.valid_to, CAST('2999-12-31' AS DATETIME2))),
       'type-2 windows are disjoint'
UNION ALL
SELECT 'monthly_view_reconciles_to_fact', 'critical',
       CASE WHEN ABS(
              (SELECT COALESCE(SUM(gross_revenue), 0) FROM rpt.vw_sales_monthly)
            - (SELECT COALESCE(SUM(revenue), 0) FROM dw.fact_sales
               WHERE is_return = 0 AND line_type = 'product')) > 5
            THEN 1 ELSE 0 END,
       'the reporting view adds up to the fact table'
UNION ALL
SELECT 'guest_checkout_share_pct', 'warning',
       CASE WHEN (SELECT CAST(100.0 * SUM(CASE WHEN customer_key = 0 THEN 1 ELSE 0 END) / COUNT(*)
                                     AS DECIMAL(6,2))
                  FROM dw.fact_sales) > 30 THEN 1 ELSE 0 END,
       'guest checkout stays under a third of the lines';
GO

CREATE OR ALTER PROCEDURE dw.usp_run_quality_checks
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @critical INT = (
        SELECT COUNT(*) FROM rpt.vw_quality_checks
        WHERE severity = 'critical' AND failures > 0
    );

    IF @critical > 0
    BEGIN
        DECLARE @msg NVARCHAR(400) = CONCAT('quality: ', @critical, ' critical check(s) failed');
        RAISERROR(@msg, 16, 1);
        RETURN;
    END;

    PRINT 'quality: all critical checks passed';
END;
GO
