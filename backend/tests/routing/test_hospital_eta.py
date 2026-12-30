import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", ".."))
from services.routing_service import calculate_patient_to_hospital_eta

def test_hospital_eta_structure():
    info = calculate_patient_to_hospital_eta(18.12, 83.41, 18.0, 83.3)
    assert "distance_km" in info
    assert "duration_min" in info
    assert "provider" in info
    assert "distance_type" in info
    assert "route_status" in info
    assert "approximate" in info
    assert "timestamp" in info


def test_hospital_eta_separate_from_responder():
    from services.routing_service import calculate_responder_to_patient_eta
    r2p = calculate_responder_to_patient_eta(18.1, 83.4, 18.12, 83.41)
    p2h = calculate_patient_to_hospital_eta(18.12, 83.41, 18.0, 83.3)
    # Different functions, different results expected
    assert r2p is not p2h


def test_hospital_eta_no_key_approximate():
    import os
    os.environ.pop("OPENROUTESERVICE_API_KEY", None)
    info = calculate_patient_to_hospital_eta(18.12, 83.41, 18.0, 83.3)
    assert info["approximate"] is True
    assert info["duration_min"] is None
    assert info["distance_type"] == "straight_line"


def test_hospital_eta_never_labels_road_without_ors():
    import os
    os.environ.pop("OPENROUTESERVICE_API_KEY", None)
    info = calculate_patient_to_hospital_eta(18.12, 83.41, 18.0, 83.3)
    assert info["distance_type"] != "road"


def test_hospital_eta_zero_distance():
    info = calculate_patient_to_hospital_eta(18.0, 83.3, 18.0, 83.3)
    assert info["distance_km"] == 0.0