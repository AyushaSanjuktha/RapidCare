from types import SimpleNamespace

from fastapi.testclient import TestClient

import main


class CaseTable:
    def insert(self, row):
        self.row = row
        return self

    def execute(self):
        return SimpleNamespace(data=[{"id": "case-1", **self.row}])


def test_sos_without_symptoms_requests_human_review(monkeypatch):
    monkeypatch.setattr(main, "_db_ok", lambda: True)
    monkeypatch.setattr(main, "supabase", SimpleNamespace(table=lambda _: CaseTable()))
    monkeypatch.setattr(main, "record_safety_decision", lambda *_: None)
    response = TestClient(main.app).post("/sos", json={
        "user_id": "u1", "latitude": 10, "longitude": 20, "emergency_type": "medical",
    })
    assert response.status_code == 200
    assert response.json()["severity"] is None
    assert response.json()["safety"]["requires_human_review"] is True
    assert response.json()["safety"]["prediction_confidence"] is None


def test_sos_rejects_invalid_coordinates():
    client = TestClient(main.app)
    for latitude, longitude in [(91, 0), (-91, 0), (0, 181), (0, -181)]:
        response = client.post("/sos", json={
            "user_id": "u1", "latitude": latitude, "longitude": longitude,
            "emergency_type": "medical",
        })
        assert response.status_code == 422
