"""Comprehensive dashboard coordination tests for RapidCare.

Verifies that user, responder, and hospital dashboards stay in sync
through the backend API: SOS creation, dispatch, status transitions,
hospital pre-brief, responder cases, WebSocket broadcast, analytics.
"""
import sys
import os

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "backend"))

from fastapi.testclient import TestClient
import main

client = TestClient(main.app)


def _create_case():
    r = client.post("/sos", json={
        "user_id": "coord-user",
        "latitude": 17.25,
        "longitude": 82.25,
        "emergency_type": "medical",
        "symptoms": "chest pain",
    })
    assert r.status_code == 200, r.text
    data = r.json()
    assert "case" in data and data["case"]
    return data["case"][0]["id"], data.get("severity")


def test_sos_creates_case_with_severity():
    case_id, severity = _create_case()
    assert case_id
    assert severity is not None
    print("PASS: SOS creates case with severity", severity)


def test_dispatch_assigns_responder():
    case_id, _ = _create_case()
    r = client.post(f"/dispatch/{case_id}")
    assert r.status_code == 200, r.text
    data = r.json()
    assert data["responder_assigned"] is True
    assert "responder" in data
    assert data["responder"]["id"]
    assert data["responder"]["eta_minutes"] is not None
    print("PASS: Dispatch assigns responder", data["responder"]["id"])


def test_responder_accept_updates_status():
    case_id, _ = _create_case()
    client.post(f"/dispatch/{case_id}")
    r = client.post(f"/dispatch-request/{case_id}/accept")
    assert r.status_code == 200, r.text
    data = r.json()
    assert data["status"] == "accepted"
    assert data["responder_id"]
    print("PASS: Responder accept updates status")


def test_responder_en_route():
    case_id, _ = _create_case()
    client.post(f"/dispatch/{case_id}")
    r = client.post(f"/case/{case_id}/en-route")
    assert r.status_code == 200, r.text
    data = r.json()
    assert data["status"] == "en_route"
    print("PASS: Responder en-route sets status en_route")


def test_status_arrived():
    case_id, _ = _create_case()
    client.post(f"/dispatch/{case_id}")
    r = client.post(f"/case/{case_id}/status?status=arrived")
    assert r.status_code == 200, r.text
    data = r.json()
    assert data["status"] == "arrived"
    print("PASS: Status arrived")


def test_status_completed():
    case_id, _ = _create_case()
    client.post(f"/dispatch/{case_id}")
    r = client.post(f"/case/{case_id}/status?status=completed")
    assert r.status_code == 200, r.text
    data = r.json()
    assert data["status"] == "completed"
    print("PASS: Status completed")


def test_status_cancelled():
    case_id, _ = _create_case()
    r = client.post(f"/case/{case_id}/status?status=cancelled")
    assert r.status_code == 200, r.text
    data = r.json()
    assert data["status"] == "cancelled"
    print("PASS: Status cancelled")


def test_status_invalid_rejected():
    case_id, _ = _create_case()
    r = client.post(f"/case/{case_id}/status?status=foo")
    assert r.status_code == 400, r.text
    print("PASS: Invalid status rejected")


def test_hospital_prebrief_contains_case_responder_transport():
    case_id, _ = _create_case()
    client.post(f"/dispatch/{case_id}")
    r = client.get(f"/hospital-prebrief/{case_id}")
    assert r.status_code == 200, r.text
    data = r.json()
    assert "case" in data
    assert "responder" in data
    assert "transport" in data
    assert "hospital" in data
    assert data["case"]["case_id"] == case_id
    print("PASS: Hospital pre-brief contains case/responder/transport/hospital")


def test_find_nearest_hospital():
    case_id, _ = _create_case()
    r = client.post(f"/hospital/{case_id}")
    assert r.status_code == 200, r.text
    data = r.json()
    assert "hospital" in data
    assert data["hospital"]["id"]
    print("PASS: Find nearest hospital returns hospital")


