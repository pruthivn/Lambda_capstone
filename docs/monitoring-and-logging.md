# Monitoring, Logging, and Distributed Tracing Overview

This solution implements full-stack serverless observability across **Amazon CloudWatch Logs**, **Amazon CloudWatch Metrics & Alarms**, **Amazon SNS**, and **AWS X-Ray**.

---

## 1. Structured CloudWatch Logging

### Lambda Application Logs
Both `hello-web` and `hello-api` use **Powertools for AWS Lambda (Python)** `Logger`:
- Emits single-line structured JSON logs directly to CloudWatch Log Groups:
  - `/aws/lambda/<project>-<env>-hello-web`
  - `/aws/lambda/<project>-<env>-hello-api`
- Automatically attaches `function_name`, `function_request_id`, `cold_start`, `service`, `level`, and `xray_trace_id` to every log record for instant trace-log correlation.
- Explicit log retention is enforced via Terraform (`14` days in `dev`, `30` days in `staging`, `90` days in `prod`).

### API Gateway Access & Execution Logs
- **Access Logs** are delivered in structured JSON to `/aws/apigateway/<project>-<env>` with `requestId`, `ip`, `httpMethod`, `resourcePath`, `status`, `integrationLatency`, `responseLatency`, and `xrayTraceId`.
- **Execution Logging** (`INFO` in `dev`/`staging`, `ERROR` in `prod`) records stage errors without logging raw payload bodies (`data_trace_enabled = false`).

### VPC Flow Logs
- Enabled across the environment VPC and stored in `/aws/vpc/<project>-<env>-flow-logs` with explicit retention to audit PrivateLink X-Ray and subnet traffic.

---

## 2. CloudWatch Metrics & Dashboard

### Built-In & Custom EMF Metrics
- **Standard Metrics**: `AWS/Lambda` (`Invocations`, `Errors`, `Throttles`, `Duration`, `ConcurrentExecutions`) and `AWS/ApiGateway` (`Count`, `4XXError`, `5XXError`, `Latency`).
- **Custom Business Metrics (EMF)**: Powertools `Metrics` emits Embedded Metric Format payloads under namespace `<project>/<env>` with zero synchronous network latency overhead:
  - `ColdStart` (automatically captured)
  - `WebPageViews`, `WebNotFound` (`hello-web`)
  - `GreetingsServed`, `HealthChecks`, `ApiNotFound` (`hello-api`)

### CloudWatch Dashboard
Provisioned as `<project>-<env>-observability`, displaying:
1. Lambda Invocations per service
2. Lambda Errors & Throttles per service
3. Lambda Duration Percentiles (`p50`, `p90`, `p99`)
4. API Gateway Request Volume, `4XXError`, `5XXError`, and `p99` Latency
5. CloudWatch Logs Insights query table correlating recent logs and X-Ray trace IDs

---

## 3. CloudWatch Alarms & SNS Alerting

| Alarm | Metric / Expression | Threshold | Evaluation | Missing Data |
|---|---|---|---|---|
| `<fn>-error-rate` | `IF(invocations > 0, errors * 100 / invocations, 0)` | `> 5%` (`3%` staging, `1%` prod) | 2 of 3 × 60s | `notBreaching` |
| `<fn>-duration-p99` | `Duration` (`p99` extended statistic) | `> 8000 ms` (`7000` staging, `10000` prod) | 2 of 3 × 60s | `notBreaching` |
| `<fn>-throttles` | `Throttles` (`Sum`) | `> 0` | 1 of 3 × 60s | `notBreaching` |
| `<prefix>-apigw-5xx` | `5XXError` (`Sum`) | `> 0` | 2 of 3 × 60s | `notBreaching` |
| `<prefix>-service-health` | Composite `OR` across all alarms above | `ALARM` | Real-time | N/A |

- Latency alarms specifically monitor **P99** rather than `Average` to avoid hiding tail-latency degradation.
- Error alarms evaluate **error percentage** via CloudWatch Metric Math rather than raw error counts.
- All alarms publish state transitions (`ALARM` and `OK`) to the encrypted SNS topic `<project>-<env>-alerts` (supporting optional email subscription via `alert_email`).

---

## 4. Distributed Tracing with AWS X-Ray

1. **API Gateway Stage Tracing**: `xray_tracing_enabled = true` initializes trace context (`X-Amzn-Trace-Id`) at the API Gateway ingress edge.
2. **VPC PrivateLink Connectivity**: Because both Lambda functions run inside private VPC subnets, an Interface VPC Endpoint (`com.amazonaws.<region>.xray`) routes X-Ray daemon traffic securely over the AWS backbone without requiring a NAT Gateway.
3. **Lambda Active Tracing & Powertools Tracer**:
   - `tracing_config { mode = "Active" }` captures Lambda cold-start initialization, handler execution, and runtime overhead.
   - `@tracer.capture_lambda_handler` and `@tracer.capture_method` record subsegments (e.g., `render_hello_page`, `build_hello_payload`) and searchable **X-Ray annotations** (`service`, `environment`, `route`).
   - Both the Hello World webpage and `/api/hello` JSON response display the active `X-Ray Trace ID` for immediate end-to-end verification.

---

## 5. Useful CloudWatch Logs Insights Queries

### Find Cold Starts & Duration Trends
```sql
fields @timestamp, service, cold_start, xray_trace_id
| filter cold_start = 1
| sort @timestamp desc
| limit 25
```

### Trace Errors by X-Ray Trace ID
```sql
fields @timestamp, service, level, message, xray_trace_id, path
| filter level = "ERROR" or level = "WARNING"
| sort @timestamp desc
| limit 50
```
