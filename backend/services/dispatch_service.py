"""Atomic responder dispatch service."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from services.routing_service import calculate_responder_to_patient_eta


def select_best_responder(responders, patient_lat, patient_lon):
    ranked = []
    for r in responders:
        info = calculate_responder_to_patient_eta(
            r["latitude"], r["longitude"], patient_lat, patient_lon
        )
        ranked.append((r, info))
    # sort by ETA then distance
    def key(item):
        info = item[1]
        if info.get("duration_min") is not None:
            return (0, info["duration_min"])
        return (1, info["distance_km"])
    ranked.sort(key=key)
    if not ranked:
        return None, None
    return ranked[0]


def atomic_assign(supabase, case_id, responder, distance_km, eta_minutes, idempotency_key=None):
    """Assign only through the transactional database operation."""
    res = supabase.rpc("assign_responder_atomic", {
        "p_case_id": case_id,
        "p_responder_id": responder["id"],
        "p_distance_km": distance_km,
        "p_eta_minutes": eta_minutes,
        "p_idempotency_key": idempotency_key,
    }).execute()
    return res.data
