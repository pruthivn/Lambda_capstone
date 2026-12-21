# Architecture Overview

This project deploys two containerized Python 3.12 microservices (`hello-web` and `hello-api`) on **AWS Lambda** behind **Amazon API Gateway**, provisioned with modular **Terraform** across isolated environments (`dev`, `staging`, `prod`) and automated via **GitHub Actions**.

## System Architecture Diagram

![AWS Lambda Container Deployment Architecture](architecture.svg)

```mermaid
flowchart LR
    Client["Client / Browser"] -->|HTTPS| APIGW["Amazon API Gateway\n(REST API · Regional · X-Ray)"]

    subgraph VPC["Amazon VPC (2 AZs)"]
        subgraph Pub["Public Subnets (AZ-a, AZ-b)"]
            IGW["Internet Gateway\n(+ Optional NAT GW)"]
        end
        subgraph Priv["Private Subnets (AZ-a, AZ-b)"]
            Web["Lambda: hello-web\n(Python 3.12 Container)"]
            Api["Lambda: hello-api\n(Python 3.12 Container)"]
            VPCE["PrivateLink Interface Endpoint\ncom.amazonaws.&lt;region&gt;.xray"]
        end
    end

    APIGW -->|"GET /, /index.html"| Web
    APIGW -->|"GET /api/hello, /health"| Api
    ECR["Amazon ECR\n(hello-web & hello-api)"] -.->|"Image Pull"| Web
    ECR -.->|"Image Pull"| Api
    Web -->|443| VPCE
    Api -->|443| VPCE
    VPCE --> XRay["AWS X-Ray\nDistributed Traces"]
    Web --> CW["Amazon CloudWatch\nLogs, EMF Metrics, Alarms, Dashboard"]
    Api --> CW
    APIGW --> CW
    CW --> SNS["Amazon SNS Alerts"]
```

## CI/CD & State Management Flow

```mermaid
flowchart TB
    PR["Pull Request to main"] --> TFCheck["terraform.yml\nfmt + validate + tflint + Trivy + plan (PR comment)"]
    Merge["Merge to main"] --> TFApply["terraform.yml\napply via S3 + Native S3 Lock (workspace: dev)"]
    AppChange["App Code Change (services/**)"] --> AppCI["build-and-push.yml\nruff + pytest -> Docker Build -> Trivy Image Scan -> ECR Push"]
    AppCI --> Deploy["update-lambda.yml\nupdate-function-code -> wait -> API Gateway smoke test"]
    Manual["Manual Promotion (workflow_dispatch)"] --> Deploy
```

## Key Architectural Decisions & Security Considerations

1. **API Gateway REST API vs. HTTP API**:
   - While API Gateway **HTTP API** is ~70% lower in per-request cost and has lower baseline latency for simple HTTP proxies, **REST API** was selected here because native API Gateway **X-Ray stage tracing** and **execution logging** are exclusive to REST APIs, enabling true end-to-end distributed traces from the API edge into both Lambda containers alongside method-level throttling.
2. **Micro-Lambda Container Pattern**:
   - `hello-web` (`GET /`, `GET /index.html`) and `hello-api` (`GET /api/hello`, `GET /health`) run as independent container images built on `public.ecr.aws/lambda/python:3.12` using multi-stage Docker builds.
   - Each function has its own least-privilege IAM execution role scoped strictly to its own CloudWatch Log Group ARN (`logs:CreateLogStream`, `logs:PutLogEvents`), X-Ray write permissions, and VPC ENI management.
3. **VPC Isolation + PrivateLink without Mandatory NAT Gateway Cost**:
   - Each environment provisions a non-overlapping VPC across 2 Availability Zones (`10.0.0.0/16` in `dev`, `10.1.0.0/16` in `staging`, `10.2.0.0/16` in `prod`) with 2 public subnets, 2 private subnets, and VPC Flow Logs.
   - Lambda functions run inside the private subnets with no public ingress and restricted HTTPS-only egress to the VPC CIDR.
   - Instead of requiring an always-on NAT Gateway (`enable_nat_gateway = false` by default to minimize cost), an **AWS PrivateLink Interface VPC Endpoint for X-Ray** (`com.amazonaws.<region>.xray`) keeps trace traffic inside the AWS backbone.
4. **Terraform Workspace & Remote State Isolation**:
   - `terraform/bootstrap` creates a versioned, encrypted, TLS-enforced S3 bucket (`aws:SecureTransport`) for remote state storage and locking.
   - `terraform/` uses `use_lockfile = true` (Terraform `>= 1.11.0` native S3 `.tflock` locking — no DynamoDB lock table required) and `workspace_key_prefix = "workspaces"` with `dev`, `staging`, and `prod` workspaces paired with `environments/<env>.tfvars`.
5. **Immutable Container Deployments with `ignore_changes`**:
   - Terraform provisions Lambda functions using an initial `:bootstrap` tag and ignores subsequent `image_uri` drift (`lifecycle { ignore_changes = [image_uri] }`), allowing `update-lambda.yml` to roll out immutable `sha-<commit>` tags independently without Terraform rolling back live application deployments.
