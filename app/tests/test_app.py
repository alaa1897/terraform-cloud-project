import os

os.environ.pop("DB_HOST", None)  # tests run without a database

from fastapi.testclient import TestClient  # noqa: E402

from main import app  # noqa: E402

client = TestClient(app)


def test_healthz():
    r = client.get("/healthz")
    assert r.status_code == 200
    assert r.text == "ok"


def test_api_info_fields():
    data = client.get("/api/info").json()
    for key in ("version", "pod", "node", "instance_id", "az", "database"):
        assert key in data
    assert data["database"]["status"] == "not configured"


def test_index_renders_without_database():
    r = client.get("/")
    assert r.status_code == 200
    assert "Availability zone" in r.text
    assert "not configured" in r.text


def test_metrics_exposed_and_counting():
    client.get("/api/info")
    body = client.get("/metrics").text
    assert "app_requests_total" in body
    assert 'path="/api/info"' in body
