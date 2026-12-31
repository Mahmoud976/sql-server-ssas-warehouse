<div align="center">

<img src="https://capsule-render.vercel.app/api?type=waving&amp;color=gradient&amp;customColorList=12,16,22&amp;height=210&amp;section=header&amp;text=SQL%20Server%20Warehouse&amp;fontSize=48&amp;fontColor=ffffff&amp;animation=scaleIn&amp;fontAlignY=36&amp;desc=T-SQL%20star%20schema%20%C2%B7%20SSIS%20load%20%C2%B7%20SSAS%20tabular%20model%20%C2%B7%20verified%20without%20a%20licence&amp;descSize=18&amp;descAlignY=60" width="100%" alt="SQL Server warehouse with SSIS and SSAS"/>

<a href="https://raw.githack.com/Mahmoud976/sql-server-ssas-warehouse/main/docs/index.html">
<img src="https://raw.githack.com/Mahmoud976/sql-server-ssas-warehouse/main/docs/screenshot-desktop.png" alt="The warehouse dashboard, built from the T-SQL reporting views" width="92%"/>
</a>

<a href="https://github.com/Mahmoud976/sql-server-ssas-warehouse">
<img src="https://readme-typing-svg.demolab.com?font=Fira+Code&amp;weight=600&amp;size=22&amp;pause=1100&amp;color=1F6FEB&amp;center=true&amp;vCenter=true&amp;width=900&amp;height=40&amp;lines=The+stack+banks+and+telcos+actually+run;Type-2+product+history+closed+and+reopened+by+MERGE;21+T-SQL+statements+parsed+on+every+push;Six+views+executed+against+a+reference+star+schema" alt="SQL Server warehouse typing animation"/>
</a>

<br/>

