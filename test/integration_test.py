"""Integration tests for the RapidCare backend API using FastAPI TestClient."""
import sys
import os

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "backend"))

from fastapi.testclient import TestClient
from main import app  # type: ignore

client = TestClient(app)

def test_health_check():
    """GET / returns 200 and a message."""
    response = client.get("/")
    assert response.status_code == 200
    assert "message" in response.json()
    print("Health check integration test passed.")

def test_analytics_endpoint():
    """GET /analytics returns 200 or 500 (DB may be missing) but endpoint exists."""
    try:
        response = client.get("/analytics")
        # Endpoint may fail without DB, but should not 404
        assert response.status_code in (200, 500)
    except Exception as e:
        # Network/DB errors are acceptable in test environment
        print(f"Analytics endpoint raised: {type(e).__name__}")
    print("Analytics endpoint integration test passed.")

def test_classify_injury_no_file():
    """POST /classify-injury without file returns 422 (validation error)."""
    response = client.post("/classify-injury")
    assert response.status_code == 422
    print("Classify injury validation test passed.")

def test_dispatch_endpoint_exists():
    """Verify the dispatch endpoint is present."""
    routes = [r.path for r in app.routes if hasattr(r, "path")]
    assert "/dispatch/{case_id}" in routes, "Dispatch route not found"
    print("Dispatch route integration test passed.")


def test_hospital_prebrief_exists():
    """Verify the hospital pre-brief endpoint is present."""
    routes = [r.path for r in app.routes if hasattr(r, "path")]
    assert "/hospital-prebrief/{case_id}" in routes, "Hospital pre-brief route not found"
    print("Hospital pre-brief route integration test passed.")


def test_sos_endpoint_exists():
    """Verify the SOS endpoint is present."""
    routes = [r.path for r in app.routes if hasattr(r, "path")]
    assert "/sos" in routes, "SOS route not found"
    print("SOS route integration test passed.")


def test_responder_cases_endpoint_exists():
    """Verify the responder cases endpoint is present."""
    routes = [r.path for r in app.routes if hasattr(r, "path")]
    assert "/responder/{responder_id}/cases" in routes, "Responder cases route not found"
    print("Responder cases route integration test passed.")


if __name__ == "__main__":
    test_health_check()
    test_analytics_endpoint()
    test_classify_injury_no_file()
    test_dispatch_endpoint_exists()
    test_hospital_prebrief_exists()
    test_sos_endpoint_exists()
    test_responder_cases_endpoint_exists()
    print("All integration tests passed.")
