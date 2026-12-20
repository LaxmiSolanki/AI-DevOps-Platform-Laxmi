
"""Collect bounded Prometheus metrics using the Kubernetes service proxy."""

import json
import re
from urllib.parse import urlencode

from .base import CollectionError, KubectlClient
from ..models import CollectionResult


class PrometheusCollector:
    """Collect application metrics and active Prometheus alerts."""

    def __init__(self, config):
        self.config = config
        self.client = KubectlClient(config)

        self.prefix = (
            f"/api/v1/namespaces/"
            f"{config.monitoring_namespace}/services/"
            f"http:{config.prometheus_service}:"
            f"{config.prometheus_port}/proxy"
        )

    def query(self, expression):
        """Execute a Prometheus instant query."""

        response = self.client.get_json(
            self.prefix
            + "/api/v1/query?"
            + urlencode({"query": expression})
        )

        if (
            response.get("status") != "success"
            or response.get("data", {}).get("resultType")
            != "vector"
        ):
            raise CollectionError(
                "Unexpected Prometheus query response."
            )

        return response["data"]["result"]

    def collect(self):
        """Collect application metrics and alerts."""

        namespace = json.dumps(
            self.config.app_namespace
        )

        pod_pattern = json.dumps(
            re.escape(self.config.deployment) + "-.*"
        )

        resource_selector = (
            f"namespace={namespace},"
            f"pod=~{pod_pattern},"
            'container!="POD"'
        )

        queries = {
            "application_up": (
                'up{job="application"}'
            ),

            "request_rate": (
                'sum(rate(http_requests_total'
                '{job="application"}[5m]))'
            ),

            "http_5xx_rate": (
                'sum(rate(http_requests_total'
                '{job="application",status=~"5.."}[5m]))'
            ),

            "latency_p95_seconds": (
                "histogram_quantile(0.95,"
                "sum by (le)(rate("
                "http_request_duration_seconds_bucket"
                '{job="application"}[5m])))'
            ),

            "cpu_cores": (
                "sum(rate("
                "container_cpu_usage_seconds_total"
                f"{{{resource_selector}}}[5m]))"
            ),

            "memory_bytes": (
                "sum(container_memory_working_set_bytes"
                f"{{{resource_selector}}})"
            ),
        }

        data = {}
        errors = {}

        for name, expression in queries.items():
            try:
                data[name] = self.query(expression)

            except (
                CollectionError,
                KeyError,
                TypeError,
                ValueError,
            ) as exc:
                errors[name] = str(exc)

        try:
            response = self.client.get_json(
                self.prefix + "/api/v1/alerts"
            )

            if response.get("status") != "success":
                raise CollectionError(
                    "Prometheus alerts request failed."
                )

            data["alerts"] = response["data"]["alerts"]

        except (
            CollectionError,
            KeyError,
            TypeError,
            ValueError,
        ) as exc:
            errors["alerts"] = str(exc)

        data["collection_errors"] = errors

        return CollectionResult(
            source="prometheus",
            success=not errors,
            data=data,
            error=(
                "One or more requests failed."
                if errors
                else None
            ),
        )