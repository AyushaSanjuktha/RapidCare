import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", ".."))
from services.notification_service import send_sms, is_configured, map_twilio_status

def test_missing_creds_blocked():
    # ensure env not set
    os.environ.pop("TWILIO_ACCOUNT_SID", None)
    os.environ.pop("TWILIO_AUTH_TOKEN", None)
    os.environ.pop("TWILIO_PHONE_NUMBER", None)
    r = send_sms("+1234567890", "hello")
    assert r["status"] == "blocked"
    assert r["reason"] == "missing_credentials"

def test_invalid_recipient():
    os.environ["TWILIO_ACCOUNT_SID"] = "x"
    os.environ["TWILIO_AUTH_TOKEN"] = "y"
    os.environ["TWILIO_PHONE_NUMBER"] = "+10000000000"
    r = send_sms("123", "hello")
    assert r["status"] == "failed"
    assert r["reason"] == "invalid_recipient"

def test_status_mapping():
    assert map_twilio_status("delivered") == "delivered"
    assert map_twilio_status("sent") == "sent"
    assert map_twilio_status("foo") == "unknown"