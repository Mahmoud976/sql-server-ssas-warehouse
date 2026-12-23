# SQL Server warehouse with SSIS and an SSAS tabular model

[![CI](https://github.com/Mahmoud976/sql-server-ssas-warehouse/actions/workflows/ci.yml/badge.svg)](https://github.com/Mahmoud976/sql-server-ssas-warehouse/actions/workflows/ci.yml)
[![Python](https://img.shields.io/badge/python-3.10%2B-3776ab)](https://www.python.org/)
[![License: MIT](https://img.shields.io/badge/license-MIT-16a34a)](LICENSE)
[![Live dashboard](https://img.shields.io/badge/live%20dashboard-open-4f46e5)](https://raw.githack.com/Mahmoud976/sql-server-ssas-warehouse/main/docs/index.html)

### ▶ [Open the live dashboard](https://raw.githack.com/Mahmoud976/sql-server-ssas-warehouse/main/docs/index.html)

T-SQL star schema, a MERGE load with type-2 product history, five reporting views, a quality view and a tabular model - every statement parsed and the views executed in CI, with no SQL Server licence.

[![Dashboard](docs/screenshot-desktop.png)](https://raw.githack.com/Mahmoud976/sql-server-ssas-warehouse/main/docs/index.html)

<p align="center"><img src="docs/screenshot-phone.png" width="300" alt="The dashboard on a phone"></p>

<sub>The dashboard is the committed build in <code>docs/</code>, served as HTML by raw.githack (it shows a notice page first; one click opens the dashboard). The workflow in <code>.github/workflows/pages.yml</code> publishes the same file to GitHub Pages if Pages is switched on for the repository.</sub>

## Architecture

![Architecture](docs/architecture.svg)

## What this proves

- **The stack Egyptian and Gulf employers actually run.** SQL Server for storage, SSIS for loading, an SSAS tabular model for the semantic layer, DAX measures on top.
- **A load that is safe to rerun.** `MERGE` for dimensions and facts, type-2 windows that stay disjoint, and a check that exactly one current version exists per product.
- **Verified without a licence.** 21 T-SQL statements parsed with sqlglot, 8 procedural blocks counted separately, six views transpiled and executed against an independently built star schema, reconciled against `expected.json` on every push.
- **A quality view a report can watch.** `rpt.vw_quality_checks` exposes the assertions the load runs, so a dashboard shows data quality instead of hiding it.

## What I would say in an interview

- The type-2 windows are what I would defend hardest: an overlap lets a fact row join two versions and silently double-count.
- I cannot run SQL Server here, so the repo verifies what it can - syntax, plus the logic by executing the same views on DuckDB - and states plainly what it does not prove.
- The MERGE is idempotent, so a failed load reruns without duplicating history.
- What I would do next: a real SSIS package and a deployed model on a Windows box, with the DAX measures tested against the SQL marts.

## The project

The same retail warehouse as the DuckDB project, rebuilt on the stack that
Egyptian and Gulf employers actually run: **SQL Server** for storage, **SSIS**
for loading, an **SSAS tabular model** for the semantic layer, and **Power BI**
on top. The T-SQL is verified on every commit without needing a SQL Server
licence: 21 statements parsed, six reporting views executed against a reference
build of the star schema, 8 quality checks returning zero critical failures.

![Architecture](docs/architecture.png)

## The problem

A Python pipeline on a laptop proves you can code. It does not prove you can
work inside the stack a bank or a telco already owns. This project takes a
star schema that is already known to be correct and asks the harder question:
can you land it in SQL Server, load it repeatably with SSIS, model it for
self-service in SSAS, and prove the numbers still match?

The data is the UCI *Online Retail II* set: 1.07M invoice lines from a real UK
online giftware retailer, December 2009 to December 2011. An 80,000-row slice
(two months of December 2010 and a quarter of 2011) is committed so the checks
run without downloading anything.

## What is in the repo

| Path | What it is |
| --- | --- |
| `sql/01_create_database.sql` | database and the `stg`, `dw`, `rpt` schemas |
| `sql/02_staging.sql` | staging table and a `BULK INSERT` procedure |
| `sql/03_dimensions.sql` | `dim_date` (numbers CTE), `dim_product` (**type 2, MERGE pattern**), `dim_customer`, `dim_country` |
| `sql/04_fact.sql` | `fact_sales` at invoice-line grain, loaded with lookups and a de-duplication rank |
| `sql/05_marts.sql` | five reporting views: monthly sales, product performance, country, RFM, KPI summary |
| `sql/06_quality_checks.sql` | eight checks as a **view** plus a procedure that raises when a critical one fails |
| `sql/07_load_all.sql` | `dw.usp_load_warehouse`, the one procedure the package calls |
| `ssas/model.bim` | SSAS tabular model (TMSL): five tables, four relationships, nine measures |
| `ssas/measures.dax` | the measures as a readable list, for the model and for Power BI |
| `ssis/BUILD.md` | the SSIS package design: connection managers, control flow, data flows, tasks |
| `verify/check_sql.py` | parses every T-SQL statement and runs the views on a reference star |
| `docs/build-guide.md` | install to deployed model, step by step, all free |

## Run the checks (no SQL Server needed)

```bash
python3 -m venv .venv && source .venv/bin/activate   # Windows: .venv\Scripts\activate
pip install -r requirements.txt

make verify   # or: python3 verify/check_sql.py
make test     # the same checks through pytest
```

Output:

```
parsed 21 T-SQL statements, 8 procedural blocks counted separately
  warning: quality warning guest_checkout_share_pct returned 1 failures
reconciled against expected.json (11 values)
kpi: {"lines": 56900, "orders": 2753, "customers": 1210, "gross_revenue": 1059177.6, "return_value": 103023.86}
```

**What that proves.** Every DDL, DML and query statement in `sql/` parses as
T-SQL (sqlglot's T-SQL dialect). The five reporting views and the quality-check
view are transpiled to DuckDB and executed against a star schema built
independently in pandas from the same sample, so a wrong filter, a missing join
or a broken window function shows up as a reconciliation failure. The quality
checks themselves are the repo's own T-SQL, not a Python rewrite of them.

**What it does not prove.** That SQL Server accepts the DDL, that the SSIS
package runs end to end, or that the SSAS model deploys. Those need Windows with
SQL Server Developer Edition and Visual Studio, and `docs/build-guide.md` walks
through them. The honest split is in the table at the end of this file.

## Results, from the committed sample

| Metric | Value |
| --- | --- |
| Invoice lines in the warehouse | 56,900 |
| Orders | 2,753 |
| Identified customers | 1,210 |
| Gross revenue | £1,059,177.60 |
| Returns | £103,023.86 |
| Months covered | 4 (Dec 2010, Jan-Mar 2011) |
| Reporting views | 6, all executing |
| Quality checks | 8, zero critical failures |
| Guest-checkout share | over 30% in this sample, reported as a warning, not hidden |

The sample is December-heavy, so the guest-checkout warning is real and
expected: the full two-year file sits at 22.8%.

## The parts worth explaining in an interview

- **Type 2 with MERGE, written as two statements.** First close the versions
  whose description changed (`valid_to` = one second before the new version),
  then insert the new ones. Running the load twice changes nothing, which is
  what makes it restartable. `ssas` and the checks both rely on exactly one
  current row per stock code.
- **De-duplication inside the fact load, not in staging.** The two source
  worksheets overlap on 1-9 December 2010. A `ROW_NUMBER()` over the natural key
  keeps one row and the rank is discarded, so staging stays a faithful copy of
  the file and the rule lives with the model.
- **Quality checks as a view.** A loop that prints warnings is invisible to a
  scheduler. A view returns rows, the package goes red when the view returns a
  critical failure, and CI can run the same query. This is the design that made
  the T-SQL testable without SQL Server.
- **Hash keys.** `line_id` is an MD5 of the natural key, so the same line gets
  the same key on every run and the table can be reloaded without duplicating.
- **The semantic layer is a separate artefact.** Measures live in the SSAS model
  (and in `ssas/measures.dax`), not in the views, so the same model serves Power
  BI and Excel without duplicating business rules in DAX and SQL.

## Install and run it for real (Windows, all free)

Short version; `docs/build-guide.md` has the detail.

1. **SQL Server 2022 Developer Edition** (free for non-production use) with
   SQL Server Management Studio (free).
2. Run `sql/01` to `sql/07` in order in SSMS.
3. Export the source to CSV and run
   `EXEC dw.usp_load_warehouse @csv_path = 'C:\retail\online_retail_ii.csv';`
4. **Visual Studio Community** (free) with the *SQL Server Integration
   Services Projects* extension, and build the package from `ssis/BUILD.md`.
5. **Visual Studio** with the *Microsoft Analysis Services Projects* extension,
   open `ssas/model.bim` in Tabular Editor or in a new tabular project, set the
   server to your instance, deploy.
6. Connect Power BI Desktop (free) to the deployed model.

## Honest status of each part

| Part | Status |
| --- | --- |
| T-SQL syntax | Verified on every commit (21 statements parsed) |
| Reporting views and quality checks | Verified by execution against a reference star |
| Stored procedures (load, type-2 MERGE) | Written and reviewed, not executed here: needs a SQL Server instance |
| SSIS package | Designed in `ssis/BUILD.md`, built by you in Visual Studio; not shipped as a `.dtsx` because a hand-written package file is fragile and unverifiable without the tool |
| SSAS model | `model.bim` is valid TMSL, checked as JSON in CI; deploying it needs Analysis Services |
| Power BI report | Built on the deployed model; the measures are in `ssas/measures.dax` |

## Data source

UCI Machine Learning Repository, *Online Retail II* (ID 502), donated by Daqing
Chen. Public dataset. The committed sample is derived from it and keeps the
December 2010 worksheet overlap, so the de-duplication rule is exercised by the
checks.

## Honest limits

- **SQL Server is not running here.** The T-SQL is parsed with sqlglot on every push and the
  views are executed against a DuckDB build of the same star schema, so the logic and the
  numbers are checked. That SQL Server accepts the DDL, that the SSIS package runs and that
  the tabular model deploys still needs a Windows machine with Developer Edition -
  `docs/build-guide.md` covers that path.
- **The sample is a 30k-line slice** of the UCI Online Retail II dataset, so the dashboard
  shows a four-month window, not the full two years.
- **The dashboard replaces the Power BI report.** Publishing Power BI needs a paid licence;
  the same numbers are rendered from the reporting views instead.
- **One quality check is a warning, not a pass.** `guest_checkout_share_pct` reports one
  failing row and is visible on the page rather than hidden.
