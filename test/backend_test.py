"""Simple test to verify the RapidCare backend imports and runs."""
import sys
import os

# Ensure the backend directory is on the path
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "backend"))

def test_import():
    """Import the FastAPI app and verify it starts without errors."""
    from main import app  # type: ignore
    # FastAPI app should be created successfully
    assert app is not None
    print("Backend import test passed.")


if __name__ == "__main__":
    test_import()
