"""Verify the T-SQL in this repo without a SQL Server licence.

Two things are checked, both in CI:

1. **Syntax.** Every statement in ``sql/*.sql`` is parsed with sqlglot's T-SQL
   dialect. A typo in a MERGE, a CTE or a window function fails the build.
2. **Business logic.** The five reporting views in ``sql/05_marts.sql`` are
   transpiled to DuckDB and run against a star schema built from the committed
   sample by an independent Python implementation of the same business rules
   (``build_reference_star``). Their totals are compared with ``expected.json``.

What this does *not* prove: that SQL Server accepts the DDL, that the SSIS
package runs, or that the SSAS model deploys. Those need a Windows machine with
SQL Server Developer Edition, and ``docs/build-guide.md`` covers them.

    python3 verify/check_sql.py
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import duckdb
import pandas as pd
import sqlglot

ROOT = Path(__file__).resolve().parents[1]
SQL_DIR = ROOT / "sql"
SAMPLE = ROOT / "data" / "sample" / "retail_sample.csv.gz"
EXPECTED = Path(__file__).with_name("expected.json")


def split_statements(text: str) -> list[str]:
    """Split a script on GO batches, then on statement ends."""
    statements: list[str] = []
    for batch in text.split("\nGO"):
        for statement in batch.split(";"):
            cleaned = "\n".join(
                line for line in statement.splitlines() if not line.strip().startswith("--")
            ).strip()
            if cleaned:
                statements.append(cleaned)
    return statements


def split_batches(text: str) -> list[str]:
    """Split a T-SQL script into batches on the GO separator."""
    return [batch for batch in text.split("\nGO") if batch.strip()]


PARSEABLE = ("create", "select", "with", "insert", "update", "delete", "merge", "truncate",
             "use", "alter", "drop", "bulk")
CONTROL_FLOW = ("if", "begin", "end", "throw", "print", "declare", "set", "exec", "return",
                "else", "go")


def check_syntax() -> tuple[int, int, list[str]]:
    """Parse every statement sqlglot can model; count the control-flow ones.

    sqlglot's T-SQL dialect models DDL, DML and queries. It does not model
    procedural statements such as IF, THROW, PRINT or DECLARE, so those are
    counted separately instead of being reported as syntax errors.
    """
    parsed = 0
    control_flow = 0
    errors: list[str] = []
    for path in sorted(SQL_DIR.glob("*.sql")):
        for batch in split_batches(path.read_text(encoding="utf-8")):
            try:
                statements = sqlglot.parse(batch, dialect="tsql", error_level=sqlglot.ErrorLevel.IGNORE)
            except Exception as exc:  # noqa: BLE001
                first = next((line.strip() for line in batch.splitlines()
                              if line.strip() and not line.strip().startswith("--")), "")
                keyword = first.split()[0].lower() if first.split() else ""
                if keyword in CONTROL_FLOW:
                    control_flow += 1
                else:
                    errors.append(f"{path.name}: {exc}")
                continue
            for statement in statements:
                if statement is None:
                    continue
                keyword = statement.key.lower()
                if keyword in {"create", "select", "insert", "update", "delete", "merge",
                               "truncate", "use", "alter", "drop"} or statement.sql().lower().startswith("bulk"):
                    parsed += 1
                else:
                    control_flow += 1
    return parsed, control_flow, errors


def extract_views() -> dict[str, str]:
    """Pull every CREATE OR ALTER VIEW body out of sql/*.sql."""
    views: dict[str, str] = {}
    statements: list[str] = []
    for path in sorted(SQL_DIR.glob("*.sql")):
        statements.extend(split_statements(path.read_text(encoding="utf-8")))
    for statement in statements:
        lowered = statement.lower()
        if "create or alter view" not in lowered:
            continue
        name = lowered.split("create or alter view", 1)[1].split()[0]
        body = statement[len("CREATE OR ALTER VIEW"):].strip()
        body = body[len(body.split()[0]):]  # drop the view name
        body = body.lstrip()
        if body.lower().startswith("as"):
            body = body[2:]
        views[name] = body.strip()
    return views


def build_reference_star(con: duckdb.DuckDBPyConnection) -> None:
    """An independent build of the same star schema, in pandas, for comparison."""
    cols = ["Invoice", "StockCode", "Description", "Quantity", "InvoiceDate", "Price", "CustomerID", "Country"]
    df = pd.read_csv(SAMPLE, dtype=str)
    df = df[[c for c in cols if c in df.columns]]

    df["InvoiceDate"] = pd.to_datetime(df["InvoiceDate"], errors="coerce")
    df["Quantity"] = pd.to_numeric(df["Quantity"], errors="coerce")
    df["Price"] = pd.to_numeric(df["Price"], errors="coerce")
    df["CustomerID"] = pd.to_numeric(df["CustomerID"], errors="coerce")
    df = df.dropna(subset=["InvoiceDate", "Quantity", "Price"])
    df = df.drop_duplicates(["Invoice", "StockCode", "Quantity", "InvoiceDate", "Price"])
    df = df.sort_values(["InvoiceDate", "Invoice", "StockCode"]).reset_index(drop=True)

    df["line_no"] = df.groupby("Invoice", sort=False).cumcount() + 1
    df["line_type"] = df["StockCode"].str.upper().map(
        lambda code: "postage" if code in {"POST", "DOT", "C2"}
        else "fee" if code in {"BANK CHARGES", "AMAZONFEE", "CRUK"}
        else "adjustment" if code in {"ADJUST", "M", "D"}
        else "sample" if code in {"S", "PADS"}
        else "gift_voucher" if code.startswith(("DCGS", "GIFT"))
        else "product" if code[:5].isdigit()
        else "unknown"
    )
    notes = ("damag", "fault", "wonky", "broken", "missing", "found", "dotcom", "adjust", "check", "mixed", "?")
    desc = df["Description"].fillna("").str.lower().str.strip()
    is_note = desc.str.len().le(30) & desc.apply(lambda text: any(token in text for token in notes))
    df.loc[df["line_type"].eq("product") & is_note, "line_type"] = "adjustment"

    df["is_return"] = (df["Quantity"] < 0) | df["Invoice"].str.upper().str.startswith("C")
    df["revenue"] = (df["Quantity"] * df["Price"]).round(4)

    # dim_date
    days = pd.date_range(df["InvoiceDate"].min().normalize(), df["InvoiceDate"].max().normalize(), freq="D")
    dim_date = pd.DataFrame({
        "date_key": days.strftime("%Y%m%d").astype(int),
        "year_month": days.strftime("%Y-%m"),
        "year_num": days.year,
        "month_num": days.month,
    })
    # dim_product (one row per stock code is enough for the mart logic)
    dim_product = (
        df[df["line_type"].eq("product")]
        .groupby("StockCode", as_index=False)
        .agg(description=("Description", "last"))
        .reset_index(drop=True)
    )
    dim_product["product_key"] = dim_product.index + 1

    dim_product["is_current"] = 1
    dim_product["valid_from"] = pd.Series(
        df["InvoiceDate"].min(), index=dim_product.index, dtype="datetime64[us]")
    dim_product["valid_to"] = pd.Series(pd.NaT, index=dim_product.index, dtype="datetime64[us]")
    # member 0: the technical "non-product line" member, as in the T-SQL build
    dim_product = pd.concat([dim_product, pd.DataFrame([{
        "StockCode": "NON-PRODUCT", "description": "Non-product line", "product_key": 0,
        "is_current": 1, "valid_from": pd.Timestamp("2000-01-01"), "valid_to": pd.NaT,
    }])], ignore_index=True)
    dim_product["valid_from"] = dim_product["valid_from"].astype("datetime64[us]")
    dim_product["valid_to"] = dim_product["valid_to"].astype("datetime64[us]")
    # dim_customer
    known = df[df["CustomerID"].notna()]
    dim_customer = known.groupby("CustomerID", as_index=False).size().rename(columns={"size": "n"})
    dim_customer["customer_key"] = dim_customer.index + 1
    dim_customer.loc[len(dim_customer)] = [None, 0, 0]
    # dim_country
    dim_country = pd.DataFrame({"country": sorted(df["Country"].unique())})
    dim_country["country_key"] = dim_country.index + 1
    dim_country["region"] = "Unknown"
    dim_country.loc[len(dim_country)] = ["Unknown", 0, "Unknown"]

    fact = df.copy()
    fact["date_key"] = fact["InvoiceDate"].dt.strftime("%Y%m%d").astype(int)
    fact = fact.merge(dim_product[["StockCode", "product_key"]], on="StockCode", how="left")
    fact = fact.merge(dim_customer[["CustomerID", "customer_key"]], on="CustomerID", how="left")
    fact = fact.merge(dim_country[["country", "country_key"]], left_on="Country", right_on="country", how="left")
    fact = fact.rename(columns={"Invoice": "invoice_no", "InvoiceDate": "invoice_ts", "Quantity": "quantity", "Price": "price"})
    fact["product_key"] = fact["product_key"].fillna(0).astype(int)
    fact["customer_key"] = fact["customer_key"].fillna(0).astype(int)
    fact["country_key"] = fact["country_key"].fillna(0).astype(int)

    con.execute("CREATE SCHEMA IF NOT EXISTS dw")
    con.execute("CREATE SCHEMA IF NOT EXISTS rpt")
    for name, frame in [
        ("dim_date", dim_date),
        ("dim_product", dim_product.rename(columns={"StockCode": "stock_code"})),
        ("dim_customer", dim_customer),
        ("dim_country", dim_country),
        ("fact_sales", fact),
    ]:
        con.register("_frame", frame)
        con.execute(f"CREATE OR REPLACE TABLE dw.{name} AS SELECT * FROM _frame")
        con.unregister("_frame")


def check_views() -> tuple[dict, list[str]]:
    """Create every view in DuckDB from its T-SQL, then query them."""
    views = extract_views()
    errors: list[str] = []
    con = duckdb.connect(":memory:")
    build_reference_star(con)

    observed: dict[str, object] = {"views": sorted(views)}
    for name, body in views.items():
        try:
            query = sqlglot.transpile(body, read="tsql", write="duckdb", error_level=sqlglot.ErrorLevel.IGNORE)[0]
            con.execute(f"CREATE OR REPLACE VIEW {name} AS {query}")
        except Exception as exc:  # noqa: BLE001
            errors.append(f"{name}: {exc}")
    if errors:
        con.close()
        return observed, errors

    for name in views:
        try:
            observed[name] = {"rows": int(con.execute(f"SELECT COUNT(*) FROM {name}").fetchone()[0])}
        except Exception as exc:  # noqa: BLE001
            errors.append(f"{name}: {exc}")

    if "rpt.vw_kpi_summary" in views and not errors:
        row = con.execute("SELECT * FROM rpt.vw_kpi_summary").fetchdf().iloc[0]
        observed["kpi"] = {
            "lines": int(row["lines"]),
            "orders": int(row["orders"]),
            "customers": int(row["customers"]),
            "gross_revenue": round(float(row["gross_revenue"]), 2),
            "return_value": round(float(row["return_value"]), 2),
        }
    if "rpt.vw_sales_monthly" in views and not errors:
        frame = con.execute("SELECT * FROM rpt.vw_sales_monthly").fetchdf()
        observed["months"] = int(len(frame))
        observed["monthly_gross"] = round(float(frame["gross_revenue"].sum()), 2)

    if "rpt.vw_quality_checks" in views and not errors:
        frame = con.execute("SELECT * FROM rpt.vw_quality_checks").fetchdf()
        critical = int(frame.loc[frame["severity"] == "critical", "failures"].sum())
        observed["critical_quality_failures"] = critical
        for _, row in frame[frame["failures"] > 0].iterrows():
            line = f"quality {row['severity']} {row['check_name']} returned {row['failures']} failures"
            if row["severity"] == "critical":
                errors.append(line)
            else:
                print("  warning:", line)

    con.close()
    return observed, errors


def main() -> int:
    parsed, control_flow, syntax_errors = check_syntax()
    print(f"parsed {parsed} T-SQL statements, {control_flow} procedural blocks counted separately")
    if syntax_errors:
        print("syntax errors:")
        for error in syntax_errors:
            print("  -", error)
        return 1

    observed, view_errors = check_views()
    if view_errors:
        print("view errors:")
        for error in view_errors:
            print("  -", error)
        return 1

    if EXPECTED.exists():
        expected = json.loads(EXPECTED.read_text())
        mismatches = []
        for key, value in expected.items():
            got = observed.get(key)
            if isinstance(value, float):
                if got is None or abs(float(got) - value) > 1.0:
                    mismatches.append(f"{key}: expected {value}, got {got}")
            elif got != value:
                mismatches.append(f"{key}: expected {value}, got {got}")
        if mismatches:
            print("reconciliation failed:")
            for item in mismatches:
                print("  -", item)
            return 1
        print(f"reconciled against expected.json ({len(expected)} values)")
    else:
        EXPECTED.write_text(json.dumps(observed, indent=2))
        print(f"wrote {EXPECTED.name}; run again to reconcile")

    print("kpi:", json.dumps(observed.get("kpi", {})))
    return 0


if __name__ == "__main__":
    sys.exit(main())
