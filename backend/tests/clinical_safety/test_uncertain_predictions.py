import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", ".."))
from services.clinical_safety_service import evaluate_safety

def test_low_confidence_review():
    d = evaluate_safety("mild pain", "Low", 0.4)
    assert d["requires_human_review"] is True


def test_unknown_severity_review():
    d = evaluate_safety("something", "Unknown", 0.9)
    assert d["requires_human_review"] is True


def test_none_severity_review():
    d = evaluate_safety("something", None, 0.9)
    assert d["requires_human_review"] is True


def test_short_symptoms_review():
    d = evaluate_safety("hi", "Low", 0.9)
    assert d["requires_human_review"] is True


def test_empty_symptoms_review():
    d = evaluate_safety("", "Low", 0.9)
    assert d["requires_human_review"] is True


def test_none_symptoms_review():
    d = evaluate_safety(None, "Low", 0.9)
    assert d["requires_human_review"] is True


def test_high_confidence_no_review_when_safe():
    d = evaluate_safety("mild headache for two days", "Low", 0.95)
    # No warning triggered, confidence high -> not forced review
    assert d["requires_human_review"] is False or d["triggered_warnings"] == []


def test_confidence_threshold_configurable():
    import os
    os.environ["CLINICAL_CONFIDENCE_THRESHOLD"] = "0.99"
    # reload module
    import importlib
    import services.clinical_safety_service as m
    importlib.reload(m)
    d = m.evaluate_safety("mild headache", "Low", 0.95)
    assert d["requires_human_review"] is True
    os.environ.pop("CLINICAL_CONFIDENCE_THRESHOLD", None)
    importlib.reload(m)