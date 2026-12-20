"""Runtime configuration for the AI analysis engine."""

import os
from dataclasses import dataclass


@dataclass(frozen=True)
class AnalysisConfig:
    context: str = "docker-desktop"
    app_namespace: str = "ai-devops"
    monitoring_namespace: str = "monitoring"
    deployment: str = "ai-devops-platform"
    prometheus_service: str = "prometheus"
    loki_service: str = "loki"
    prometheus_port: int = 9090
    loki_port: int = 3100
    timeout_seconds: int = 30
    lookback_minutes: int = 15
    log_limit: int = 100

    def __post_init__(self):
        if not 1 <= self.timeout_seconds <= 120:
            raise ValueError("Invalid timeout.")

        if not 1 <= self.lookback_minutes <= 1440:
            raise ValueError("Invalid lookback period.")

        if not 1 <= self.log_limit <= 1000:
            raise ValueError("Invalid log limit.")

        for port in (
            self.prometheus_port,
            self.loki_port,
        ):
            if not 1 <= port <= 65535:
                raise ValueError("Invalid service port.")

    @classmethod
    def from_env(cls):
        return cls(
            context=os.getenv(
                "AI_KUBE_CONTEXT", "docker-desktop"
            ),
            app_namespace=os.getenv(
                "AI_APP_NAMESPACE", "ai-devops"
            ),
            monitoring_namespace=os.getenv(
                "AI_MONITORING_NAMESPACE", "monitoring"
            ),
            deployment=os.getenv(
                "AI_DEPLOYMENT", "ai-devops-platform"
            ),
            prometheus_service=os.getenv(
                "AI_PROMETHEUS_SERVICE", "prometheus"
            ),
            loki_service=os.getenv(
                "AI_LOKI_SERVICE", "loki"
            ),
            prometheus_port=int(
                os.getenv("AI_PROMETHEUS_PORT", "9090")
            ),
            loki_port=int(
                os.getenv("AI_LOKI_PORT", "3100")
            ),
            timeout_seconds=int(
                os.getenv("AI_TIMEOUT_SECONDS", "30")
            ),
            lookback_minutes=int(
                os.getenv("AI_LOOKBACK_MINUTES", "15")
            ),
            log_limit=int(
                os.getenv("AI_LOG_LIMIT", "100")
            ),
        )