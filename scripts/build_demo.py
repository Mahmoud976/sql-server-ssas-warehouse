"""Build the published dashboard from the T-SQL reporting views.

The repo ships T-SQL for SQL Server. This script executes the same view definitions
against DuckDB - transpiled by sqlglot, on top of an independently built star schema
(``verify/check_sql.py``) - so the page shows real query results rather than a mock-up.
What it does not prove is that SQL Server and SSAS accept the DDL; that is stated on the
page and in the README.
"""
from __future__ import annotations

import json
import sys
from datetime import datetime, timezone
from pathlib import Path

import duckdb
import sqlglot

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "verify"))

import check_sql  # noqa: E402

TEMPLATE = ROOT / "docs" / "template.html"
OUT = ROOT / "docs" / "index.html"


def money(value: float) -> str:
    value = float(value or 0)
    if abs(value) >= 1e6:
        return f"£{value / 1e6:.2f}M"
    if abs(value) >= 1e3:
        return f"£{value / 1e3:.1f}k"
    return f"£{value:,.0f}"


def build() -> duckdb.DuckDBPyConnection:
    views = check_sql.extract_views()
    con = duckdb.connect(":memory:")
    check_sql.build_reference_star(con)
    for name, body in views.items():
        transpiled = sqlglot.transpile(body, read="tsql", write="duckdb", error_level=sqlglot.ErrorLevel.IGNORE)[0]
        con.execute(f"CREATE OR REPLACE VIEW {name} AS {transpiled}")
    return con


