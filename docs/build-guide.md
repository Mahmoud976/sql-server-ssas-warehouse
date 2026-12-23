# Build guide: SQL Server, SSIS, SSAS, Power BI

Everything here is free. Nothing needs a licence purchase, a cloud account or a
trial that expires.

| Tool | Edition | Why it is free |
| --- | --- | --- |
| SQL Server 2022 Developer | Developer Edition | Full feature set, licensed for development and test only, not production |
| SQL Server Management Studio | SSMS | Free download |
| Visual Studio 2022 Community | Community | Free for individuals and small teams |
| SQL Server Integration Services Projects | VS extension | Free |
| Microsoft Analysis Services Projects | VS extension | Free |
| Power BI Desktop | Desktop | Free; needs no licence to build a report locally |

Do not put this on a production server: Developer Edition is licensed for
non-production use.

## 1. Install SQL Server and SSMS

1. Download SQL Server 2022 Developer Edition from Microsoft and run the
   installer. Choose **Basic** if you want the defaults.
2. Note the instance name: the default is `localhost` with a named instance
   like `localhost\SQLEXPRESS` if you picked Express.
3. Install SSMS and connect to the instance.

## 2. Create the database and load the warehouse

In SSMS, open and run the scripts in order:

```
sql/01_create_database.sql
sql/02_staging.sql
sql/03_dimensions.sql
sql/04_fact.sql
sql/05_marts.sql
sql/06_quality_checks.sql
sql/07_load_all.sql
```

Each file is idempotent: it drops or replaces what it creates.

## 3. Get the source data as CSV

The pipeline reads one CSV with this header:

```
Invoice,StockCode,Description,Quantity,InvoiceDate,Price,CustomerID,Country,SourceSheet
```

From the UCI *Online Retail II* workbook, export both worksheets into one file
with that header (the DuckDB project in the same portfolio has a script that
does exactly this: `src/retail_dwh/extract.py`). Put it somewhere SQL Server can
read, such as `C:\retail\online_retail_ii.csv`.

Then:

```sql
EXEC dw.usp_load_warehouse @csv_path = 'C:\retail\online_retail_ii.csv';
```

The procedure loads staging, rebuilds the dimensions (product as type 2),
rebuilds the fact, and runs the quality checks. If a critical check fails, the
procedure raises and the numbers never reach a report.

Check the result:

```sql
SELECT * FROM rpt.vw_kpi_summary;
SELECT * FROM rpt.vw_quality_checks WHERE failures > 0;
```

## 4. Build the SSIS package

Full design in `ssis/BUILD.md`. In short:

1. New project: **Integration Services Project**.
2. Two connection managers: an OLE DB one to `RetailWarehouse`, a Flat File one
   to the CSV.
3. One **Execute SQL Task** that runs `dw.usp_load_warehouse`, preceded by a
   **File System Task** that checks the CSV exists.
4. Optional: replace the `BULK INSERT` inside staging with a **Data Flow Task**
   (Flat File Source → Derived Column for `SourceSheet` → OLE DB Destination).
   Doing both is the point: it shows you can load either way.
5. Run the package. A red package means a quality check failed, which is the
   behaviour you want.

## 5. Deploy the SSAS tabular model

1. In Visual Studio, install the **Microsoft Analysis Services Projects**
   extension, then create a **Tabular Model Project** at compatibility level
   1600.
2. Either open `ssas/model.bim` in **Tabular Editor** (free) and save it into the
   project, or rebuild the five tables by hand from the same DDL.
3. Set the workspace server to your instance (`localhost`), then **Deploy**.
4. Check that `dim_date` is marked as the date table: time intelligence will not
   work without it.

The measures are in `ssas/measures.dax`, ready to paste.

## 6. Build the Power BI report

1. Power BI Desktop → **Get Data** → **SQL Server** → server `localhost`,
   database `RetailWarehouse`, and choose **Import** for the model or
   **DirectQuery** against the tabular model.
2. Build three pages: executive overview (cards for net revenue, orders, average
   order value, return rate, then a monthly trend), products (top 20 by revenue,
   with description versions as a talking point), customers (RFM segments).
3. Save the `.pbix` next to the repo and add a screenshot to the README.

## What to say about this project in an interview

- The load is restartable: staging is truncated, dimensions are rebuilt, the
  fact is reloaded with deterministic hash keys, and the type-2 MERGE closes
  changed versions before inserting new ones.
- The quality checks are a view, so the package can fail on them and CI can run
  the same query without SQL Server.
- The semantic layer is separate: measures live in the model, not in the views.
- The numbers reconcile: the monthly view total equals the fact table total, and
  the same figure appears in the DuckDB project built from the same source.
