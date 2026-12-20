
import io
import json
import logging
from datetime import datetime

import pytest

from app.main import app, APP_ENV, LOGGER
from app.logging_config import log_http_request


@pytest.fixture
def captured_logs():
    stream = io.StringIO()

    handler = logging.StreamHandler(stream)
    handler.setFormatter(logging.Formatter("%(message)s"))

    LOGGER.addHandler(handler)

    try:
        yield stream
    finally:
        LOGGER.removeHandler(handler)
        handler.close()


def records(stream):
    return [
        json.loads(line)
        for line in stream.getvalue().splitlines()
        if line.strip()
    ]


def test_successful_request_logging(captured_logs):
    client = app.test_client()

    response = client.get("/")

    assert response.status_code == 200

    entries = records(captured_logs)
    assert len(entries) == 1

    entry = entries[0]

    assert entry["level"] == "INFO"
    assert entry["service"] == "ai-devops-platform"
    assert entry["environment"] == APP_ENV
    assert entry["event"] == "http_request"
    assert entry["method"] == "GET"
    assert entry["endpoint"] == "/"
    assert entry["status"] == 200
    assert entry["duration_ms"] >= 0

    timestamp = datetime.fromisoformat(
        entry["timestamp"].replace("Z", "+00:00")
    )

    assert timestamp.utcoffset().total_seconds() == 0


def test_client_error_logging(captured_logs):
    client = app.test_client()

    response = client.get("/unknown-logging-test-path")

    assert response.status_code == 404

    entries = records(captured_logs)
    assert len(entries) == 1

    assert entries[0]["level"] == "WARNING"
    assert entries[0]["endpoint"] == "unmatched"
    assert entries[0]["status"] == 404


def test_successful_probe_logs_suppressed(captured_logs):
    client = app.test_client()

    assert client.get("/health").status_code == 200
    assert client.get("/metrics").status_code == 200

    assert records(captured_logs) == []


@pytest.mark.parametrize(
    "endpoint,status,expected_level",
    [
        ("/", 500, "ERROR"),
        ("/health", 503, "ERROR"),
        ("/metrics", 500, "ERROR"),
        ("/health", 400, "WARNING"),
    ],
)
def test_error_severity(
    captured_logs,
    endpoint,
    status,
    expected_level,
):
    log_http_request(
        logger=LOGGER,
        environment=APP_ENV,
        method="GET",
        endpoint=endpoint,
        status=status,
        duration_ms=1.25,
    )

    entries = records(captured_logs)
    assert len(entries) == 1

    assert entries[0]["level"] == expected_level
    assert entries[0]["status"] == status
    assert entries[0]["endpoint"] == endpoint


def test_sensitive_request_data_not_logged(captured_logs):
    client = app.test_client()

    response = client.get(
        "/?token=synthetic-query-secret",
        headers={
            "Authorization": "Bearer synthetic-header-secret",
            "X-Test-Secret": "synthetic-custom-secret",
        },
    )

    assert response.status_code == 200

    raw_logs = captured_logs.getvalue()

    assert "synthetic-query-secret" not in raw_logs
    assert "synthetic-header-secret" not in raw_logs
    assert "synthetic-custom-secret" not in raw_logs

    entries = records(captured_logs)

    assert len(entries) == 1
    assert entries[0]["endpoint"] == "/"