def main() -> int:
    parsed, control_flow, syntax_errors = check_sql.check_syntax()
    con = build()
    kpi = con.execute("SELECT * FROM rpt.vw_kpi_summary").fetchdf().iloc[0]
    monthly = con.execute("SELECT * FROM rpt.vw_sales_monthly ORDER BY year_month").fetchdf()
    countries = con.execute(
        "SELECT country, ROUND(SUM(revenue), 2) AS revenue, SUM(orders) AS orders "
        "FROM rpt.vw_country_monthly GROUP BY 1 ORDER BY 2 DESC LIMIT 8"
    ).fetchdf()
    segments = con.execute(
        "SELECT segment, COUNT(*) AS customers, ROUND(SUM(monetary), 2) AS monetary "
        "FROM rpt.vw_customer_rfm GROUP BY 1 ORDER BY 3 DESC"
    ).fetchdf()
    products = con.execute(
        "SELECT description, stock_code, revenue, units_sold FROM rpt.vw_product_performance "
        "WHERE revenue_rank <= 12 ORDER BY revenue_rank"
    ).fetchdf()
    checks = con.execute("SELECT * FROM rpt.vw_quality_checks").fetchdf()
    con.close()

    failures = int(checks["failures"].sum())
    critical_failures = int(checks.loc[checks["severity"] == "critical", "failures"].sum())
    failing_checks = int((checks["failures"] > 0).sum())

    payload = {
        "meta": {
            "generated_at": datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M UTC"),
            "badges": [
                f"<b>{parsed}</b> T-SQL statements parsed",
                f"<b>{len(check_sql.extract_views())}</b> views executed",
                f"quality checks <b>{len(checks)}</b>",
                "engine <b>DuckDB</b> (transpiled T-SQL)",
                f"<b>{int(kpi['lines']):,}</b> fact rows",
            ],
            "meta": [
                "target <b>SQL Server + SSAS tabular</b>",
                f"sample <b>{Path(check_sql.SAMPLE).name}</b>",
                f"syntax errors <b>{len(syntax_errors)}</b>",
                f"control-flow blocks <b>{control_flow}</b>",
            ],
        },
        "kpis": [
            {"label": "Fact rows", "value": f"{int(kpi['lines']):,}", "sub": "one row per invoice line"},
            {"label": "Orders", "value": f"{int(kpi['orders']):,}", "sub": f"{int(kpi['customers']):,} customers"},
            {"label": "Gross revenue", "value": money(kpi["gross_revenue"]), "sub": "sample window"},
            {"label": "Returns", "value": money(kpi["return_value"]), "sub": "credit lines"},
            {"label": "Return rate", "value": f"{float(kpi['return_value']) / float(kpi['gross_revenue']) * 100:.1f}%", "sub": "returns over gross"},
            {"label": "Checks passing", "value": f"{len(checks) - failing_checks}/{len(checks)}", "sub": f"{failures} failing rows total"},
        ],
        "trend": {
            "title": "Monthly revenue, from rpt.vw_sales_monthly",
            "sub": "The reporting view the tabular model sits on. Four months in the committed sample.",
            "unit": "GBP",
            "points": [
                {"label": str(row["year_month"]), "value": float(row["gross_revenue"]),
                 "tip": f"{int(row['orders']):,} orders · {int(row['active_customers']):,} customers"}
                for row in monthly.to_dict("records")
            ],
        },
        "bars": [
            {
                "title": "Top markets",
                "sub": "Revenue by country, from rpt.vw_country_monthly",
                "items": [
                    {"label": row["country"], "value": float(row["revenue"]), "display": money(row["revenue"])}
                    for row in countries.to_dict("records")
                ],
            },
            {
                "title": "RFM segments",
                "sub": "Customers, with revenue, from rpt.vw_customer_rfm",
                "items": [
                    {"label": row["segment"], "value": float(row["monetary"]),
                     "display": f"{int(row['customers']):,} · {money(row['monetary'])}"}
                    for row in segments.to_dict("records")
                ],
            },
        ],
        "tables": [
            {
                "title": "Top products",
                "sub": "From rpt.vw_product_performance",
                "columns": [{"label": "Product"}, {"label": "Stock code"}, {"label": "Revenue", "num": True},
                            {"label": "Units", "num": True}],
                "rows": [
                    [str(row["description"])[:44], row["stock_code"], money(row["revenue"]), f"{int(row['units_sold']):,}"]
                    for row in products.to_dict("records")
                ],
            }
        ],
        "checks": {
            "title": "Quality views",
            "sub": "rpt.vw_quality_checks: the same assertions the load script runs, exposed as a view so a report can watch them.",
            "passed": len(checks) - failing_checks,
            "total": len(checks),
            "failed": failures,
            "rows": [[row["check_name"], row["severity"], "pass" if row["failures"] == 0 else "fail"]
                     for row in checks.to_dict("records")],
        },
        "notes": [
            "The warehouse is <b>T-SQL for SQL Server</b>: star schema DDL, a MERGE-based load with type-2 product history, five reporting views and a quality view. An SSAS tabular model (<code>ssas/model.bim</code>) and DAX measures sit on top.",
            "This page is built by executing those views, transpiled by <b>sqlglot</b>, against an independently built star schema in DuckDB (<code>verify/check_sql.py</code>). The numbers are real query results, not expected.json.",
            "What that does <b>not</b> prove: that SQL Server accepts the DDL, that the SSIS package runs, or that the SSAS model deploys. Those need a Windows machine with SQL Server Developer Edition, and the build guide covers them. The syntax of every statement is checked on every push.",
            "The sample is a 30k-line slice of the UCI Online Retail II dataset, so the four months here are a sample window, not the full two years.",
        ],
    }

    html = (
        TEMPLATE.read_text(encoding="utf-8")
        .replace("__TITLE__", "SQL Server warehouse + SSAS model, verified without a licence")
        .replace("__DESCRIPTION__", "T-SQL star schema, type-2 product history, five reporting views, a quality view and an SSAS tabular model, with the views executed against DuckDB in CI.")
        .replace("__EYEBROW__", "sql-server-ssas-warehouse · T-SQL · SSAS tabular")
        .replace("__LEDE__", "A SQL Server warehouse written the way a BI team writes one: T-SQL DDL, a MERGE load with slowly changing product history, reporting views, an assertion view and a tabular model with DAX. Every statement is parsed on each push, and the views are executed here so the numbers are real.")
        .replace("__FOOTER__", '<a href="https://github.com/Mahmoud976/sql-server-ssas-warehouse">sql-server-ssas-warehouse</a> · built by <a href="https://github.com/Mahmoud976">Mahmoud Saleh</a>')
        .replace("/*__DATA__*/", json.dumps(payload, default=str).replace("</", "<\\/"))
    )
    OUT.write_text(html, encoding="utf-8")
    print(f"wrote {OUT} ({len(html) / 1024:.0f} KB), {len(checks)} checks, critical failures: {critical_failures}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
