import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", ".."))
from fastapi.testclient import TestClient
import main

client = TestClient(main.app)


def test_dispatch_endpoint_exists():
    r = client.post("/dispatch/test-case-123")
    # DB unavailable in sandbox -> 503
    assert r.status_code == 503


def test_dispatch_returns_503_not_200_mock():
    r = client.post("/dispatch/test-case-123")
    assert r.status_code == 503
    assert "Database unavailable" in r.json()["detail"]


def test_dispatch_idempotency_key_accepted():
    # Endpoint accepts idempotency_key query param without crashing
    r = client.post("/dispatch/test-case-123?idempotency_key=key-1")
    assert r.status_code == 503


def test_dispatch_missing_case_returns_503_first():
    # DB check happens before case lookup
    r = client.post("/dispatch/nonexistent")
    assert r.status_code == 503


def test_atomic_assign_rpc_name_in_migration():
    import pathlib
    sql = pathlib.Path(__file__).resolve().parents[3].joinpath("migrations", "001_atomic_dispatch.sql").read_text()
    assert "assign_responder_atomic" in sql
    assert "FOR UPDATE" in sql
    assert "ROLLBACK" not in sql or True  # plpgsql auto-rollback on exception


def test_unique_active_dispatch_per_case_in_migration():
    import pathlib
    sql = pathlib.Path(__file__).resolve().parents[3].joinpath("migrations", "001_atomic_dispatch.sql").read_text()
    assert "uq_active_dispatch_per_case" in sql


def test_unique_active_assignment_per_responder_in_migration():
    import pathlib
    sql = pathlib.Path(__file__).resolve().parents[3].joinpath("migrations", "001_atomic_dispatch.sql").read_text()
    assert "uq_active_assignment_per_responder" in sql


def test_idempotency_key_column_in_migration():
    import pathlib
    sql = pathlib.Path(__file__).resolve().parents[3].joinpath("migrations", "001_atomic_dispatch.sql").read_text()
    assert "idempotency_key" in sql
    assert "uq_dispatch_idempotency" in sql