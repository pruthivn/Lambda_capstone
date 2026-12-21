"""Unit tests for the Hello API microservice."""

from __future__ import annotations

import importlib.util
import json
import os
import unittest
from pathlib import Path
from types import SimpleNamespace

os.environ["POWERTOOLS_TRACE_DISABLED"] = "1"
os.environ["POWERTOOLS_DEV"] = "false"
os.environ["ENVIRONMENT"] = "test"
os.environ["SERVICE_NAME"] = "hello-api"

APP_PATH = Path(__file__).resolve().parents[1] / "app.py"
SPEC = importlib.util.spec_from_file_location("hello_api_app", APP_PATH)
assert SPEC is not None and SPEC.loader is not None
app = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(app)


def make_context(request_id: str = "req-api-456") -> SimpleNamespace:
    """Create a minimal mock LambdaContext object for handler tests."""
    return SimpleNamespace(
        function_name="hello-api",
        memory_limit_in_mb=256,
        invoked_function_arn="arn:aws:lambda:us-east-1:123456789012:function:hello-api",
        aws_request_id=request_id,
    )


class TestHelloApiHandler(unittest.TestCase):
    """Test cases for Hello API Lambda proxy responses."""

    def test_api_hello_returns_hello_world_json(self) -> None:
        """GET /api/hello returns 200 JSON with Hello World message."""
        event = {
            "httpMethod": "GET",
            "path": "/api/hello",
            "headers": {"X-Amzn-Trace-Id": "Root=1-675f0000-111122223333444455556666"},
        }
        response = app.lambda_handler(event, make_context())

        self.assertEqual(response["statusCode"], 200)
        self.assertEqual(response["headers"]["Content-Type"], "application/json")
        self.assertEqual(response["headers"]["X-Content-Type-Options"], "nosniff")
        body = json.loads(response["body"])
        self.assertEqual(body["message"], "Hello World")
        self.assertEqual(body["service"], "hello-api")
        self.assertEqual(body["request_id"], "req-api-456")
        self.assertEqual(body["trace_id"], "Root=1-675f0000-111122223333444455556666")
        self.assertIn("timestamp", body)

    def test_health_returns_healthy(self) -> None:
        """GET /health returns 200 JSON health check payload."""
        event = {"httpMethod": "GET", "path": "/health"}
        response = app.lambda_handler(event, make_context())

        self.assertEqual(response["statusCode"], 200)
        body = json.loads(response["body"])
        self.assertEqual(body["status"], "healthy")
        self.assertEqual(body["service"], "hello-api")

    def test_unknown_route_returns_404(self) -> None:
        """Unsupported API routes return HTTP 404."""
        event = {"httpMethod": "POST", "path": "/api/unknown"}
        response = app.lambda_handler(event, make_context())

        self.assertEqual(response["statusCode"], 404)
        body = json.loads(response["body"])
        self.assertEqual(body["error"], "Not Found")
        self.assertEqual(body["path"], "/api/unknown")


if __name__ == "__main__":
    unittest.main()
