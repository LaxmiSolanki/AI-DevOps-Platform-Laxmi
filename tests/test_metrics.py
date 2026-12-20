from app.main import app, APP_ENV
from prometheus_client.parser import text_string_to_metric_families


def samples(client):
    response = client.get("/metrics")
    assert response.status_code == 200
    assert response.content_type.startswith("text/plain")
    return [sample for family in text_string_to_metric_families(response.get_data(as_text=True)) for sample in family.samples]


def value(data, name, labels):
    return next((s.value for s in data if s.name == name and s.labels == labels), 0)


def test_home_and_health_contract():
    client = app.test_client()
    assert client.get("/").get_data(as_text=True) == "AI DevOps Platform is running"
    assert client.get("/health").json == {"status": "healthy", "environment": APP_ENV}


def test_metrics():
    client = app.test_client()
    labels = {"method": "GET", "endpoint": "/", "status": "200"}
    before = value(samples(client), "http_requests_total", labels)
    assert client.get("/").status_code == 200
    assert client.get("/unknown-test-path").status_code == 404
    data = samples(client)
    assert value(data, "http_requests_total", labels) == before + 1
    assert value(data, "http_requests_total", {"method": "GET", "endpoint": "unmatched", "status": "404"}) >= 1
    assert value(data, "http_request_duration_seconds_count", {"method": "GET", "endpoint": "/"}) >= 1
    assert any(s.name == "http_requests_in_progress" and s.value == 0 for s in data)
    assert any(s.name == "platform_info" and s.labels.get("environment") == APP_ENV for s in data)
    assert not any(s.labels.get("endpoint") == "/metrics" for s in data)
