import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", ".."))
from fastapi.testclient import TestClient
import main
import threading

client = TestClient(main.app)


def test_two_dispatch_same_case_no_crash():
    results = []

    def worker():
        r = client.post("/dispatch/same-case-123")
        results.append(r.status_code)

    t1 = threading.Thread(target=worker)
    t2 = threading.Thread(target=worker)
    t1.start()
    t2.start()
    t1.join()
    t2.join()
    # Both should return 503 (DB unavailable) without crashing
    assert all(s == 503 for s in results)
    assert len(results) == 2


def test_two_sos_same_time_no_crash():
    results = []

    def worker():
        r = client.post("/sos", json={
            "user_id": "u1", "latitude": 1.0, "longitude": 2.0,
            "emergency_type": "medical", "symptoms": "pain",
        })
        results.append(r.status_code)

    t1 = threading.Thread(target=worker)
    t2 = threading.Thread(target=worker)
    t1.start()
    t2.start()
    t1.join()
    t2.join()
    assert all(s == 503 for s in results)


def test_concurrent_status_updates_no_crash():
    results = []

    def worker(status):
        r = client.post(f"/case/c1/status?status={status}")
        results.append(r.status_code)

    t1 = threading.Thread(target=worker, args=("arrived",))
    t2 = threading.Thread(target=worker, args=("completed",))
    t1.start()
    t2.start()
    t1.join()
    t2.join()
    assert all(s in (400, 503) for s in results)


def test_concurrent_hospital_selection_no_crash():
    results = []

    def worker():
        r = client.post("/hospital/h1")
        results.append(r.status_code)

    threads = [threading.Thread(target=worker) for _ in range(3)]
    for t in threads:
        t.start()
    for t in threads:
        t.join()
    assert all(s == 503 for s in results)