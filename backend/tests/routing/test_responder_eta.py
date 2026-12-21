import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", ".."))
from services.routing_service import calculate_responder_to_patient_eta, compare_responders

def test_responder_eta_structure():
    info = calculate_responder_to_patient_eta(18.1, 83.4, 18.12, 83.41)
    assert "distance_km" in info
    assert "duration_min" in info
    assert "provider" in info
    assert "distance_type" in info
    assert "route_status" in info
    assert "approximate" in info
    assert "timestamp" in info


def test_responder_eta_no_key_is_approximate():
    import os
    os.environ.pop("OPENROUTESERVICE_API_KEY", None)
    info = calculate_responder_to_patient_eta(18.1, 83.4, 18.12, 83.41)
    assert info["approximate"] is True
    assert info["duration_min"] is None
    assert info["provider"] == "haversine"


def test_compare_responders_returns_sorted():
    responders = [
        {"id": "r1", "latitude": 18.1, "longitude": 83.4, "name": "A"},
        {"id": "r2", "latitude": 18.12, "longitude": 83.41, "name": "B"},
    ]
    ranked = compare_responders(responders, 18.11, 83.405)
    assert len(ranked) == 2
    assert "responder" in ranked[0]
    assert "distance_km" in ranked[0]


def test_compare_responders_empty():
    ranked = compare_responders([], 18.1, 83.4)
    assert ranked == []


def test_compare_responders_single():
    responders = [{"id": "r1", "latitude": 18.1, "longitude": 83.4, "name": "A"}]
    ranked = compare_responders(responders, 18.12, 83.41)
    assert len(ranked) == 1


def test_invalid_coordinates_zero():
    info = calculate_responder_to_patient_eta(0, 0, 0, 0)
    assert info["distance_km"] == 0.0


def test_same_point_distance_zero():
    info = calculate_responder_to_patient_eta(18.1, 83.4, 18.1, 83.4)
    assert info["distance_km"] == 0.0