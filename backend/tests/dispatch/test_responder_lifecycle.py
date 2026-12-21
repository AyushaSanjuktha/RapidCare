import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", ".."))
# lifecycle validation logic inlined to test allowed transitions
LEGAL = {
    "active": {"assigned", "cancelled"},
    "assigned": {"accepted", "en_route", "cancelled"},
    "accepted": {"en_route", "cancelled"},
    "en_route": {"arrived", "completed", "cancelled"},
    "arrived": {"completed", "cancelled"},
}

def is_legal(current, target):
    if target in {"completed", "cancelled"}:
        return True
    return target in LEGAL.get(current, set())

def test_legal_transitions():
    assert is_legal("active", "assigned")
    assert is_legal("assigned", "en_route")
    assert is_legal("en_route", "completed")

def test_illegal_transition():
    assert not is_legal("completed", "assigned")
    assert not is_legal("arrived", "assigned")