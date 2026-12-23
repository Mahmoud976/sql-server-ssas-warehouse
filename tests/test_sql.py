"""The verification harness, exposed to pytest so CI runs one command."""
from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "verify"))

import check_sql  # noqa: E402


def test_every_parseable_statement_parses():
    parsed, _control_flow, errors = check_sql.check_syntax()
    assert parsed > 15
    assert errors == []


def test_views_run_and_reconcile():
    observed, errors = check_sql.check_views()
    assert errors == []
    assert observed["critical_quality_failures"] == 0
    assert observed["kpi"]["lines"] > 10_000
    assert abs(observed["kpi"]["gross_revenue"] - observed["monthly_gross"]) < 1


def test_the_model_file_is_valid_json():
    import json

    model = json.loads((Path(__file__).resolve().parents[1] / "ssas" / "model.bim").read_text())
    assert model["compatibilityLevel"] == 1600
    assert {t["name"] for t in model["model"]["tables"]} >= {"fact_sales", "dim_date", "dim_product"}
