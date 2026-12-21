import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", ".."))

def test_triage_model_loads():
    from triage import predict_severity
    r = predict_severity("chest pain")
    assert "severity_class" in r
    assert "confidence" in r


def test_triage_critical_symptoms():
    from triage import predict_severity
    r = predict_severity("unconscious bleeding")
    assert r["severity_class"] == 1


def test_triage_mild_symptoms():
    from triage import predict_severity
    r = predict_severity("mild headache")
    assert r["severity_class"] in (3, 4, 5)


def test_injury_classifier_loads():
    from classify_injury import classify_injury
    import io
    from PIL import Image
    img = Image.new("RGB", (100, 100), color="red")
    buf = io.BytesIO()
    img.save(buf, format="JPEG")
    r = classify_injury(buf.getvalue())
    assert "injury_type" in r
    assert "confidence" in r
    assert "all_probabilities" in r


def test_injury_classifier_10_classes():
    from classify_injury import classify_injury, _load_class_names
    names = _load_class_names()
    assert len(names) == 10


def test_injury_classifier_laceration_spelling():
    from classify_injury import _load_class_names
    names = _load_class_names()
    assert names[5] == "Laceration"


def test_class_names_index_preserved():
    from classify_injury import _load_class_names
    names = _load_class_names()
    # index 5 must be Laceration (was Laseration)
    assert names[5] == "Laceration"
    assert len(names) == 10