import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", ".."))
from services.routing_service import calculate_responder_to_patient_eta, calculate_patient_to_hospital_eta

def test_haversine_fallback_when_no_key(monkeypatch):
    monkeypatch.delenv("OPENROUTESERVICE_API_KEY", raising=False)
    info = calculate_responder_to_patient_eta(18.1, 83.4, 18.12, 83.41)
    assert info["provider"] == "haversine"
    assert info["approximate"] is True
    assert info["distance_type"] == "straight_line"
    assert info["duration_min"] is None

def test_separate_eta_functions():
    # Ensure two distinct functions exist and return structured info
    a = calculate_responder_to_patient_eta(18.1, 83.4, 18.12, 83.41)
    b = calculate_patient_to_hospital_eta(18.12, 83.41, 18.0, 83.3)
    assert "distance_km" in a and "distance_km" in b
    assert "duration_min" in a and "duration_min" in b

def test_invalid_coords_no_crash():
    info = calculate_responder_to_patient_eta(0, 0, 0, 0)
    assert info["distance_km"] == 0.0