def test_responder_cases_endpoint():
    r = client.get("/responder/coord-responder/cases")
    assert r.status_code == 200, r.text
    data = r.json()
    assert "cases" in data
    print("PASS: Responder cases endpoint returns cases list")


def test_emergency_fallback():
    case_id, _ = _create_case()
    r = client.get(f"/emergency-fallback/{case_id}")
    assert r.status_code == 200, r.text
    data = r.json()
    assert data["case_id"] == case_id
    assert "patient_location" in data
    print("PASS: Emergency fallback returns case data")


def test_analytics_returns_structure():
    r = client.get("/analytics")
    assert r.status_code == 200, r.text
    data = r.json()
    assert "total_cases" in data
    assert "severity_distribution" in data
    assert "status_distribution" in data
    print("PASS: Analytics returns structure")


def test_websocket_route_exists():
    routes = [r.path for r in main.app.routes if hasattr(r, "path")]
    assert "/ws/hospital/{case_id}" in routes
    print("PASS: WebSocket route exists")


def test_full_coordination_flow():
    """End-to-end: user SOS -> dispatch -> accept -> en-route -> arrived -> completed -> pre-brief."""
    case_id, severity = _create_case()
    assert severity is not None

    # Dispatch
    d = client.post(f"/dispatch/{case_id}").json()
    assert d["responder_assigned"] is True
    responder_id = d["responder"]["id"]

    # Accept
    a = client.post(f"/dispatch-request/{case_id}/accept").json()
    assert a["status"] == "accepted"
    assert a["responder_id"] == responder_id

    # En-route
    e = client.post(f"/case/{case_id}/en-route").json()
    assert e["status"] == "en_route"

    # Arrived
    ar = client.post(f"/case/{case_id}/status?status=arrived").json()
    assert ar["status"] == "arrived"

    # Completed
    c = client.post(f"/case/{case_id}/status?status=completed").json()
    assert c["status"] == "completed"

    # Pre-brief
    pb = client.get(f"/hospital-prebrief/{case_id}").json()
    assert pb["case"]["case_id"] == case_id

    print("PASS: Full coordination flow (SOS->dispatch->accept->enroute->arrived->completed->prebrief)")


def test_status_transition_sequence():
    """Verify each status transition is accepted in order."""
    case_id, _ = _create_case()
    client.post(f"/dispatch/{case_id}")
    for st in ["arrived", "completed"]:
        r = client.post(f"/case/{case_id}/status?status={st}")
        assert r.status_code == 200
        assert r.json()["status"] == st
    print("PASS: Status transition sequence accepted")


def test_multiple_roles_share_case_id():
    """User creates case, responder and hospital reference the same case_id."""
    case_id, _ = _create_case()
    client.post(f"/dispatch/{case_id}")
    r1 = client.post(f"/case/{case_id}/en-route")
    r2 = client.get(f"/hospital-prebrief/{case_id}")
    assert r1.json()["case_id"] == case_id
    assert r2.json()["case"]["case_id"] == case_id
    print("PASS: Multiple roles share same case_id")


if __name__ == "__main__":
    tests = [
        test_sos_creates_case_with_severity,
        test_dispatch_assigns_responder,
        test_responder_accept_updates_status,
        test_responder_en_route,
        test_status_arrived,
        test_status_completed,
        test_status_cancelled,
        test_status_invalid_rejected,
        test_hospital_prebrief_contains_case_responder_transport,
        test_find_nearest_hospital,
        test_responder_cases_endpoint,
        test_emergency_fallback,
        test_analytics_returns_structure,
        test_websocket_route_exists,
        test_full_coordination_flow,
        test_status_transition_sequence,
        test_multiple_roles_share_case_id,
    ]
    passed = 0
    failed = 0
    for t in tests:
        try:
            t()
            passed += 1
        except Exception as e:
            failed += 1
            print(f"FAIL: {t.__name__}: {type(e).__name__}: {e}")
    print(f"\n{passed} passed, {failed} failed out of {len(tests)}")
    if failed:
        raise SystemExit(1)
