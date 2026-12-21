import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", ".."))
from fastapi.testclient import TestClient
import main

client = TestClient(main.app)

def test_sms_notify_missing_case_id():
    r = client.post("/sms-notify", json={})
    # case_id required -> 422 (validation) or 503 (db)
    assert r.status_code in (400, 422, 503)


def test_sms_notify_requires_db():
    r = client.post("/sms-notify", json={"case_id": "x"})
    assert r.status_code == 503


def test_sms_notify_invalid_json():
    r = client.post("/sms-notify", data="not json", headers={"Content-Type": "application/json"})
    assert r.status_code in (400, 422)