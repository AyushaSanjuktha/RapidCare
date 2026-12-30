import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", ".."))
from services.clinical_safety_service import evaluate_safety

def test_chest_pain_overrides_low():
    d = evaluate_safety("I have chest pain", "Low", 0.9)
    assert d["final_severity"] == "High"
    assert "chest_pain" in d["triggered_warnings"]

def test_low_confidence_requires_review():
    d = evaluate_safety("mild headache", "Low", 0.3)
    assert d["requires_human_review"] is True

def test_missing_symptoms_requires_review():
    d = evaluate_safety("", "Low", 0.9)
    assert d["requires_human_review"] is True

def test_model_version_tracked():
    d = evaluate_safety("fever", "Medium", 0.8)
    assert "model_version" in d
    assert d["clinical_validation_status"] == "not_clinically_validated"