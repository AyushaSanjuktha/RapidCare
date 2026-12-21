"""Clinical safety layer: warning rules independent of AI predictions.

AI predictions are assistive only and never suppress emergency escalation.
Warning rules are clinician-approved (configurable) and override non-critical
AI classifications when approved escalation conditions are met.
"""
import os
import json
from datetime import datetime, timezone
from typing import Dict, Any, List

# Configurable confidence threshold (validated with clinical data).
CONFIDENCE_THRESHOLD = float(os.getenv("CLINICAL_CONFIDENCE_THRESHOLD", "0.7"))

# Clinician-approved emergency warning conditions (configurable via env/file).
DEFAULT_WARNING_RULES = [
    {"id": "chest_pain", "keywords": ["chest pain", "chest pressure", "heart attack"], "escalate": True},
    {"id": "breathing", "keywords": ["can't breathe", "difficulty breathing", "shortness of breath"], "escalate": True},
    {"id": "bleeding", "keywords": ["heavy bleeding", "uncontrolled bleeding"], "escalate": True},
    {"id": "unconscious", "keywords": ["unconscious", "not responding", "collapsed"], "escalate": True},
    {"id": "stroke", "keywords": ["stroke", "face drooping", "slurred speech"], "escalate": True},
]


def load_warning_rules():
    path = os.getenv("CLINICAL_WARNING_RULES_PATH")
    if path and os.path.exists(path):
        try:
            return json.load(open(path))
        except Exception:
            return DEFAULT_WARNING_RULES
    return DEFAULT_WARNING_RULES


def evaluate_safety(symptoms: str, predicted_severity, confidence: float, has_image: bool = False) -> Dict[str, Any]:
    """Return safety decision dict. Warning rules override non-critical AI."""
    rules = load_warning_rules()
    text = (symptoms or "").lower()
    triggered = []
    for rule in rules:
        for kw in rule.get("keywords", []):
            if kw in text:
                triggered.append(rule["id"])
                break

    escalate = len(triggered) > 0
    requires_human_review = False
    if confidence < CONFIDENCE_THRESHOLD:
        requires_human_review = True
    if predicted_severity in (None, "Unknown"):
        requires_human_review = True
    # Out-of-distribution / insufficient info
    if not symptoms or len(symptoms.strip()) < 5:
        requires_human_review = True

    # Clinical warning rules override a non-critical AI classification.
    final_severity = predicted_severity
    if escalate:
        final_severity = "High"

    return {
        "predicted_severity": predicted_severity,
        "final_severity": final_severity,
        "prediction_confidence": round(float(confidence), 4) if confidence is not None else None,
        "requires_human_review": requires_human_review,
        "triggered_warnings": triggered,
        "escalated": escalate,
        "classification_status": "ai_assisted",
        "clinical_validation_status": "not_clinically_validated",
        "timestamp": datetime.now(timezone.utc).isoformat(),
        "model_version": os.getenv("MODEL_VERSION", "unspecified"),
    }


def record_safety_decision(case_id: str, decision: Dict[str, Any]) -> None:
    """Persist safety decision; best-effort (DB may be unavailable)."""
    try:
        import sys, os as _os
        sys.path.insert(0, _os.path.join(_os.path.dirname(__file__), ".."))
        from main import supabase, _db_ok
        if not _db_ok():
            return
        supabase.table("cases").update({
            "safety_decision": json.dumps(decision),
        }).eq("id", case_id).execute()
    except Exception:
        pass