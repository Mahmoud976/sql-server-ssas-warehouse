-- =============================================================================
-- 07  Orchestration
-- One procedure that runs the whole load in order. This is what the SSIS
-- package's single Execute SQL Task calls, and what you run by hand in SSMS.
-- =============================================================================
USE RetailWarehouse;
GO

CREATE OR ALTER PROCEDURE dw.usp_load_warehouse
    @csv_path NVARCHAR(400),
    @start_date DATE = '2009-12-01',
    @end_date   DATE = '2011-12-09'
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @t0 DATETIME2 = SYSUTCDATETIME();

    PRINT CONCAT('load started ', @t0);

    EXEC stg.usp_load_sales_line @path = @csv_path;

    TRUNCATE TABLE dw.dim_date;
    EXEC dw.usp_load_dim_date @start = @start_date, @end = @end_date;

    TRUNCATE TABLE dw.dim_product;
    EXEC dw.usp_load_dim_product;      -- type 2: closes changed versions, inserts new ones
    EXEC dw.usp_load_dim_customer;
    EXEC dw.usp_load_dim_country;

    EXEC dw.usp_load_fact_sales;
    EXEC dw.usp_run_quality_checks;

    PRINT CONCAT('load finished in ', DATEDIFF(SECOND, @t0, SYSUTCDATETIME()), ' seconds');
END;
GO

-- Run it:
-- EXEC dw.usp_load_warehouse @csv_path = 'C:\retail\online_retail_ii.csv';
