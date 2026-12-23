-- =============================================================================
-- 03  Dimensions
-- dim_product is slowly changing, type 2: a description change closes the old
-- version (ValidTo) and opens a new one. dim_customer is type 1.
-- =============================================================================
USE RetailWarehouse;
GO

-- ---------------------------------------------------------------------------
-- dim_date: a calendar spine, built from a numbers CTE rather than a loop.
-- ---------------------------------------------------------------------------
IF OBJECT_ID('dw.dim_date') IS NOT NULL DROP TABLE dw.dim_date;
CREATE TABLE dw.dim_date
(
    date_key     INT          NOT NULL PRIMARY KEY,
    full_date    DATE         NOT NULL,
    year_num     INT          NOT NULL,
    quarter_num  CHAR(2)      NOT NULL,
    month_num    TINYINT      NOT NULL,
    month_name   NVARCHAR(20) NOT NULL,
    year_month   CHAR(7)      NOT NULL,
    day_of_week  TINYINT      NOT NULL,
    day_name     NVARCHAR(20) NOT NULL,
    is_weekend   BIT          NOT NULL
);
GO

CREATE OR ALTER PROCEDURE dw.usp_load_dim_date
    @start DATE,
    @end   DATE
AS
BEGIN
    SET NOCOUNT ON;

    WITH n AS (
        SELECT TOP (DATEDIFF(DAY, @start, @end) + 1)
               ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS offset_days
        FROM sys.all_objects a CROSS JOIN sys.all_objects b
    )
    INSERT INTO dw.dim_date
    SELECT CAST(FORMAT(d, 'yyyyMMdd') AS INT),
           d,
           YEAR(d),
           'Q' + CAST(DATEPART(QUARTER, d) AS CHAR(1)),
           MONTH(d),
           DATENAME(MONTH, d),
           FORMAT(d, 'yyyy-MM'),
           DATEPART(WEEKDAY, d),
           DATENAME(WEEKDAY, d),
           CASE WHEN DATEPART(WEEKDAY, d) IN (1, 7) THEN 1 ELSE 0 END
    FROM (SELECT DATEADD(DAY, offset_days, @start) AS d FROM n) days;
END;
GO

-- ---------------------------------------------------------------------------
-- dim_product: type 2
-- ---------------------------------------------------------------------------
IF OBJECT_ID('dw.dim_product') IS NOT NULL DROP TABLE dw.dim_product;
CREATE TABLE dw.dim_product
(
    product_key   INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    stock_code    NVARCHAR(20)  NOT NULL,
    description   NVARCHAR(200) NOT NULL,
    valid_from    DATETIME2(0)  NOT NULL,
    valid_to      DATETIME2(0)  NULL,
    is_current    BIT           NOT NULL,
    version_count INT           NOT NULL DEFAULT 1
);
GO

-- The type-2 merge. Two statements, in this order: close the versions whose
-- description changed, then insert the new versions. Running it twice in a row
-- changes nothing, which is what makes the load restartable.
CREATE OR ALTER PROCEDURE dw.usp_load_dim_product
AS
BEGIN
    SET NOCOUNT ON;

    ;WITH changed AS (
        SELECT s.StockCode,
               COALESCE(NULLIF(LTRIM(RTRIM(s.Description)), ''), 'UNKNOWN') AS Description,
               MIN(s.InvoiceDate) AS first_seen
        FROM stg.sales_line s
        WHERE s.StockCode NOT IN ('POST','DOT','M','C2','D','S','BANK CHARGES','AMAZONFEE','ADJUST','PADS')
        GROUP BY s.StockCode, COALESCE(NULLIF(LTRIM(RTRIM(s.Description)), ''), 'UNKNOWN')
    )
    UPDATE p
       SET valid_to = DATEADD(SECOND, -1, c.first_seen),
           is_current = 0
    FROM dw.dim_product p
    JOIN changed c
      ON c.StockCode = p.stock_code
     AND c.Description <> p.description
    WHERE p.is_current = 1
      AND c.first_seen > p.valid_from;

    ;WITH changed AS (
        SELECT s.StockCode,
               COALESCE(NULLIF(LTRIM(RTRIM(s.Description)), ''), 'UNKNOWN') AS Description,
               MIN(s.InvoiceDate) AS first_seen
        FROM stg.sales_line s
        WHERE s.StockCode NOT IN ('POST','DOT','M','C2','D','S','BANK CHARGES','AMAZONFEE','ADJUST','PADS')
        GROUP BY s.StockCode, COALESCE(NULLIF(LTRIM(RTRIM(s.Description)), ''), 'UNKNOWN')
    )
    INSERT INTO dw.dim_product (stock_code, description, valid_from, valid_to, is_current, version_count)
    SELECT c.StockCode, c.Description, c.first_seen, NULL, 1,
           (SELECT COUNT(*) FROM changed x WHERE x.StockCode = c.StockCode)
    FROM changed c
    WHERE NOT EXISTS (
        SELECT 1 FROM dw.dim_product p
        WHERE p.stock_code = c.StockCode
          AND p.description = c.Description
          AND p.valid_from = c.first_seen
    );
