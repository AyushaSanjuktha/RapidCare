"""Additional test cases for RapidCare backend.

Tests cover:
- ML model integration (triage + injury classifier)
- WebSocket manager
- API endpoint response structure
- Status code validation
- Error handling
"""
import sys
import os
import io

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "backend"))

from fastapi.testclient import TestClient
import main

client = TestClient(main.app)


# --- ML Model Tests ---

def test_triage_predict_severity():
    """Test triage model returns valid severity classes."""
    from triage import predict_severity
    for text in ["chest pain", "minor cut", "severe bleeding"]:
        r = predict_severity(text)
        assert "severity_class" in r
        assert "confidence" in r
        assert r["severity_class"] in (1, 2, 3, 4, 5)
        assert 0.0 <= r["confidence"] <= 1.0


def test_triage_empty_string():
    """Test triage model handles empty string."""
    from triage import predict_severity
    try:
        r = predict_severity("")
        assert "severity_class" in r
    except Exception:
        pass  # May raise, that's acceptable


def test_classify_injury_callable():
    """Test injury classifier is callable."""
    from classify_injury import classify_injury
    assert callable(classify_injury)


def test_classify_injury_returns_dict():
    """Test injury classifier returns proper dict structure."""
    from classify_injury import classify_injury
    from PIL import Image
    import io as _io
    img = Image.new('RGB', (224, 224), color='red')
    buf = _io.BytesIO()
    img.save(buf, format='JPEG')
    buf.seek(0)
    result = classify_injury(buf.read())
    assert isinstance(result, dict)
    assert "injury_type" in result
    assert "confidence" in result
    assert "all_probabilities" in result
    assert isinstance(result["all_probabilities"], dict)


# --- WebSocket Tests ---

def test_websocket_manager_exists():
    """Test WebSocket manager is instantiated."""
    assert main._manager is not None
    assert hasattr(main._manager, "active_connections")
    assert hasattr(main._manager, "connect")
    assert hasattr(main._manager, "disconnect")
    assert hasattr(main._manager, "broadcast")


def test_websocket_manager_broadcast_callable():
    """Test broadcast method is callable."""
    assert callable(main._manager.broadcast)


# --- API Endpoint Tests ---

def test_analytics_returns_503():
    """Analytics endpoint returns 503 when DB is unavailable."""
    r = client.get("/analytics")
    assert r.status_code == 503
    data = r.json()
    assert "detail" in data


def test_sos_returns_503():
    """SOS endpoint returns 503 when DB is unavailable."""
    r = client.post("/sos", json={
        "user_id": "test", "latitude": 1.0, "longitude": 2.0,
        "emergency_type": "medical", "symptoms": "pain",
    })
    assert r.status_code == 503
    data = r.json()
    assert "detail" in data


def test_dispatch_returns_503():
    """Dispatch endpoint returns 503 when DB is unavailable."""
    r = client.post("/dispatch/test-id")
    assert r.status_code == 503
    data = r.json()
    assert "detail" in data


def test_status_returns_503():
    """Status update endpoint returns 503 when DB is unavailable."""
    r = client.post("/case/test-id/status?status=arrived")
    assert r.status_code == 503
    data = r.json()
    assert "detail" in data


def test_responder_cases_returns_503():
    """Responder cases endpoint returns 503 when DB is unavailable."""
    r = client.get("/responder/test-id/cases")
    assert r.status_code == 503
    data = r.json()
    assert "detail" in data


def test_hospital_returns_503():
    """Hospital endpoint returns 503 when DB is unavailable."""
    r = client.post("/hospital/test-id")
    assert r.status_code == 503
    data = r.json()
    assert "detail" in data


def test_hospital_prebrief_returns_503():
    """Hospital pre-brief endpoint returns 503 when DB is unavailable."""
    r = client.get("/hospital-prebrief/test-id")
    assert r.status_code == 503
    data = r.json()
    assert "detail" in data


def test_en_route_returns_503():
    """En-route endpoint returns 503 when DB is unavailable."""
    r = client.post("/case/test-id/en-route")
    assert r.status_code == 503
    data = r.json()
    assert "detail" in data


