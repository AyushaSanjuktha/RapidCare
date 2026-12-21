import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", ".."))
from services.notification_service import send_sms, is_configured

def test_missing_sid_blocked():
    os.environ.pop("TWILIO_ACCOUNT_SID", None)
    os.environ["TWILIO_AUTH_TOKEN"] = "t"
    os.environ["TWILIO_PHONE_NUMBER"] = "+1000"
    r = send_sms("+123", "hi")
    assert r["status"] == "blocked"


def test_missing_token_blocked():
    os.environ["TWILIO_ACCOUNT_SID"] = "s"
    os.environ.pop("TWILIO_AUTH_TOKEN", None)
    os.environ["TWILIO_PHONE_NUMBER"] = "+1000"
    r = send_sms("+123", "hi")
    assert r["status"] == "blocked"


def test_missing_phone_blocked():
    os.environ["TWILIO_ACCOUNT_SID"] = "s"
    os.environ["TWILIO_AUTH_TOKEN"] = "t"
    os.environ.pop("TWILIO_PHONE_NUMBER", None)
    r = send_sms("+123", "hi")
    assert r["status"] == "blocked"


def test_empty_recipient_failed():
    os.environ["TWILIO_ACCOUNT_SID"] = "s"
    os.environ["TWILIO_AUTH_TOKEN"] = "t"
    os.environ["TWILIO_PHONE_NUMBER"] = "+1000"
    r = send_sms("", "hi")
    assert r["status"] == "failed"


def test_recipient_without_plus_failed():
    os.environ["TWILIO_ACCOUNT_SID"] = "s"
    os.environ["TWILIO_AUTH_TOKEN"] = "t"
    os.environ["TWILIO_PHONE_NUMBER"] = "+1000"
    r = send_sms("12345", "hi")
    assert r["status"] == "failed"
    assert r["reason"] == "invalid_recipient"


def test_is_configured_false_when_missing():
    os.environ.pop("TWILIO_ACCOUNT_SID", None)
    assert is_configured() is False