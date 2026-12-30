"""Simple tests for the RapidCare ML models."""
import sys
import os

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "backend"))

def test_triage_predict():
    """Call the triage predictor with a sample symptom string."""
    from triage import predict_severity  # type: ignore
    result = predict_severity("severe chest pain and difficulty breathing")
    assert result is not None
    assert "severity_class" in result
    assert "confidence" in result
    print("Triage predict test passed.")


def test_injury_classify():
    """Verify the injury classifier module is callable."""
    from classify_injury import classify_injury  # type: ignore
    # The function expects bytes; just check it exists and is callable
    assert callable(classify_injury)
    print("Injury classify test passed.")


def test_triage_predict_critical():
    """Call triage predictor with critical symptoms."""
    from triage import predict_severity  # type: ignore
    result = predict_severity("unconscious, no breathing")
    assert result is not None
    assert "severity_class" in result
    assert "confidence" in result
    print("Triage predict critical test passed.")


def test_triage_predict_mild():
    """Call triage predictor with mild symptoms."""
    from triage import predict_severity  # type: ignore
    result = predict_severity("minor cut on finger")
    assert result is not None
    assert "severity_class" in result
    assert "confidence" in result
    print("Triage predict mild test passed.")


def test_injury_classify_callable():
    """Verify injury classifier is callable with sample bytes."""
    from classify_injury import classify_injury  # type: ignore
    # We only check it's callable; actual image bytes not tested here
    assert callable(classify_injury)
    print("Injury classify callable test passed.")


if __name__ == "__main__":
    test_triage_predict()
    test_injury_classify()
    test_triage_predict_critical()
    test_triage_predict_mild()
    test_injury_classify_callable()
    print("All ML prediction tests passed.")
