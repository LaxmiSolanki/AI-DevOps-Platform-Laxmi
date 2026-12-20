
import os
from time import perf_counter

from dotenv import load_dotenv
from flask import Flask, Response, g, jsonify, request
from prometheus_client import (
    CONTENT_TYPE_LATEST,
    Counter,
    Gauge,
    Histogram,
    Info,
    generate_latest,
)

from app.logging_config import configure_logging, log_http_request


load_dotenv()
app = Flask(__name__)

APP_ENV = os.getenv("APP_ENV", "development")
APP_PORT = int(os.getenv("APP_PORT", "5000"))

LOGGER = configure_logging()

HTTP_REQUESTS = Counter(
    "http_requests_total",
    "HTTP requests",
    ["method", "endpoint", "status"],
)

HTTP_DURATION = Histogram(
    "http_request_duration_seconds",
    "HTTP request duration",
    ["method", "endpoint"],
)

HTTP_IN_PROGRESS = Gauge(
    "http_requests_in_progress",
    "HTTP requests currently in progress",
)

PLATFORM_INFO = Info(
    "platform",
    "Application information",
)

PLATFORM_INFO.info({"environment": APP_ENV})


@app.before_request
def start_metrics():
    g.request_started = perf_counter()

    if request.endpoint == "metrics":
        return

    g.metrics_started = g.request_started
    HTTP_IN_PROGRESS.inc()


@app.after_request
def record_metrics(response):
    endpoint = (
        request.url_rule.rule
        if request.url_rule
        else "unmatched"
    )

    method = (
        request.method
        if request.method in {
            "GET",
            "POST",
            "PUT",
            "PATCH",
            "DELETE",
            "HEAD",
            "OPTIONS",
        }
        else "OTHER"
    )

    if hasattr(g, "request_started"):
        duration = perf_counter() - g.request_started

        if hasattr(g, "metrics_started"):
            HTTP_REQUESTS.labels(
                method,
                endpoint,
                str(response.status_code),
            ).inc()

            HTTP_DURATION.labels(
                method,
                endpoint,
            ).observe(duration)

        log_http_request(
            logger=LOGGER,
            environment=APP_ENV,
            method=method,
            endpoint=endpoint,
            status=response.status_code,
            duration_ms=duration * 1000,
        )

    return response


@app.teardown_request
def finish_metrics(error):
    if hasattr(g, "metrics_started"):
        HTTP_IN_PROGRESS.dec()
        g.pop("metrics_started", None)

    g.pop("request_started", None)


@app.route("/")
def home():
    return "AI DevOps Platform is running"


@app.route("/health")
def health():
    return jsonify({
        "status": "healthy",
        "environment": APP_ENV,
    })


@app.route("/metrics")
def metrics():
    return Response(
        generate_latest(),
        content_type=CONTENT_TYPE_LATEST,
    )


if __name__ == "__main__":
    app.run(
        host="0.0.0.0",
        port=APP_PORT,
    )