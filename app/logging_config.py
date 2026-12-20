
import json
import logging
import sys
from datetime import datetime, timezone


LOGGER_NAME = "ai_devops_platform"


def configure_logging():
    logger = logging.getLogger(LOGGER_NAME)
    logger.setLevel(logging.INFO)
    logger.propagate = False

    if not logger.handlers:
        handler = logging.StreamHandler(sys.stdout)
        handler.setFormatter(logging.Formatter("%(message)s"))
        logger.addHandler(handler)

    # Avoid duplicate, unstructured Werkzeug access logs.
    logging.getLogger("werkzeug").setLevel(logging.WARNING)

    return logger


def log_http_request(
    logger,
    environment,
    method,
    endpoint,
    status,
    duration_ms,
):
    if endpoint in {"/health", "/metrics"} and 200 <= status < 300:
        return

    if status >= 500:
        level = logging.ERROR
    elif status >= 400:
        level = logging.WARNING
    else:
        level = logging.INFO

    record = {
        "timestamp": datetime.now(timezone.utc)
        .isoformat(timespec="milliseconds")
        .replace("+00:00", "Z"),
        "level": logging.getLevelName(level),
        "service": "ai-devops-platform",
        "environment": environment,
        "event": "http_request",
        "method": method,
        "endpoint": endpoint,
        "status": status,
        "duration_ms": round(duration_ms, 3),
    }

    logger.log(
        level,
        json.dumps(record, separators=(",", ":")),
    )