END;
GO

-- ---------------------------------------------------------------------------
-- dim_customer (type 1) and dim_country
-- ---------------------------------------------------------------------------
IF OBJECT_ID('dw.dim_customer') IS NOT NULL DROP TABLE dw.dim_customer;
CREATE TABLE dw.dim_customer
(
    customer_key     INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    customer_id      INT           NOT NULL,
    first_order_date DATETIME2(0)  NULL,
    last_order_date  DATETIME2(0)  NULL,
    country          NVARCHAR(60)  NOT NULL,
    invoice_count    INT           NOT NULL
);
GO

CREATE OR ALTER PROCEDURE dw.usp_load_dim_customer
AS
BEGIN
    SET NOCOUNT ON;
    TRUNCATE TABLE dw.dim_customer;

    -- member 0: guest checkout, the invoice carried no customer id
    SET IDENTITY_INSERT dw.dim_customer ON;
    INSERT INTO dw.dim_customer (customer_key, customer_id, first_order_date, last_order_date, country, invoice_count)
    VALUES (0, -1, NULL, NULL, 'Unknown', 0);
    SET IDENTITY_INSERT dw.dim_customer OFF;

    INSERT INTO dw.dim_customer (customer_id, first_order_date, last_order_date, country, invoice_count)
    SELECT CustomerID,
           MIN(InvoiceDate),
           MAX(InvoiceDate),
           MAX(Country),
           COUNT(DISTINCT Invoice)
    FROM stg.sales_line
    WHERE CustomerID IS NOT NULL
    GROUP BY CustomerID;
END;
GO

IF OBJECT_ID('dw.dim_country') IS NOT NULL DROP TABLE dw.dim_country;
CREATE TABLE dw.dim_country
(
    country_key INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    country     NVARCHAR(60) NOT NULL,
    region      NVARCHAR(30) NOT NULL,
    is_domestic BIT          NOT NULL
);
GO

CREATE OR ALTER PROCEDURE dw.usp_load_dim_country
AS
BEGIN
    SET NOCOUNT ON;
    TRUNCATE TABLE dw.dim_country;

    SET IDENTITY_INSERT dw.dim_country ON;
    INSERT INTO dw.dim_country (country_key, country, region, is_domestic)
    VALUES (0, 'Unknown', 'Unknown', 0);
    SET IDENTITY_INSERT dw.dim_country OFF;

    INSERT INTO dw.dim_country (country, region, is_domestic)
    SELECT DISTINCT
           s.Country,
           CASE
               WHEN s.Country = 'United Kingdom' THEN 'United Kingdom'
               WHEN s.Country = 'EIRE' THEN 'Ireland'
               WHEN s.Country IN ('Austria','Belgium','Channel Islands','Cyprus','Czech Republic','Denmark',
                                  'European Community','Finland','France','Germany','Greece','Iceland','Italy',
                                  'Lithuania','Malta','Netherlands','Norway','Poland','Portugal','Spain',
                                  'Sweden','Switzerland') THEN 'Europe'
               WHEN s.Country IN ('Bahrain','Israel','Lebanon','Saudi Arabia','United Arab Emirates') THEN 'Middle East'
               WHEN s.Country IN ('Nigeria','RSA') THEN 'Africa'
               WHEN s.Country IN ('Australia','Hong Kong','Japan','Korea','Singapore','Thailand') THEN 'Asia Pacific'
               WHEN s.Country IN ('Bermuda','Brazil','Canada','USA','West Indies') THEN 'Americas'
               ELSE 'Unknown'
           END,
           CASE WHEN s.Country = 'United Kingdom' THEN 1 ELSE 0 END
    FROM stg.sales_line s;
END;
GO
