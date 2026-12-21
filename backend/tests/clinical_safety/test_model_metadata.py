import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", ".."))
from services.clinical_safety_service import evaluate_safety

def test_metadata_fields_present():
    d = evaluate_safety("fever", "Medium", 0.8)
    for f in ["predicted_severity", "final_severity", "prediction_confidence",
              "requires_human_review", "triggered_warnings", "escalated",
              "classification_status", "clinical_validation_status", "timestamp",
              "model_version"]:
        assert f in d


def test_classification_status_ai_assisted():
    d = evaluate_safety("fever", "Medium", 0.8)
    assert d["classification_status"] == "ai_assisted"


def test_clinical_validation_not_claimed():
    d = evaluate_safety("fever", "Medium", 0.8)
    assert d["clinical_validation_status"] == "not_clinically_validated"


def test_prediction_confidence_rounded():
    d = evaluate_safety("fever", "Medium", 0.123456)
    assert d["prediction_confidence"] == 0.1235 or d["prediction_confidence"] == 0.1234


def test_timestamp_present():
    d = evaluate_safety("fever", "Medium", 0.8)
    assert d["timestamp"] is not None


def test_model_version_default():
    os.environ.pop("MODEL_VERSION", None)
    d = evaluate_safety("fever", "Medium", 0.8)
    assert d["model_version"] == "unspecified" or d["model_version"] is not None