"""Tests for hospital availability and selection."""
import sys
import os

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "backend"))

def test_hospital_route_exists():
    """Verify the hospital selection endpoint exists."""
    from main import app  # type: ignore
    routes = [r.path for r in app.routes if hasattr(r, "path")]
    assert "/hospital/{case_id}" in routes, "Hospital route not found"
    print("Hospital route test passed.")


def test_hospital_websocket_exists():
    """Verify the hospital WebSocket endpoint exists."""
    from main import app  # type: ignore
    routes = [r.path for r in app.routes if hasattr(r, "path")]
    assert "/ws/hospital/{case_id}" in routes, "Hospital WebSocket route not found"
    print("Hospital WebSocket route test passed.")


if __name__ == "__main__":
    test_hospital_route_exists()
    test_hospital_websocket_exists()
