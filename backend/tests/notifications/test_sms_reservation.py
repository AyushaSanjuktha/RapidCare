from types import SimpleNamespace

from fastapi.testclient import TestClient

import main


class Query:
    def __init__(self, table, storage):
        self.table = table
        self.storage = storage
        self.operation = None
        self.payload = None

    def select(self, _):
        return self

    def eq(self, *_):
        return self

    def insert(self, payload):
        self.operation, self.payload = "insert", payload
        return self

    def update(self, payload):
        self.operation, self.payload = "update", payload
        return self

    def execute(self):
        if self.table == "cases":
            return SimpleNamespace(data=[{"severity": "High", "latitude": 1, "longitude": 2}])
        if self.operation == "insert":
            if self.storage:
                raise ValueError("duplicate key")
            self.storage.update({"id": "notification-1", "provider_sid": None, **self.payload})
        elif self.operation == "update":
            self.storage.update(self.payload)
        return SimpleNamespace(data=[self.storage.copy()])


def test_repeated_sms_request_submits_once(monkeypatch):
    storage = {}
    calls = []
    monkeypatch.setattr(main, "_db_ok", lambda: True)
    monkeypatch.setattr(main, "sms_configured", lambda: True)
    monkeypatch.setattr(main, "supabase", SimpleNamespace(table=lambda name: Query(name, storage)))
    monkeypatch.setattr(main, "send_sms", lambda *args, **kwargs: (
        calls.append(args) or {"status": "submitted", "provider": "twilio", "provider_sid": "SM1"}))
    client = TestClient(main.app)
    payload = {"case_id": "case-1", "recipient": "+12345"}
    first = client.post("/sms-notify", json=payload)
    second = client.post("/sms-notify", json=payload)
    assert first.status_code == second.status_code == 200
    assert first.json()["provider_sid"] == second.json()["provider_sid"] == "SM1"
    assert second.json()["duplicate"] is True
    assert len(calls) == 1
    assert client.post("/sms-notify", json={**payload, "recipient": "+99999"}).status_code == 409
