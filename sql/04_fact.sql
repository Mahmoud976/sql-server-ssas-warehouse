-- =============================================================================
-- 04  Fact table and its load
-- Grain: one invoice line. Unique on (invoice_no, line_no).
-- =============================================================================
USE RetailWarehouse;
GO

IF OBJECT_ID('dw.fact_sales') IS NOT NULL DROP TABLE dw.fact_sales;
CREATE TABLE dw.fact_sales
(
    line_id         CHAR(32)      NOT NULL PRIMARY KEY,
    invoice_no      NVARCHAR(20)  NOT NULL,
    line_no         INT           NOT NULL,
    date_key        INT           NOT NULL,
    product_key     INT           NOT NULL,
    customer_key    INT           NOT NULL,
    country_key     INT           NOT NULL,
    invoice_ts      DATETIME2(0)  NOT NULL,
    quantity        INT           NOT NULL,
    price           DECIMAL(18,4) NOT NULL,
    revenue         DECIMAL(18,4) NOT NULL,
    is_return       BIT           NOT NULL,
    is_cancellation BIT           NOT NULL,
    line_type       NVARCHAR(20)  NOT NULL
);
GO

CREATE OR ALTER PROCEDURE dw.usp_load_fact_sales
AS
BEGIN
    SET NOCOUNT ON;
    TRUNCATE TABLE dw.fact_sales;

    ;WITH cleaned AS (
        SELECT s.*,
               ROW_NUMBER() OVER (PARTITION BY s.Invoice ORDER BY s.InvoiceDate, s.StockCode) AS line_no,
               ROW_NUMBER() OVER (PARTITION BY s.Invoice, s.StockCode, s.InvoiceDate, s.Price, s.Quantity
                                  ORDER BY (SELECT NULL)) AS dedupe_rank,
               CASE
                   WHEN s.StockCode IN ('POST','DOT','C2') THEN 'postage'
                   WHEN s.StockCode IN ('BANK CHARGES','AMAZONFEE','CRUK') THEN 'fee'
                   WHEN s.StockCode IN ('ADJUST','M','D') THEN 'adjustment'
                   WHEN s.StockCode IN ('S','PADS') THEN 'sample'
                   WHEN s.StockCode LIKE 'DCGS%' OR s.StockCode LIKE 'GIFT%' THEN 'gift_voucher'
                   WHEN s.StockCode LIKE '[0-9][0-9][0-9][0-9][0-9]%' THEN 'product'
                   ELSE 'unknown'
               END AS line_type
        FROM stg.sales_line s
    ),
    typed AS (
        SELECT c.*,
               -- warehouse notes published in the description column are not products
               CASE
                   WHEN c.line_type = 'product'
                        AND LEN(LTRIM(RTRIM(c.Description))) <= 30
                        AND (LOWER(c.Description) LIKE '%damag%' OR LOWER(c.Description) LIKE '%fault%'
                          OR LOWER(c.Description) LIKE '%wonky%' OR LOWER(c.Description) LIKE '%broken%'
                          OR LOWER(c.Description) LIKE '%missing%' OR LOWER(c.Description) LIKE '%found%'
                          OR LOWER(c.Description) LIKE '%dotcom%'   OR LOWER(c.Description) LIKE '%adjust%'
                          OR LOWER(c.Description) LIKE '%check%'    OR LOWER(c.Description) LIKE '%mixed%'
                          OR LOWER(c.Description) LIKE '%?%')
                   THEN 'adjustment' ELSE c.line_type
               END AS line_type_final
        FROM cleaned c
        WHERE c.dedupe_rank = 1
    )
    INSERT INTO dw.fact_sales
    SELECT CONVERT(CHAR(32), HASHBYTES('MD5',
               CONCAT(t.Invoice, '|', t.StockCode, '|', CONVERT(VARCHAR(30), t.InvoiceDate, 126), '|',
                      t.Quantity, '|', t.Price, '|', t.line_no)), 2),
           t.Invoice,
           t.line_no,
           CAST(FORMAT(t.InvoiceDate, 'yyyyMMdd') AS INT),
           COALESCE(p.product_key, 0),
           COALESCE(cu.customer_key, 0),
           COALESCE(co.country_key, 0),
           t.InvoiceDate,
           t.Quantity,
           t.Price,
           CAST(t.Quantity * t.Price AS DECIMAL(18,4)),
           CASE WHEN t.Quantity < 0 OR t.Invoice LIKE 'C%' THEN 1 ELSE 0 END,
           CASE WHEN t.Invoice LIKE 'C%' THEN 1 ELSE 0 END,
           t.line_type_final
    FROM typed t
    LEFT JOIN dw.dim_product p
           ON p.stock_code = t.StockCode
          AND p.is_current = 1
          AND t.line_type_final = 'product'
    LEFT JOIN dw.dim_customer cu
           ON cu.customer_id = t.CustomerID
    LEFT JOIN dw.dim_country co
           ON co.country = t.Country;
END;
GO
