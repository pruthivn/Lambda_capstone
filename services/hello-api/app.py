"""Hello API microservice - AWS Lambda container handler returning JSON Hello World and health."""

from __future__ import annotations

import json
import os
from datetime import UTC, datetime
from typing import Any

from aws_lambda_powertools import Logger, Metrics, Tracer
from aws_lambda_powertools.metrics import MetricUnit
from aws_lambda_powertools.utilities.typing import LambdaContext

SERVICE_NAME = os.getenv("SERVICE_NAME", "hello-api")
ENVIRONMENT = os.getenv("ENVIRONMENT", "dev")
APP_VERSION = os.getenv("APP_VERSION", "1.0.0")

logger = Logger(service=SERVICE_NAME)
tracer = Tracer(service=SERVICE_NAME)
metrics = Metrics(namespace=os.getenv("POWERTOOLS_METRICS_NAMESPACE", "LambdaCapstone"), service=SERVICE_NAME)

SECURITY_HEADERS: dict[str, str] = {
    "Content-Type": "application/json",
    "X-Content-Type-Options": "nosniff",
    "X-Frame-Options": "DENY",
    "Referrer-Policy": "strict-origin-when-cross-origin",
    "Cache-Control": "no-store",
}


def get_trace_id(event: dict[str, Any]) -> str:
    """Extract the AWS X-Ray trace ID from environment or request headers."""
    env_trace = os.getenv("_X_AMZN_TRACE_ID")
    if env_trace:
        return env_trace
    headers = event.get("headers") or {}
    for key, value in headers.items():
        if key.lower() == "x-amzn-trace-id" and value:
            return str(value)
    return "local-trace"


@tracer.capture_method
def build_hello_payload(request_id: str, trace_id: str) -> dict[str, Any]:
    """Construct the Hello World greeting payload."""
    return {
        "message": "Hello World",
        "service": SERVICE_NAME,
        "environment": ENVIRONMENT,
        "version": APP_VERSION,
        "request_id": request_id,
        "trace_id": trace_id,
        "timestamp": datetime.now(UTC).isoformat(),
    }


def build_json_response(status_code: int, payload: dict[str, Any]) -> dict[str, Any]:
    """Build an API Gateway Lambda proxy JSON response."""
    return {
        "statusCode": status_code,
        "headers": dict(SECURITY_HEADERS),
        "body": json.dumps(payload),
    }


@logger.inject_lambda_context(log_event=False)
@tracer.capture_lambda_handler
@metrics.log_metrics(capture_cold_start_metric=True)
def lambda_handler(event: dict[str, Any], context: LambdaContext) -> dict[str, Any]:
    """AWS Lambda entry point for the Hello API microservice."""
    http_method = (event.get("httpMethod") or "GET").upper()
    path = event.get("path") or "/api/hello"
    request_id = getattr(context, "aws_request_id", "local-request")
    trace_id = get_trace_id(event)

    tracer.put_annotation(key="service", value=SERVICE_NAME)
    tracer.put_annotation(key="environment", value=ENVIRONMENT)
    tracer.put_annotation(key="route", value=path)

    logger.info(
        "Handling API request",
        extra={
            "http_method": http_method,
            "path": path,
            "trace_id": trace_id,
        },
    )

    if http_method == "GET" and path == "/api/hello":
        metrics.add_metric(name="GreetingsServed", unit=MetricUnit.Count, value=1)
        payload = build_hello_payload(request_id=request_id, trace_id=trace_id)
        return build_json_response(200, payload)

    if http_method == "GET" and path == "/health":
        metrics.add_metric(name="HealthChecks", unit=MetricUnit.Count, value=1)
        return build_json_response(
            200,
            {
                "status": "healthy",
                "service": SERVICE_NAME,
                "environment": ENVIRONMENT,
                "version": APP_VERSION,
                "trace_id": trace_id,
                "timestamp": datetime.now(UTC).isoformat(),
            },
        )

    metrics.add_metric(name="ApiNotFound", unit=MetricUnit.Count, value=1)
    logger.warning("API route not found", extra={"http_method": http_method, "path": path})
    return build_json_response(404, {"error": "Not Found", "path": path})
