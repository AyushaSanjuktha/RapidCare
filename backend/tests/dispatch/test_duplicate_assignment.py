import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", ".."))

def test_idempotency_key_unique():
    # Verify migration declares unique index (static check)
    import pathlib
    sql = pathlib.Path(__file__).resolve().parents[3].joinpath("migrations", "001_atomic_dispatch.sql").read_text()
    assert "uq_dispatch_idempotency" in sql
    assert "SELECT ... FOR UPDATE" in sql or "FOR UPDATE" in sql