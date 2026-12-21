import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", ".."))
from fastapi.testclient import TestClient
import main

client = TestClient(main.app)

def test_webhook_endpoint_exists():
    r = client.post("/sms/webhook")
    # Without signature -> 403
    assert r.status_code in (403, 422)


def test_webhook_invalid_signature():
    r = client.post("/sms/webhook", data={"MessageSid": "SM123", "MessageStatus": "delivered"})
    assert r.status_code == 403


def test_webhook_missing_signature_header():
    r = client.post("/sms/webhook", data={"MessageSid": "SM123"})
    assert r.status_code == 403


def test_validate_webhook_signature_no_token():
    from services.notification_service import validate_webhook_signature
    os.environ.pop("TWILIO_AUTH_TOKEN", None)
    assert validate_webhook_signature("http://x", {}, "sig") is False


def test_map_all_statuses():
    from services.notification_service import map_twilio_status
    for s in ["queued", "sending", "sent", "delivered", "undelivered", "failed"]:
        assert map_twilio_status(s) == s


def test_map_unknown_status():
    from services.notification_service import map_twilio_status
    assert map_twilio_status("random") == "unknown"