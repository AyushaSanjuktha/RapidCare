"""Tests for real-time WebSocket broadcast manager."""
import sys
import os

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "backend"))

def test_manager_exists():
    """Verify the WebSocket manager class exists."""
    from main import manager  # type: ignore
    assert manager is not None
    print("Manager exists test passed.")


def test_broadcast_callable():
    """Verify the broadcast method is callable."""
    from main import manager  # type: ignore
    assert callable(manager.broadcast)
    print("Broadcast callable test passed.")


if __name__ == "__main__":
    test_manager_exists()
    test_broadcast_callable()