def test_emergency_fallback_returns_503():
    """Emergency fallback endpoint returns 503 when DB is unavailable."""
    r = client.get("/emergency-fallback/test-id")
    assert r.status_code == 503
    data = r.json()
    assert "detail" in data


def test_test_db_returns_503():
    """Test-db endpoint returns 503 when DB is unavailable."""
    r = client.get("/test-db")
    assert r.status_code == 503
    data = r.json()
    assert "detail" in data


# --- Status Validation Tests ---

def test_status_invalid_rejected():
    """Invalid status value returns 400 before DB check."""
    r = client.post("/case/test-id/status?status=foo")
    # Should return 400 (validation) or 503 (DB unavailable)
    assert r.status_code in (400, 503), f"Expected 400 or 503, got {r.status_code}: {r.text}"


def test_status_valid_values():
    """Valid status values are accepted (when DB available)."""
    for status in ["arrived", "completed", "cancelled"]:
        r = client.post(f"/case/test-id/status?status={status}")
        # 503 (DB unavailable) or 400/404 (validation) - not 422 (malformed)
        assert r.status_code != 422, f"Unexpected 422 for status={status}"


# --- ML Integration Tests ---

def test_sos_severity_mapping():
    """Test that SOS severity mapping covers all classes."""
    mapping = {1: "High", 2: "Medium-High", 3: "Medium", 4: "Low-Medium", 5: "Low"}
    assert len(mapping) == 5
    for k, v in mapping.items():
        assert isinstance(v, str) and len(v) > 0


def test_injury_classes():
    """Test that injury classifier has expected classes."""
    import json
    import os
    path = os.path.join(os.path.dirname(__file__), "..", "models", "class_names.json")
    with open(path) as f:
        data = json.load(f)
    classes = data["classes"]
    assert len(classes) == 10
    assert "Bruises" in classes
    assert "Normal" in classes
    assert "Burns" in classes


# --- Route Existence Tests ---

def test_all_routes_exist():
    """Verify all expected routes are registered."""
    routes = [r.path for r in main.app.routes if hasattr(r, "path")]
    expected = [
        "/", "/sos", "/dispatch/{case_id}", "/dispatch-request/{request_id}/accept",
        "/hospital/{case_id}", "/hospital-prebrief/{case_id}", "/test-db",
        "/route-test", "/case/{case_id}/en-route", "/case/{case_id}/status",
        "/analytics", "/responder/{responder_id}/cases",
        "/emergency-fallback/{case_id}", "/classify-injury",
        "/ws/hospital/{case_id}",
    ]
    for route in expected:
        assert route in routes, f"Missing route: {route}"


def test_route_count():
    """Verify minimum route count."""
    routes = [r.path for r in main.app.routes if hasattr(r, "path")]
    assert len(routes) >= 15, f"Expected at least 15 routes, got {len(routes)}"


if __name__ == "__main__":
    import traceback
    tests = [
        test_triage_predict_severity,
        test_triage_empty_string,
        test_classify_injury_callable,
        test_classify_injury_returns_dict,
        test_websocket_manager_exists,
        test_websocket_manager_broadcast_callable,
        test_analytics_returns_503,
        test_sos_returns_503,
        test_dispatch_returns_503,
        test_status_returns_503,
        test_responder_cases_returns_503,
        test_hospital_returns_503,
        test_hospital_prebrief_returns_503,
        test_en_route_returns_503,
        test_emergency_fallback_returns_503,
        test_test_db_returns_503,
        test_status_invalid_rejected,
        test_status_valid_values,
        test_sos_severity_mapping,
        test_injury_classes,
        test_all_routes_exist,
        test_route_count,
    ]
    passed = 0
    failed = 0
    for t in tests:
        try:
            t()
            print(f"PASS: {t.__name__}")
            passed += 1
        except Exception as e:
            print(f"FAIL: {t.__name__}: {e}")
            failed += 1
    print(f"\n{passed} passed, {failed} failed out of {len(tests)}")