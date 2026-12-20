"""Simple test to verify the RapidCare ML modules import and models load."""
import sys
import os

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "backend"))

def test_triage_import():
    """Import the triage predictor."""
    from triage import predict_severity  # type: ignore
    # Call with a sample symptom string
    result = predict_severity("severe chest pain")
    assert result is not None
    print("Triage import test passed.")


def test_injury_import():
    """Import the injury classifier."""
    from classify_injury import classify_injury  # type: ignore
    # The function expects bytes; just verify it's callable
    assert callable(classify_injury)
    print("Injury classifier import test passed.")


if __name__ == "__main__":
    test_triage_import()
    test_injury_import()
