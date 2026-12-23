-- =============================================================================
-- 02  Staging
-- The SSIS package (or BULK INSERT below) lands the two source worksheets here,
-- typed but otherwise untouched, so every cleaning rule lives in one place.
-- =============================================================================
USE RetailWarehouse;
GO

IF OBJECT_ID('stg.sales_line') IS NOT NULL DROP TABLE stg.sales_line;
CREATE TABLE stg.sales_line
(
    Invoice      NVARCHAR(20)  NOT NULL,
    StockCode    NVARCHAR(20)  NOT NULL,
    Description  NVARCHAR(200) NULL,
    Quantity     INT           NOT NULL,
    InvoiceDate  DATETIME2(0)  NOT NULL,
    Price        DECIMAL(18,4) NOT NULL,
    CustomerID   INT           NULL,
    Country      NVARCHAR(60)  NOT NULL,
    SourceSheet  NVARCHAR(30)  NOT NULL
);
GO

-- Load one CSV per worksheet. In SSIS this is a Flat File Source in a Data Flow
-- Task; from the command line it is BULK INSERT.
-- Point @path at the exported CSV: Invoice,StockCode,Description,Quantity,
-- InvoiceDate,Price,CustomerID,Country,SourceSheet
CREATE OR ALTER PROCEDURE stg.usp_load_sales_line
    @path NVARCHAR(400)
AS
BEGIN
    SET NOCOUNT ON;
    TRUNCATE TABLE stg.sales_line;

    DECLARE @sql NVARCHAR(MAX) = N'
        BULK INSERT stg.sales_line
        FROM ''' + @path + N'''
        WITH (
            FIRSTROW = 2,
            FIELDTERMINATOR = '','',
            ROWTERMINATOR = ''0x0a'',
            CODEPAGE = ''65001'',
            TABLOCK
        );';

    EXEC sp_executesql @sql;
    SELECT COUNT(*) AS rows_loaded FROM stg.sales_line;
END;
GO