![SQL Server](https://img.shields.io/badge/SQL%20Server-2022-CC2927?style=for-the-badge&logo=microsoftsqlserver&logoColor=white)
![T-SQL](https://img.shields.io/badge/T--SQL-DDL%20%2B%20MERGE-4479A1?style=for-the-badge&logo=mysql&logoColor=white)
![SSIS](https://img.shields.io/badge/SSIS-load%20design-0078D4?style=for-the-badge&logo=microsoft&logoColor=white)
![SSAS](https://img.shields.io/badge/SSAS-tabular%20model-F2C811?style=for-the-badge&logo=powerbi&logoColor=black)
![DAX](https://img.shields.io/badge/DAX-measures-FFB300?style=for-the-badge)
![Python](https://img.shields.io/badge/Python-verification-3776AB?style=for-the-badge&logo=python&logoColor=white)

![CI](https://img.shields.io/badge/CI-parse%20%2B%20execute-2EA44F?style=flat-square&logo=githubactions&logoColor=white)
![Quality](https://img.shields.io/badge/quality-8%20checks%2C%200%20critical-1F6FEB?style=flat-square)
![Licence](https://img.shields.io/badge/licence-MIT-16A34A?style=flat-square)

<br/>

<table align="center">
<tr>
<td align="center"><h2>21</h2><sub>T-SQL statements parsed</sub></td>
<td align="center"><h2>6</h2><sub>views executed</sub></td>
<td align="center"><h2>8</h2><sub>quality checks</sub></td>
<td align="center"><h2>56,900</h2><sub>invoice lines</sub></td>
<td align="center"><h2>£1.06M</h2><sub>gross revenue</sub></td>
<td align="center"><h2>0</h2><sub>SQL Server licences needed</sub></td>
</tr>
</table>

<br/>

**[Live dashboard](https://raw.githack.com/Mahmoud976/sql-server-ssas-warehouse/main/docs/index.html)** · [Overview](#overview) · [The problem](#problem) · [What is in the repo](#contents) · [What the checks prove](#checks) · [Results](#results) · [Decisions](#decisions) · [Run the checks](#run-it) · [Install for real](#install) · [Honest status](#status) · [Limits](#limits)

</div>

<br/>

<a id="overview"></a>

<img src="https://capsule-render.vercel.app/api?type=rect&amp;section=header&amp;text=Overview&amp;fontSize=34&amp;color=gradient&amp;customColorList=12%2C16%2C22&amp;height=70&amp;fontColor=ffffff&amp;animation=scaleIn&amp;fontAlignY=52" width="100%" alt="Overview"/>

The same retail warehouse as the DuckDB project, rebuilt on the stack that Egyptian and Gulf employers actually run: **SQL Server** for storage, **SSIS** for loading, an **SSAS tabular model** for the semantic layer, and **Power BI** on top. The T-SQL is verified on every commit without needing a SQL Server licence: 21 statements parsed, six reporting views executed against a reference build of the star schema, 8 quality checks returning zero critical failures.

| | |
|---|---|
| **Stack** | SQL Server 2022 schemas and DDL, T-SQL `MERGE` loads, SSIS package design, SSAS tabular (TMSL), DAX, Power BI |
| **Model** | `dim_date`, `dim_product` (type 2), `dim_customer`, `dim_country`, `fact_sales` at invoice-line grain |
| **Reporting** | Six views in `rpt`, including a quality view a report can watch |
| **Verification** | sqlglot parses every statement as T-SQL; the views are transpiled to DuckDB and executed against an independently built star |
| **Data** | UCI Online Retail II, an 80,000-row slice committed so the checks need no download |
| **Licence** | MIT for the code; SQL Server Developer Edition is free for non-production use |

<br/>

<a id="problem"></a>

<img src="https://capsule-render.vercel.app/api?type=rect&amp;section=header&amp;text=The%20Problem&amp;fontSize=34&amp;color=gradient&amp;customColorList=12%2C16%2C22&amp;height=70&amp;fontColor=ffffff&amp;animation=scaleIn&amp;fontAlignY=52" width="100%" alt="The Problem"/>

A Python pipeline on a laptop proves you can code. It does not prove you can work inside the stack a bank or a telco already owns. This project takes a star schema that is already known to be correct and asks the harder question: can you land it in SQL Server, load it repeatably with SSIS, model it for self-service in SSAS, and prove the numbers still match?

The data is the UCI *Online Retail II* set: 1.07M invoice lines from a real UK online giftware retailer, December 2009 to December 2011. An 80,000-row slice (two months of December 2010 and a quarter of 2011) is committed so the checks run without downloading anything.

<br/>

<a id="contents"></a>

<img src="https://capsule-render.vercel.app/api?type=rect&amp;section=header&amp;text=What%20Is%20in%20the%20Repository&amp;fontSize=32&amp;color=gradient&amp;customColorList=12%2C16%2C22&amp;height=70&amp;fontColor=ffffff&amp;animation=scaleIn&amp;fontAlignY=52" width="100%" alt="What Is in the Repository"/>

| Path | What it is |
| --- | --- |
| `sql/01_create_database.sql` | database and the `stg`, `dw`, `rpt` schemas |
| `sql/02_staging.sql` | staging table and a `BULK INSERT` procedure |
| `sql/03_dimensions.sql` | `dim_date` (numbers CTE), `dim_product` (**type 2, MERGE pattern**), `dim_customer`, `dim_country` |
| `sql/04_fact.sql` | `fact_sales` at invoice-line grain, loaded with lookups and a de-duplication rank |
| `sql/05_marts.sql` | five reporting views: monthly sales, product performance, country, RFM, KPI summary |
| `sql/06_quality_checks.sql` | eight checks as a **view** plus a procedure that raises when a critical one fails |
| `sql/07_load_all.sql` | `dw.usp_load_warehouse`, the one procedure the package calls |
| `ssas/model.bim` | SSAS tabular model (TMSL): five tables, four relationships, the measures |
| `ssas/measures.dax` | the measures as a readable list, for the model and for Power BI |
| `ssis/BUILD.md` | the SSIS package design: connection managers, control flow, data flows, tasks |
| `verify/check_sql.py` | parses every T-SQL statement and runs the views on a reference star |
| `verify/expected.json` | the numbers the views must reproduce |
| `docs/build-guide.md` | install to deployed model, step by step, all free |

```mermaid
flowchart LR
    CSV["Online Retail II\nCSV export"] --> STG["stg.staging\nBULK INSERT"]
    STG --> DIM["dw.dim_*<br/>MERGE, type 2 on product"]
    STG --> FACT["dw.fact_sales<br/>lookups + dedup rank"]
    DIM --> FACT
    FACT --> V["rpt.vw_* reporting views"]
    FACT --> Q["rpt.vw_quality_checks"]
    V --> BI["Power BI report"]
    DIM --> SSAS["SSAS tabular model"]
    FACT --> SSAS
    SSAS --> DAX["DAX measures"]
    DAX --> BI
```

**Architecture:** [docs/architecture.svg](docs/architecture.svg)

<br/>

<a id="checks"></a>

<img src="https://capsule-render.vercel.app/api?type=rect&amp;section=header&amp;text=What%20the%20Checks%20Prove&amp;fontSize=34&amp;color=gradient&amp;customColorList=12%2C16%2C22&amp;height=70&amp;fontColor=ffffff&amp;animation=scaleIn&amp;fontAlignY=52" width="100%" alt="What the Checks Prove"/>

```bash
make verify   # or: python3 verify/check_sql.py
make test     # the same checks through pytest
```

```text
parsed 21 T-SQL statements, 8 procedural blocks counted separately
  warning: quality warning guest_checkout_share_pct returned 1 failures
reconciled against expected.json (11 values)
kpi: {"lines": 56900, "orders": 2753, "customers": 1210, "gross_revenue": 1059177.6, "return_value": 103023.86}
```

**What that proves.** Every DDL, DML and query statement in `sql/` parses as T-SQL (sqlglot's T-SQL dialect). The five reporting views and the quality-check view are transpiled to DuckDB and executed against a star schema built independently in pandas from the same sample, so a wrong filter, a missing join or a broken window function shows up as a reconciliation failure. The quality checks themselves are the repo's own T-SQL, not a Python rewrite of them.

**What it does not prove.** That SQL Server accepts the DDL, that the SSIS package runs end to end, or that the SSAS model deploys. Those need Windows with SQL Server Developer Edition and Visual Studio, and `docs/build-guide.md` walks through them. The honest split is in [Honest status](#status).

<br/>

<a id="results"></a>

<img src="https://capsule-render.vercel.app/api?type=rect&amp;section=header&amp;text=Results%20from%20the%20Committed%20Sample&amp;fontSize=30&amp;color=gradient&amp;customColorList=12%2C16%2C22&amp;height=70&amp;fontColor=ffffff&amp;animation=scaleIn&amp;fontAlignY=52" width="100%" alt="Results from the Committed Sample"/>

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

The sample is December-heavy, so the guest-checkout warning is real and expected: the full two-year file sits at 22.8%.

<br/>

<a id="decisions"></a>

<img src="https://capsule-render.vercel.app/api?type=rect&amp;section=header&amp;text=Decisions%20Worth%20Defending&amp;fontSize=34&amp;color=gradient&amp;customColorList=12%2C16%2C22&amp;height=70&amp;fontColor=ffffff&amp;animation=scaleIn&amp;fontAlignY=52" width="100%" alt="Decisions Worth Defending"/>

- **Type 2 with MERGE, written as two statements.** First close the versions whose description changed (`valid_to` = one second before the new version), then insert the new ones. Running the load twice changes nothing, which is what makes it restartable. `ssas` and the checks both rely on exactly one current row per stock code.
- **De-duplication inside the fact load, not in staging.** The two source worksheets overlap on 1-9 December 2010. A `ROW_NUMBER()` over the natural key keeps one row and the rank is discarded, so staging stays a faithful copy of the file and the rule lives with the model.
- **Quality checks as a view.** A loop that prints warnings is invisible to a scheduler. A view returns rows, the package goes red when the view returns a critical failure, and CI can run the same query. This is the design that made the T-SQL testable without SQL Server.
- **Hash keys.** `line_id` is an MD5 of the natural key, so the same line gets the same key on every run and the table can be reloaded without duplicating.
- **The semantic layer is a separate artefact.** Measures live in the SSAS model (and in `ssas/measures.dax`), not in the views, so the same model serves Power BI and Excel without duplicating business rules in DAX and SQL.

<br/>

<a id="run-it"></a>

<img src="https://capsule-render.vercel.app/api?type=rect&amp;section=header&amp;text=Run%20the%20Checks%20(No%20SQL%20Server%20Needed)&amp;fontSize=30&amp;color=gradient&amp;customColorList=12%2C16%2C22&amp;height=70&amp;fontColor=ffffff&amp;animation=scaleIn&amp;fontAlignY=52" width="100%" alt="Run the Checks"/>

```bash
python3 -m venv .venv && source .venv/bin/activate   # Windows: .venv\Scripts\activate
pip install -r requirements.txt

make verify   # parse every T-SQL file and run the views against the sample
make test     # the same checks through pytest
make demo     # rebuild docs/index.html from the reporting views
```

| Command | What it does |
|---|---|
| `make verify` | Parse every T-SQL file and execute the views against the sample |
| `make test` | The same checks through pytest |
| `make demo` | Rebuild the committed dashboard from the reporting views |
| `make clean` | Remove generated artefacts |

<br/>

<a id="install"></a>

<img src="https://capsule-render.vercel.app/api?type=rect&amp;section=header&amp;text=Install%20and%20Run%20It%20for%20Real&amp;fontSize=30&amp;color=gradient&amp;customColorList=12%2C16%2C22&amp;height=70&amp;fontColor=ffffff&amp;animation=scaleIn&amp;fontAlignY=52" width="100%" alt="Install and Run It for Real"/>

Windows, all free; `docs/build-guide.md` has the detail.

1. **SQL Server 2022 Developer Edition** (free for non-production use) with SQL Server Management Studio (free).
2. Run `sql/01` to `sql/07` in order in SSMS.
3. Export the source to CSV and run `EXEC dw.usp_load_warehouse @csv_path = 'C:\retail\online_retail_ii.csv';`
4. **Visual Studio Community** (free) with the *SQL Server Integration Services Projects* extension, and build the package from `ssis/BUILD.md`.
5. **Visual Studio** with the *Microsoft Analysis Services Projects* extension, open `ssas/model.bim` in Tabular Editor or in a new tabular project, set the server to your instance, deploy.
6. Connect Power BI Desktop (free) to the deployed model.

<br/>

<a id="status"></a>

<img src="https://capsule-render.vercel.app/api?type=rect&amp;section=header&amp;text=Honest%20Status%20of%20Each%20Part&amp;fontSize=32&amp;color=gradient&amp;customColorList=12%2C16%2C22&amp;height=70&amp;fontColor=ffffff&amp;animation=scaleIn&amp;fontAlignY=52" width="100%" alt="Honest Status of Each Part"/>

| Part | Status |
| --- | --- |
| T-SQL syntax | Verified on every commit (21 statements parsed) |
| Reporting views and quality checks | Verified by execution against a reference star |
| Stored procedures (load, type-2 MERGE) | Written and reviewed, not executed here: needs a SQL Server instance |
| SSIS package | Designed in `ssis/BUILD.md`, built by you in Visual Studio; not shipped as a `.dtsx` because a hand-written package file is fragile and unverifiable without the tool |
| SSAS model | `model.bim` is valid TMSL, checked as JSON in CI; deploying it needs Analysis Services |
| Power BI report | Built on the deployed model; the measures are in `ssas/measures.dax` |

<br/>

<a id="limits"></a>

<img src="https://capsule-render.vercel.app/api?type=rect&amp;section=header&amp;text=Limits&amp;fontSize=34&amp;color=gradient&amp;customColorList=12%2C16%2C22&amp;height=70&amp;fontColor=ffffff&amp;animation=scaleIn&amp;fontAlignY=52" width="100%" alt="Limits"/>

- **SQL Server is not running here.** The T-SQL is parsed with sqlglot on every push and the views are executed against a DuckDB build of the same star schema, so the logic and the numbers are checked. That SQL Server accepts the DDL, that the SSIS package runs and that the tabular model deploys still needs a Windows machine with Developer Edition; `docs/build-guide.md` covers that path.
- **The sample is a 30k-line slice** of the UCI Online Retail II dataset, so the dashboard shows a four-month window, not the full two years.
- **The dashboard replaces the Power BI report.** Publishing Power BI needs a paid licence; the same numbers are rendered from the reporting views instead.
- **One quality check is a warning, not a pass.** `guest_checkout_share_pct` reports one failing row and is visible on the page rather than hidden.

## Data source and licence

UCI Machine Learning Repository, *Online Retail II* (ID 502), donated by Daqing Chen. Public dataset. The committed sample is derived from it and keeps the December 2010 worksheet overlap, so the de-duplication rule is exercised by the checks. Code under the MIT licence, see [LICENSE](LICENSE).

<br/>

<div align="center">

<sub>The stack employers actually run, verified as far as it can be verified without a licence, with the gap stated in the same breath.</sub>

⭐ **If this repository is useful to you, a star helps it reach other data engineers.**

<img src="https://capsule-render.vercel.app/api?type=waving&amp;color=0:1F6FEB,50:1E3A8A,100:0B1F3A&amp;height=120&amp;section=footer" width="100%" alt="footer"/>

</div>
