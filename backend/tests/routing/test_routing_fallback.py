import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", ".."))
from services.routing_service import calculate_responder_to_patient_eta

def test_fallback_never_road_distance():
    os.environ.pop("OPENROUTESERVICE_API_KEY", None)
    info = calculate_responder_to_patient_eta(18.1, 83.4, 18.12, 83.41)
    assert info["distance_type"] == "straight_line"
    assert info["provider"] == "haversine"


def test_fallback_approximate_flag_true():
    os.environ.pop("OPENROUTESERVICE_API_KEY", None)
    info = calculate_responder_to_patient_eta(18.1, 83.4, 18.12, 83.41)
    assert info["approximate"] is True


def test_fallback_no_verified_eta():
    os.environ.pop("OPENROUTESERVICE_API_KEY", None)
    info = calculate_responder_to_patient_eta(18.1, 83.4, 18.12, 83.41)
    assert info["duration_min"] is None


def test_fallback_route_status_not_ok():
    os.environ.pop("OPENROUTESERVICE_API_KEY", None)
    info = calculate_responder_to_patient_eta(18.1, 83.4, 18.12, 83.41)
    assert info["route_status"] in ("approximate", "fallback")


def test_fallback_has_timestamp():
    os.environ.pop("OPENROUTESERVICE_API_KEY", None)
    info = calculate_responder_to_patient_eta(18.1, 83.4, 18.12, 83.41)
    assert info["timestamp"] is not None


def test_fallback_distance_positive():
    os.environ.pop("OPENROUTESERVICE_API_KEY", None)
    info = calculate_responder_to_patient_eta(18.1, 83.4, 18.12, 83.41)
    assert info["distance_km"] > 0