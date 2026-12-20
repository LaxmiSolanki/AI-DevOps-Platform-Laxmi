
"""Verify anomaly detection and resilience without cluster mutations."""

import pytest

from ai_engine.models import CollectionResult
from ai_engine.analyzer import analyze
from ai_engine.llm_provider import ProviderError


def vector(value):
    return [
        {
            "metric": {},
            "value": [0, str(value)],
        }
    ]


def healthy_results():
    return [
        CollectionResult(
            source="prometheus",
            success=True,
            data={
                "application_up": vector(1),
                "cpu_cores": vector(0.005),
                "memory_bytes": vector(26000000),
                "latency_p95_seconds": vector(0.005),
                "http_5xx_rate": vector(0),
                "alerts": [],
                "collection_errors": {},
            },
        ),
        CollectionResult(
            source="loki",
            success=True,
            data={
                "records": [{"status": 200}],
            },
        ),
        CollectionResult(
            source="kubernetes",
            success=True,
            data={
                "desired_replicas": 1,
                "available_replicas": 1,
                "ready_replicas": 1,
                "pods": [
                    {
                        "phase": "Running",
                        "containers": [
                            {
                                "ready": True,
                                "restarts": 0,
                            }
                        ],
                    }
                ],
            },
        ),
    ]


def finding_codes(report):
    return {
        finding["code"]
        for finding in report["findings"]
    }


def test_healthy_infrastructure():
    report = analyze(healthy_results())

    assert report["health_status"] == "healthy_observed"
    assert report["mode"] == "rule_based"
    assert report["findings"] == []


def test_application_unavailable():
    results = healthy_results()
    results[0].data["application_up"] = vector(0)

    report = analyze(results)

    assert report["health_status"] == "unhealthy"
    assert "APPLICATION_UNAVAILABLE" in finding_codes(report)


def test_partial_target_failure():
    results = healthy_results()
    results[0].data["application_up"] = vector(1) + vector(0)

    report = analyze(results)

    assert "TARGET_DOWN" in finding_codes(report)


def test_replica_mismatch():
    results = healthy_results()
    results[2].data["desired_replicas"] = 2

    report = analyze(results)

    assert "REPLICA_MISMATCH" in finding_codes(report)


def test_zero_available_replicas():
    results = healthy_results()
    results[2].data["available_replicas"] = 0

    report = analyze(results)

    assert report["health_status"] == "unhealthy"
    assert "REPLICA_MISMATCH" in finding_codes(report)


@pytest.mark.parametrize(
    "reason",
    [
        "CrashLoopBackOff",
        "ImagePullBackOff",
        "CreateContainerConfigError",
    ],
)
def test_container_failure(reason):
    results = healthy_results()

    container = results[2].data["pods"][0]["containers"][0]

    container["ready"] = False
    container["reason"] = reason

    report = analyze(results)

    assert report["health_status"] == "unhealthy"
    assert "CONTAINER_FAILURE" in finding_codes(report)
    assert "CONTAINER_NOT_READY" in finding_codes(report)


def test_oom_and_restart_history():
    results = healthy_results()

    container = results[2].data["pods"][0]["containers"][0]

    container["last_termination_reason"] = "OOMKilled"
    container["restarts"] = 3

    report = analyze(results)

    assert "OOM_HISTORY" in finding_codes(report)
    assert "RESTART_HISTORY" in finding_codes(report)


def test_http_server_error_metric():
    results = healthy_results()
    results[0].data["http_5xx_rate"] = vector(0.2)

    report = analyze(results)

    assert "HTTP_5XX" in finding_codes(report)


def test_http_server_error_log():
    results = healthy_results()
    results[1].data["records"] = [{"status": 500}]

    report = analyze(results)

    assert "HTTP_5XX" in finding_codes(report)


def test_high_latency():
    results = healthy_results()
    results[0].data["latency_p95_seconds"] = vector(2.5)

    report = analyze(results)

    assert "HIGH_LATENCY" in finding_codes(report)


def test_missing_resource_metrics():
    results = healthy_results()
    results[0].data["memory_bytes"] = []

    report = analyze(results)

    assert report["health_status"] == "degraded_or_incomplete"
    assert "MISSING_METRIC" in finding_codes(report)


def test_monitoring_collection_failure():
    results = healthy_results()

    results[0].success = False
    results[0].error = "Synthetic collection failure"

    report = analyze(results)

    assert "COLLECTION_FAILURE" in finding_codes(report)


def test_active_prometheus_alert():
    results = healthy_results()

    results[0].data["alerts"] = [
        {"state": "firing"}
    ]

    report = analyze(results)

    assert "PROMETHEUS_ALERT" in finding_codes(report)


def test_provider_failure_fallback():
    class FailingProvider:
        def analyze(self, prompt):
            raise ProviderError("Synthetic provider failure")

    results = healthy_results()

    local = analyze(results)

    fallback = analyze(
        results,
        use_ai=True,
        provider=FailingProvider(),
    )

    assert fallback["mode"] == "rule_based_fallback"
    assert fallback["ai_analysis"] is None
    assert fallback["findings"] == local["findings"]
    assert fallback["health_status"] == local["health_status"]
    assert fallback["provider_error"] == "Synthetic provider failure"


def test_missing_api_key_fallback(monkeypatch):
    monkeypatch.delenv("GEMINI_API_KEY", raising=False)

    report = analyze(
        healthy_results(),
        use_ai=True,
    )

    assert report["mode"] == "rule_based_fallback"
    assert report["ai_analysis"] is None