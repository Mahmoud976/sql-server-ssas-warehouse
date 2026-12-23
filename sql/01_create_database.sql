-- =============================================================================
-- 01  Database and schemas
-- Run in SSMS against a SQL Server instance you can write to.
-- Free option: SQL Server 2022 Developer Edition (non-production licence).
-- =============================================================================
IF DB_ID('RetailWarehouse') IS NULL
BEGIN
    CREATE DATABASE RetailWarehouse;
END;
GO

USE RetailWarehouse;
GO

IF SCHEMA_ID('stg') IS NULL EXEC('CREATE SCHEMA stg');
IF SCHEMA_ID('dw')  IS NULL EXEC('CREATE SCHEMA dw');
IF SCHEMA_ID('rpt') IS NULL EXEC('CREATE SCHEMA rpt');
GO
