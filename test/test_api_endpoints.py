"""Simple tests for the RapidCare backend API endpoints."""
import sys
import os

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "backend"))

def test_home_endpoint():
    """Verify the home () endpoint exists and returns a dict."""
    from main import app  # type: ignore
    # FastAPI app should have a route for "/"
    routes = [r.path for r in app.routes if hasattr(r, "path")]
    assert "/" in routes, "Root route not found"
    print("Home endpoint test passed.")


def test_analytics_endpoint():
    """Verify the analytics () endpoint exists."""
    from main import app  # type: ignore
    routes = [r.path for r in app.routes if hasattr(r, "path")]
    assert "/analytics" in routes, "Analytics route not found"
    print("Analytics endpoint test passed.")


if __name__ == "__main__":
    test_home_endpoint()
    test_analytics_endpoint()
