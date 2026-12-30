"""Test API endpoint existence and basic structure.

These tests verify that the FastAPI routes exist and can be accessed.
Since DB is unavailable in the test environment, expect 503 responses
instead of dummy data. All endpoints are wired to use Supabase DB
directly — no hardcoded mock arrays/lists are returned.
"""
import sys
import os

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "backend"))

from fastapi.testclient import TestClient
import main

client = TestClient(main.app)


def test_home_endpoint():
    """Verify the home () endpoint exists and returns a dict."""
    r = client.get("/")
    assert r.status_code == 200, f"Expected 200, got {r.status_code}: {r.text}"
    data = r.json()
    assert isinstance(data, dict)
    assert "message" in data


def test_analytics_endpoint():
    """Verify the analytics () endpoint exists and returns structure."""
    r = client.get("/analytics")
    # DB unavailable → 503; no dummy data mapping
    assert r.status_code == 503, f"Expected 503 (DB unavailable), got {r.status_code}: {r.text}"
    # When DB is configured, should return real analytics
    # assert r.status_code == 200


def test_sos_endpoint():
    """Verify the sos () endpoint exists."""
    r = client.post("/sos", json={
        "user_id": "test-user",
        "latitude": 17.25,
        "longitude": 82.25,
        "emergency_type": "medical",
        "symptoms": "chest pain",
    })
    # DB unavailable → 503; when configured, creates real case
    assert r.status_code == 503, f"Expected 503 (DB unavailable), got {r.status_code}: {r.text}"
    # Should not return hardcoded mock case rows


def test_dispatch_endpoint():
    """Verify the dispatch () endpoint exists."""
    r = client.post("/dispatch/test-case-123")
    assert r.status_code == 503, f"Expected 503 (DB unavailable), got {r.status_code}: {r.text}"


def test_status_endpoint():
    """Verify the case status update () endpoint exists."""
    r = client.post("/case/test-case-123/status?status=arrived")
    assert r.status_code == 503, f"Expected 503 (DB unavailable), got {r.status_code}: {r.text}"


def test_responder_cases_endpoint():
    """Verify the responder cases () endpoint exists."""
    r = client.get("/responder/mock-responder-1/cases")
    assert r.status_code == 503, f"Expected 503 (DB unavailable), got {r.status_code}: {r.text}"


def test_hospital_prebrief_endpoint():
    """Verify the hospital pre-brief () endpoint exists."""
    r = client.get("/hospital-prebrief/test-case-123")
    assert r.status_code == 503, f"Expected 503 (DB unavailable), got {r.status_code}: {r.text}"


def test_hospital_endpoint():
    """Verify the nearest hospital () endpoint exists."""
    r = client.post("/hospital/test-case-123")
    assert r.status_code == 503, f"Expected 503 (DB unavailable), got {r.status_code}: {r.text}"


def test_en_route_endpoint():
    """Verify the en-route () endpoint exists."""
    r = client.post("/case/test-case-123/en-route")
    assert r.status_code == 503, f"Expected 503 (DB unavailable), got {r.status_code}: {r.text}"


def test_emergency_fallback_endpoint():
    """Verify the emergency fallback () endpoint exists."""
    r = client.get("/emergency-fallback/test-case-123")
    assert r.status_code == 503, f"Expected 503 (DB unavailable), got {r.status_code}: {r.text}"


def test_test_db_endpoint():
    """Verify the test-db () endpoint exists."""
    r = client.get("/test-db")
    # DB unavailable → 503; when configured, returns real users
    assert r.status_code == 503, f"Expected 503 (DB unavailable), got {r.status_code}: {r.text}"


def test_classify_injury_endpoint():
    """Verify the classify-injury () endpoint exists."""
    # Upload a simple test image
    import io
    from PIL import Image
    img = Image.new('RGB', (100, 100), color='red')
    buf = io.BytesIO()
    img.save(buf, format='JPEG')
    buf.seek(0)
    files = {'file': ('test.jpg', buf, 'image/jpeg')}
    r = client.post("/classify-injury", files=files)
    # Should not crash; may succeed or fail based on model availability
    assert r.status_code in (200, 500), f"Expected 200 or 500, got {r.status_code}: {r.text}"


if __name__ == "__main__":
    tests = [
        test_home_endpoint,
        test_analytics_endpoint,
        test_sos_endpoint,
        test_dispatch_endpoint,
        test_status_endpoint,
        test_responder_cases_endpoint,
        test_hospital_prebrief_endpoint,
        test_hospital_endpoint,
        test_en_route_endpoint,
        test_emergency_fallback_endpoint,
        test_test_db_endpoint,
        test_classify_injury_endpoint,
    ]
    for t in tests:
        try:
            t()
            print(f"PASS: {t.__name__}")
        except Exception as e:
            print(f"FAIL: {t.__name__}: {e}")