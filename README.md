# AWS Lambda Container Deployment — Hello World Capstone

A production-structured DevOps capstone project demonstrating **Docker containerization for AWS Lambda**, **modular multi-environment Terraform with S3 remote state, native S3 state locking (`use_lockfile`), & workspaces**, **GitHub Actions CI/CD pipelines**, and **CloudWatch + AWS X-Ray observability**.

## Architecture

![Architecture Diagram](docs/architecture.svg)

See [docs/architecture.md](docs/architecture.md) for Mermaid diagrams and detailed design tradeoffs (including REST vs. HTTP API Gateway, PrivateLink X-Ray VPC connectivity, and immutable container promotion).

## Repository Structure

```text
.
├── .github/workflows/
│   ├── terraform.yml              # Terraform fmt, validate, tflint, Trivy, Checkov, PR plan, main apply
│   ├── build-and-push.yml         # Ruff, pytest-cov, SonarQube, Docker build, Trivy image scan, ECR push
│   └── update-lambda.yml          # Lambda container update and HTTP smoke test
├── docs/
│   ├── architecture.md            # Architecture breakdown and design tradeoffs
│   ├── architecture.svg           # System architecture diagram
│   ├── monitoring-and-logging.md  # CloudWatch logs, EMF metrics, alarms, and X-Ray guide
│   └── setup-and-deployment.md    # End-to-end bootstrap, CI/CD, and teardown guide
├── scripts/
│   ├── bootstrap.sh               # One-shot AWS state backend + ECR + initial deploy helper
│   ├── deploy-local.sh            # Local build and Lambda RIE invocation test
│   └── smoke-test.sh              # Live API Gateway verification script
├── services/
│   ├── hello-web/                 # Python 3.12 container serving Hello World webpage (GET /)
│   └── hello-api/                 # Python 3.12 container serving JSON API (/api/hello, /health)
└── terraform/
    ├── bootstrap/                 # S3 remote state bucket (native S3 locking) + OIDC role
    ├── environments/              # dev.tfvars, staging.tfvars, prod.tfvars, backend.hcl.example
    ├── modules/                   # vpc, ecr, iam, lambda, api_gateway, monitoring
    ├── backend.tf
    ├── main.tf
    ├── outputs.tf
    ├── variables.tf
    └── versions.tf
```

## Endpoints

| Route | Method | Microservice | Description |
|---|---|---|---|
| `/` and `/index.html` | `GET` | `hello-web` | Renders the HTML **Hello World** webpage with environment & X-Ray trace info |
| `/api/hello` | `GET` | `hello-api` | Returns JSON `{"message": "Hello World", ...}` |
| `/health` | `GET` | `hello-api` | Returns service health check JSON |

## Quick Start

1. **Test locally with Python & Docker (Lambda RIE)**:
   ```bash
   bash scripts/deploy-local.sh
   ```
2. **Bootstrap AWS & deploy `dev`**:
   ```bash
   bash scripts/bootstrap.sh dev us-east-1 YOUR_GITHUB_ORG/YOUR_REPO
   ```
3. **Full Documentation**:
   - [Setup and Deployment Guide](docs/setup-and-deployment.md)
   - [Architecture Overview](docs/architecture.md)
   - [Monitoring and Logging Overview](docs/monitoring-and-logging.md)
