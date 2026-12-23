# The SSIS package

This file is the design of the package, not a `.dtsx`. A package file is XML
that only Visual Studio writes reliably, and a hand-written one cannot be
verified without the tool, so shipping one would be a file that might not open.
Build it from this page in about 45 minutes; everything the tasks run is already
in `sql/`.

## Project

- **Integration Services Project**, target SQL Server 2022.
- Two connection managers:
  - `RetailWarehouse` — OLE DB, `localhost`, database `RetailWarehouse`,
    Windows authentication.
  - `SourceCsv` — Flat File, path held in a package parameter `CsvPath`,
    code page 65001 (UTF-8), comma delimited, first row has column names,
    column names and types matching `stg.sales_line`.

## Parameters

| Parameter | Type | Example |
| --- | --- | --- |
| `CsvPath` | String | `C:\retail\online_retail_ii.csv` |
| `StartDate` | DateTime | `2009-12-01` |
| `EndDate` | DateTime | `2011-12-09` |

## Control flow

```
[File System Task: check the CSV exists]
        │ (success)
        ▼
[Execute SQL Task: EXEC dw.usp_load_warehouse @csv_path = ?, @start_date = ?, @end_date = ?]
        │
        ▼
[Execute SQL Task: SELECT COUNT(*) FROM rpt.vw_quality_checks WHERE severity = 'critical' AND failures > 0]
        │ result = 0            │ result > 0
        ▼                       ▼
[Precedence: success]     [Precedence: failure → Send Mail Task / stop]
```

The middle task is one call into `dw.usp_load_warehouse`, which itself runs
staging, the dimensions, the fact and the quality checks in the right order.
Keeping the orchestration in T-SQL rather than in twenty SSIS tasks is a
deliberate choice: the procedure can be run and tested from SSMS, and the
package stays readable.

## The optional Data Flow

The `BULK INSERT` inside `stg.usp_load_sales_line` is the fast path. Building the
same load as a Data Flow Task is worth doing once, because it is what most
interviewers will ask about:

```
Flat File Source (SourceCsv)
    → Data Conversion (CustomerID to INT, Quantity to INT, Price to DECIMAL(18,4))
    → Derived Column (SourceSheet = "Year 2009-2010")
    → Lookup on dw.dim_product (stock_code, is_current = 1) → product_key
    → Lookup on dw.dim_customer (customer_id)               → customer_key
    → OLE DB Destination (dw.fact_sales)
```

Point the lookups at the dimensions **after** the dimension loads have run, and
set the lookup to "Redirect rows to no match output" into a `dim_customer`
placeholder insert, so a new customer never kills the load.

## What to show in an interview

- Two ways to load the same table, and why the procedure wins for a batch this
  size.
- The package fails on a quality check rather than publishing wrong numbers.
- Parameters instead of hard-coded paths, so the same package runs for another
  month.
- The load is restartable: run it twice, get the same row counts.
