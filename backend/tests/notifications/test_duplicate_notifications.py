import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", ".."))

def test_sms_notifications_table_in_migration():
    import pathlib
    sql = pathlib.Path(__file__).resolve().parents[3].joinpath("migrations", "002_sms_notifications.sql").read_text()
    assert "sms_notifications" in sql
    assert "idempotency_key" in sql
    assert "uq_sms_idempotency" in sql


def test_sms_table_has_required_columns():
    import pathlib
    sql = pathlib.Path(__file__).resolve().parents[3].joinpath("migrations", "002_sms_notifications.sql").read_text()
    for col in ["provider_sid", "message_status", "attempts", "error_code",
                "created_at", "sent_at", "delivered_at", "updated_at"]:
        assert col in sql


def test_sms_status_values_documented():
    from services.notification_service import map_twilio_status
    # All delivery states distinguishable
    assert map_twilio_status("queued") == "queued"
    assert map_twilio_status("sending") == "sending"
    assert map_twilio_status("sent") == "sent"
    assert map_twilio_status("delivered") == "delivered"
    assert map_twilio_status("undelivered") == "undelivered"
    assert map_twilio_status("failed") == "failed"