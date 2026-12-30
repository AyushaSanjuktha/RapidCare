from types import SimpleNamespace

from fastapi.testclient import TestClient

import main


class Query:
    def __init__(self, rows):
        self.rows = rows
        self.filters = {}
        self.columns = "*"

    def select(self, _columns):
        self.columns = _columns
        return self

    def eq(self, column, value):
        self.filters[column] = value
        return self

    def in_(self, column, values):
        self.filters[column] = values
        return self

    def limit(self, _count):
        return self

    def execute(self):
        rows = [
            row for row in self.rows
            if all(row.get(key) in value if isinstance(value, list)
                   else row.get(key) == value for key, value in self.filters.items())
        ]
        if self.columns != "*":
            rows = [{key: row[key] for key in self.columns.split(",") if key in row}
                    for row in rows]
        return SimpleNamespace(data=rows)


class Database:
    def __init__(self, data):
        self.data = data

    def table(self, name):
        return Query(self.data.get(name, []))


def test_existing_assignment_includes_contact_and_dispatch_details(monkeypatch):
    monkeypatch.setattr(main, "_db_ok", lambda: True)
    monkeypatch.setattr(main, "supabase", Database({
        "cases": [{"id": "case-1", "responder_id": "responder-1"}],
        "responders": [{"id": "responder-1", "name": "Alex", "phone": "+12345"}],
        "dispatch_requests": [{"case_id": "case-1", "responder_id": "responder-1",
                               "status": "accepted", "distance_km": 2, "eta_minutes": 5}],
    }))
    response = TestClient(main.app).post("/dispatch/case-1")
    assert response.status_code == 200
    assert response.json()["responder"] == {
        "id": "responder-1", "name": "Alex", "phone": "+12345",
        "status": "accepted", "distance_km": 2, "eta_minutes": 5,
    }


def test_duplicate_key_for_another_case_is_rejected(monkeypatch):
    monkeypatch.setattr(main, "_db_ok", lambda: True)
    monkeypatch.setattr(main, "supabase", Database({
        "cases": [{"id": "case-1", "responder_id": None, "latitude": 1, "longitude": 2}],
        "responders": [{"id": "responder-1", "availability_status": "available"}],
        "dispatch_requests": [{"id": "dispatch-1", "case_id": "other-case"}],
    }))
    monkeypatch.setattr(main, "select_best_responder", lambda *args: (
        {"id": "responder-1"}, {"distance_km": 1, "duration_min": 2}))
    monkeypatch.setattr(main, "atomic_assign", lambda *args: {
        "status": "duplicate", "dispatch_id": "dispatch-1", "responder_id": "responder-2"})
    response = TestClient(main.app).post("/dispatch/case-1?idempotency_key=used")
    assert response.status_code == 409
