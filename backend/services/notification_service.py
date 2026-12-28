"""Twilio SMS notification service with delivery tracking."""
import os
from datetime import datetime, timezone
from typing import Optional, Dict, Any

try:
    from twilio.rest import Client as TwilioClient
    from twilio.request_validator import RequestValidator
    TWILIO_AVAILABLE = True
except Exception:  # pragma: no cover
    TWILIO_AVAILABLE = False
    TwilioClient = None
    RequestValidator = None


def _creds():
    return (
        os.getenv("TWILIO_ACCOUNT_SID"),
        os.getenv("TWILIO_AUTH_TOKEN"),
        os.getenv("TWILIO_PHONE_NUMBER"),
    )


def is_configured() -> bool:
    sid, token, phone = _creds()
    return bool(sid and token and phone)


def send_sms(recipient: str, body: str, idempotency_key: Optional[str] = None) -> Dict[str, Any]:
    """Submit an SMS via Twilio. Returns submission result (not delivery proof)."""
    sid, token, phone = _creds()
    if not (sid and token and phone):
        return {
            "provider": "twilio",
            "status": "blocked",
            "reason": "missing_credentials",
            "provider_sid": None,
        }
    if not TWILIO_AVAILABLE:
        return {
            "provider": "twilio",
            "status": "blocked",
            "reason": "twilio_sdk_missing",
            "provider_sid": None,
        }
    # Validate recipient
    if not recipient or not recipient.startswith("+"):
        return {
            "provider": "twilio",
            "status": "failed",
            "reason": "invalid_recipient",
            "provider_sid": None,
        }
    try:
        client = TwilioClient(sid, token)
        options = {"body": body, "from_": phone, "to": recipient}
        callback = os.getenv("TWILIO_STATUS_CALLBACK_URL")
        if callback:
            options["status_callback"] = callback
        msg = client.messages.create(**options)
        return {
            "provider": "twilio",
            "status": "submitted",  # submitted != delivered
            "provider_sid": msg.sid,
            "message_status": msg.status,  # queued/sending/sent
        }
    except Exception as exc:
        return {
            "provider": "twilio",
            "status": "failed",
            "reason": str(exc),
            "provider_sid": None,
        }


def validate_webhook_signature(url: str, params: dict, signature: str) -> bool:
    sid, token, _ = _creds()
    if not token:
        return False
    if not TWILIO_AVAILABLE or RequestValidator is None:
        return False
    validator = RequestValidator(token)
    return validator.validate(url, params, signature)


def map_twilio_status(twilio_status: str) -> str:
    mapping = {
        "queued": "queued",
        "sending": "sending",
        "sent": "sent",
        "delivered": "delivered",
        "undelivered": "undelivered",
        "failed": "failed",
    }
    return mapping.get(twilio_status, "unknown")
