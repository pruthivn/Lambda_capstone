"""Hello Web microservice - AWS Lambda container handler serving the Hello World webpage."""

from __future__ import annotations

import html
import json
import os
from datetime import UTC, datetime
from typing import Any

from aws_lambda_powertools import Logger, Metrics, Tracer
from aws_lambda_powertools.metrics import MetricUnit
from aws_lambda_powertools.utilities.typing import LambdaContext

SERVICE_NAME = os.getenv("SERVICE_NAME", "hello-web")
ENVIRONMENT = os.getenv("ENVIRONMENT", "dev")

logger = Logger(service=SERVICE_NAME)
tracer = Tracer(service=SERVICE_NAME)
metrics = Metrics(namespace=os.getenv("POWERTOOLS_METRICS_NAMESPACE", "LambdaCapstone"), service=SERVICE_NAME)

SECURITY_HEADERS: dict[str, str] = {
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
def render_hello_page(
    environment: str,
    request_id: str,
    trace_id: str,
    stage: str,
) -> str:
    """Render the Hello World HTML5 webpage with environment and trace metadata."""
    safe_env = html.escape(environment)
    safe_req_id = html.escape(request_id)
    safe_trace_id = html.escape(trace_id)
    safe_stage = html.escape(stage)
    timestamp = datetime.now(UTC).strftime("%Y-%m-%d %H:%M:%S UTC")

    return f"""<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>Hello World - AWS Lambda Container Deployment</title>
  <style>
    :root {{
      --bg: #0f172a;
      --card: #1e293b;
      --border: #334155;
      --text: #f8fafc;
      --muted: #94a3b8;
      --accent: #38bdf8;
      --accent-hover: #0ea5e9;
      --badge: #065f46;
      --badge-text: #6ee7b7;
    }}
    * {{ box-sizing: border-box; }}
    body {{
      margin: 0;
      font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
      background: radial-gradient(circle at top, #1e293b 0%, var(--bg) 65%);
      color: var(--text);
      min-height: 100vh;
      display: flex;
      align-items: center;
      justify-content: center;
      padding: 24px;
    }}
    .card {{
      width: 100%;
      max-width: 680px;
      background: var(--card);
      border: 1px solid var(--border);
      border-radius: 16px;
      padding: 36px;
      box-shadow: 0 20px 50px rgba(0, 0, 0, 0.45);
    }}
    .header {{
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 12px;
      flex-wrap: wrap;
      margin-bottom: 16px;
    }}
    .badge {{
      display: inline-block;
      background: var(--badge);
      color: var(--badge-text);
      font-size: 0.78rem;
      font-weight: 700;
      text-transform: uppercase;
      letter-spacing: 0.06em;
      padding: 5px 12px;
      border-radius: 999px;
    }}
    h1 {{
      margin: 0 0 12px;
      font-size: 2.5rem;
      line-height: 1.15;
      color: var(--text);
    }}
    p.subtitle {{
      margin: 0 0 24px;
      color: var(--muted);
      font-size: 1.05rem;
      line-height: 1.5;
    }}
    .meta {{
      display: grid;
      grid-template-columns: repeat(auto-fit, minmax(220px, 1fr));
      gap: 12px;
      margin-bottom: 24px;
    }}
    .meta-item {{
      background: rgba(15, 23, 42, 0.65);
      border: 1px solid var(--border);
      border-radius: 10px;
      padding: 12px 14px;
    }}
    .meta-label {{
      font-size: 0.75rem;
      text-transform: uppercase;
      letter-spacing: 0.05em;
      color: var(--muted);
      margin-bottom: 4px;
    }}
    .meta-value {{
      font-family: ui-monospace, SFMono-Regular, Menlo, Monaco, Consolas, monospace;
      font-size: 0.85rem;
      word-break: break-all;
    }}
    .actions {{
      display: flex;
      gap: 12px;
      flex-wrap: wrap;
      align-items: center;
    }}
    button {{
      background: var(--accent);
      color: #0f172a;
      border: none;
      border-radius: 10px;
      padding: 11px 18px;
      font-size: 0.95rem;
      font-weight: 700;
      cursor: pointer;
      transition: background 0.15s ease;
    }}
    button:hover {{ background: var(--accent-hover); }}
    pre {{
      margin: 18px 0 0;
      background: #020617;
      border: 1px solid var(--border);
      border-radius: 10px;
      padding: 14px;
      overflow-x: auto;
      font-size: 0.85rem;
      color: #e2e8f0;
      display: none;
    }}
  </style>
</head>
<body>
  <main class="card">
    <div class="header">
      <span class="badge">Environment: {safe_env}</span>
      <span class="meta-label">Stage: {safe_stage}</span>
    </div>
    <h1>Hello World</h1>
    <p class="subtitle">
      Served by a containerized Python 3.12 microservice running on AWS Lambda and Amazon API Gateway.
    </p>
    <section class="meta" aria-label="Request metadata">
      <div class="meta-item">
        <div class="meta-label">Service</div>
        <div class="meta-value">{html.escape(SERVICE_NAME)}</div>
      </div>
      <div class="meta-item">
        <div class="meta-label">Lambda Request ID</div>
        <div class="meta-value">{safe_req_id}</div>
      </div>
      <div class="meta-item">
        <div class="meta-label">X-Ray Trace ID</div>
        <div class="meta-value">{safe_trace_id}</div>
      </div>
      <div class="meta-item">
        <div class="meta-label">Rendered At</div>
        <div class="meta-value">{timestamp}</div>
      </div>
    </section>
    <div class="actions">
      <button type="button" id="call-api-btn" onclick="callHelloApi()">Call Backend API (/api/hello)</button>
      <button type="button" id="call-health-btn" onclick="callHealth()">Check Health (/health)</button>
    </div>
    <pre id="api-output" aria-live="polite"></pre>
  </main>
  <script>
    function buildStageUrl(suffix) {{
      const base = window.location.pathname.replace(/\\/(index\\.html)?$/, "");
      return `${{base}}${{suffix}}`;
    }}
    async function callEndpoint(suffix) {{
      const out = document.getElementById("api-output");
      out.style.display = "block";
      out.textContent = "Loading...";
      try {{
        const res = await fetch(buildStageUrl(suffix));
        const text = await res.text();
        try {{
          out.textContent = JSON.stringify(JSON.parse(text), null, 2);
        }} catch {{
          out.textContent = text;
        }}
      }} catch (err) {{
        out.textContent = `Request failed: ${{err}}`;
      }}
    }}
    function callHelloApi() {{ callEndpoint("/api/hello"); }}
    function callHealth() {{ callEndpoint("/health"); }}
  </script>
</body>
</html>
"""


def build_response(status_code: int, body: str, content_type: str) -> dict[str, Any]:
    """Build an API Gateway Lambda proxy response with standard security headers."""
    headers = {
        "Content-Type": content_type,
        **SECURITY_HEADERS,
    }
    return {
        "statusCode": status_code,
        "headers": headers,
        "body": body,
    }


@logger.inject_lambda_context(log_event=False)
@tracer.capture_lambda_handler
@metrics.log_metrics(capture_cold_start_metric=True)
def lambda_handler(event: dict[str, Any], context: LambdaContext) -> dict[str, Any]:
    """AWS Lambda entry point for the Hello Web microservice."""
    http_method = (event.get("httpMethod") or "GET").upper()
    path = event.get("path") or "/"
    request_id = getattr(context, "aws_request_id", "local-request")
    stage = (event.get("requestContext") or {}).get("stage", ENVIRONMENT)
    trace_id = get_trace_id(event)

    tracer.put_annotation(key="service", value=SERVICE_NAME)
    tracer.put_annotation(key="environment", value=ENVIRONMENT)
    tracer.put_annotation(key="route", value=path)

    logger.info(
        "Handling web request",
        extra={
            "http_method": http_method,
            "path": path,
            "stage": stage,
            "trace_id": trace_id,
        },
    )

    if http_method == "GET" and path in ("/", "/index.html"):
        metrics.add_metric(name="WebPageViews", unit=MetricUnit.Count, value=1)
        body = render_hello_page(
            environment=ENVIRONMENT,
            request_id=request_id,
            trace_id=trace_id,
            stage=stage,
        )
        return build_response(200, body, "text/html; charset=utf-8")

    if http_method == "GET" and path == "/web/health":
        metrics.add_metric(name="WebHealthChecks", unit=MetricUnit.Count, value=1)
        payload = json.dumps(
            {
                "status": "healthy",
                "service": SERVICE_NAME,
                "environment": ENVIRONMENT,
                "trace_id": trace_id,
            }
        )
        return build_response(200, payload, "application/json")

    metrics.add_metric(name="WebNotFound", unit=MetricUnit.Count, value=1)
    logger.warning("Route not found", extra={"http_method": http_method, "path": path})
    return build_response(
        404,
        json.dumps({"error": "Not Found", "path": path}),
        "application/json",
    )
