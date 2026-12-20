"""Shared read-only Kubernetes API access."""

import json
import subprocess


class CollectionError(RuntimeError):
    """Raised when monitoring data cannot be collected."""


class KubectlClient:
    def __init__(self, config):
        self.config = config

    def get_raw(self, path):
        if not path.startswith("/api/") and not path.startswith("/apis/"):
            raise CollectionError("Unsupported API path.")

        command = [
            "kubectl",
            "--context",
            self.config.context,
            "--request-timeout",
            f"{self.config.timeout_seconds}s",
            "get",
            "--raw",
            path,
        ]

        try:
            result = subprocess.run(
                command,
                capture_output=True,
                text=True,
                encoding="utf-8",
                errors="replace",
                timeout=self.config.timeout_seconds + 5,
                check=False,
            )

        except FileNotFoundError as exc:
            raise CollectionError(
                "kubectl executable not found."
            ) from exc

        except subprocess.TimeoutExpired as exc:
            raise CollectionError(
                "Kubernetes request timed out."
            ) from exc

        if result.returncode != 0:
            raise CollectionError(
                "Kubernetes API request failed "
                f"(exit code {result.returncode})."
            )

        return result.stdout.strip()

    def get_json(self, path):
        raw = self.get_raw(path)

        try:
            return json.loads(raw)

        except json.JSONDecodeError as exc:
            raise CollectionError(
                "API returned invalid JSON."
            ) from exc