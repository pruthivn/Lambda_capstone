"""Unit tests for the Hello Web microservice."""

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
os.environ["SERVICE_NAME"] = "hello-web"

APP_PATH = Path(__file__).resolve().parents[1] / "app.py"
SPEC = importlib.util.spec_from_file_location("hello_web_app", APP_PATH)
assert SPEC is not None and SPEC.loader is not None
app = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(app)


def make_context(request_id: str = "req-web-123") -> SimpleNamespace:
    """Create a minimal mock LambdaContext object for handler tests."""
    return SimpleNamespace(
        function_name="hello-web",
        memory_limit_in_mb=256,
        invoked_function_arn="arn:aws:lambda:us-east-1:123456789012:function:hello-web",
        aws_request_id=request_id,
    )


class TestHelloWebHandler(unittest.TestCase):
    """Test cases for Hello Web Lambda proxy responses."""

    def test_root_returns_hello_world_html(self) -> None:
        """GET / returns 200 HTML containing Hello World and security headers."""
        event = {
            "httpMethod": "GET",
            "path": "/",
            "headers": {"X-Amzn-Trace-Id": "Root=1-675f0000-abcdef0123456789abcdef01"},
            "requestContext": {"stage": "dev"},
        }
        response = app.lambda_handler(event, make_context())

        self.assertEqual(response["statusCode"], 200)
        self.assertEqual(response["headers"]["Content-Type"], "text/html; charset=utf-8")
        self.assertEqual(response["headers"]["X-Content-Type-Options"], "nosniff")
        self.assertEqual(response["headers"]["X-Frame-Options"], "DENY")
        self.assertIn("<h1>Hello World</h1>", response["body"])
        self.assertIn("Root=1-675f0000-abcdef0123456789abcdef01", response["body"])
        self.assertIn("req-web-123", response["body"])

    def test_index_html_returns_200(self) -> None:
        """GET /index.html also serves the Hello World webpage."""
        event = {"httpMethod": "GET", "path": "/index.html", "requestContext": {"stage": "prod"}}
        response = app.lambda_handler(event, make_context())

        self.assertEqual(response["statusCode"], 200)
        self.assertIn("Hello World", response["body"])
        self.assertIn("Stage: prod", response["body"])

    def test_web_health_returns_json(self) -> None:
        """GET /web/health returns 200 JSON health status."""
        event = {"httpMethod": "GET", "path": "/web/health"}
        response = app.lambda_handler(event, make_context())

        self.assertEqual(response["statusCode"], 200)
        self.assertEqual(response["headers"]["Content-Type"], "application/json")
        body = json.loads(response["body"])
        self.assertEqual(body["status"], "healthy")
        self.assertEqual(body["service"], "hello-web")

    def test_unknown_route_returns_404(self) -> None:
        """Unsupported routes return HTTP 404 JSON."""
        event = {"httpMethod": "GET", "path": "/missing"}
        response = app.lambda_handler(event, make_context())

        self.assertEqual(response["statusCode"], 404)
        body = json.loads(response["body"])
        self.assertEqual(body["error"], "Not Found")
        self.assertEqual(body["path"], "/missing")

    def test_html_escapes_trace_id_against_xss(self) -> None:
        """Untrusted trace header content is HTML-escaped in rendered output."""
        event = {
            "httpMethod": "GET",
            "path": "/",
            "headers": {"X-Amzn-Trace-Id": "<script>alert(1)</script>"},
        }
        response = app.lambda_handler(event, make_context())

        self.assertEqual(response["statusCode"], 200)
        self.assertNotIn("<script>alert(1)</script>", response["body"])
        self.assertIn("&lt;script&gt;alert(1)&lt;/script&gt;", response["body"])


if __name__ == "__main__":
    unittest.main()
