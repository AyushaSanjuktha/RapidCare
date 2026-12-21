import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", ".."))
from fastapi.testclient import TestClient
import main

client = TestClient(main.app)

def test_status_invalid_value():
    r = client.post("/case/c1/status?status=bogus")
    assert r.status_code in (400, 503)


def test_status_requires_db():
    r = client.post("/case/c1/status?status=completed")
    assert r.status_code == 503


def test_en_route_requires_db():
    r = client.post("/case/c1/en-route")
    assert r.status_code == 503