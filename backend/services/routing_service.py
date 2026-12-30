"""Road routing and ETA service using OpenRouteService.

Separates responder-to-patient ETA from patient-to-hospital ETA.
Falls back to straight-line (Haversine) distance only when ORS is unavailable,
clearly marked as approximate.
"""
import os
import math
from datetime import datetime, timezone
from typing import Optional, Dict, Any

import openrouteservice

ORS_API_KEY = os.getenv("OPENROUTESERVICE_API_KEY")


def _haversine_km(lat1, lon1, lat2, lon2):
    R = 6371.0
    p1, p2 = math.radians(lat1), math.radians(lat2)
    dphi = math.radians(lat2 - lat1)
    dlmb = math.radians(lon2 - lon1)
    a = math.sin(dphi / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dlmb / 2) ** 2
    return R * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a))


def _ors_client():
    key = os.getenv("OPENROUTESERVICE_API_KEY")
    if not key:
        return None
    return openrouteservice.Client(key=key)


def _route_summary(ors_client, start_lon, start_lat, end_lon, end_lat):
    """Return (distance_km, duration_min, provider, status, approximate)."""
    if ors_client is None:
        # Fallback: straight-line distance only, no verified ETA.
        dist = _haversine_km(start_lat, start_lon, end_lat, end_lon)
        return {
            "distance_km": round(dist, 2),
            "duration_min": None,
            "provider": "haversine",
            "distance_type": "straight_line",
            "route_status": "approximate",
            "approximate": True,
            "timestamp": datetime.now(timezone.utc).isoformat(),
        }
    try:
        route = ors_client.directions(
            coordinates=[(start_lon, start_lat), (end_lon, end_lat)],
            profile="driving-car",
            format="geojson",
        )
        summary = route["features"][0]["properties"]["summary"]
        return {
            "distance_km": round(summary["distance"] / 1000.0, 2),
            "duration_min": round(summary["duration"] / 60.0, 1),
            "provider": "openrouteservice",
            "distance_type": "road",
            "route_status": "ok",
            "approximate": False,
            "timestamp": datetime.now(timezone.utc).isoformat(),
        }
    except Exception:
        dist = _haversine_km(start_lat, start_lon, end_lat, end_lon)
        return {
            "distance_km": round(dist, 2),
            "duration_min": None,
            "provider": "haversine",
            "distance_type": "straight_line",
            "route_status": "fallback",
            "approximate": True,
            "timestamp": datetime.now(timezone.utc).isoformat(),
        }


def calculate_responder_to_patient_eta(responder_lat, responder_lon, patient_lat, patient_lon) -> Dict[str, Any]:
    ors = _ors_client()
    return _route_summary(ors, responder_lon, responder_lat, patient_lon, patient_lat)


def calculate_patient_to_hospital_eta(patient_lat, patient_lon, hospital_lat, hospital_lon) -> Dict[str, Any]:
    ors = _ors_client()
    return _route_summary(ors, patient_lon, patient_lat, hospital_lon, hospital_lat)


def compare_responders(responders, patient_lat, patient_lon):
    """Rank responders by road ETA (or distance when ETA unavailable)."""
    results = []
    for r in responders:
        info = calculate_responder_to_patient_eta(
            r["latitude"], r["longitude"], patient_lat, patient_lon
        )
        results.append({"responder": r, **info})
    # sort: prefer available ETA, then distance
    def key(x):
        if x.get("duration_min") is not None:
            return (0, x["duration_min"])
        return (1, x["distance_km"])
    results.sort(key=key)
    return results