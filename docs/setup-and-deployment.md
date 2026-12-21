# Setup and Deployment Instructions

## Prerequisites

- **AWS Account** and **AWS CLI v2** configured (`aws sts get-caller-identity`)
- **Terraform >= 1.11.0** (required for native S3 `.tflock` state locking via `use_lockfile = true`)
- **Docker** (for local RIE testing and initial `:bootstrap` image push)
- **Python 3.12+** (for running local unit tests)
- **GitHub Repository** (for CI/CD pipelines)

---

## Step 1: Local Testing (Optional, Before AWS Deploy)

### 1.1 Run Python Unit Tests

```bash
python -m venv .venv
source .venv/bin/activate   # Windows PowerShell: .venv\Scripts\Activate.ps1
pip install -r services/hello-web/requirements.txt pytest ruff
ruff check services/
pytest -v services/hello-web/tests services/hello-api/tests
```

### 1.2 Run Containers Locally with AWS Lambda RIE

The official `public.ecr.aws/lambda/python:3.12` image embeds the AWS Lambda Runtime Interface Emulator (RIE):

```bash
bash scripts/deploy-local.sh
```

This builds both container images, launches `hello-web` on port `9001` and `hello-api` on port `9002`, and invokes both handlers locally.

---

## Step 2: Bootstrap Terraform State & GitHub OIDC

Because Terraform cannot store its own state backend inside resources that do not exist yet, first apply `terraform/bootstrap/` once per AWS account/region (S3 handles both remote state storage and native state locking via `use_lockfile = true`):

```bash
cd terraform/bootstrap
terraform init
terraform apply \
  -var="aws_region=us-east-1" \
  -var="project_name=lambda-capstone" \
  -var="github_repository=YOUR_GITHUB_ORG/YOUR_REPO_NAME"
# If token.actions.githubusercontent.com already exists in your AWS account, also pass:
# -var="create_github_oidc_provider=false"
```

Record the outputs:

- `state_bucket_name` -> e.g. `lambda-capstone-tfstate-123456789012-us-east-1`
- `github_actions_role_arn` -> IAM Role ARN for GitHub Actions OIDC

> **Shortcut:** You can run the automated bootstrap script instead of manual steps 2 and 3:
> ```bash
> bash scripts/bootstrap.sh dev us-east-1 YOUR_GITHUB_ORG/YOUR_REPO_NAME
> ```

---

## Step 3: Deploy the Infrastructure & Initial Container Images

AWS Lambda `CreateFunction` validates that the container image URI exists in ECR at creation time. Perform the initial two-step apply per environment (`dev`, `staging`, `prod`):

1. Create `terraform/environments/backend.hcl` from the example:
   ```bash
   cp terraform/environments/backend.hcl.example terraform/environments/backend.hcl
   # Edit bucket and region to match Step 2 outputs (use_lockfile = true is already enabled)
   ```

2. Initialize Terraform and select/create the environment workspace:
   ```bash
   cd terraform
   terraform init -backend-config=environments/backend.hcl
   terraform workspace select -or-create=true dev
   ```

3. Provision ECR repositories first:
   ```bash
   terraform apply -target=module.ecr -var-file=environments/dev.tfvars
   ```

4. Build and push the `:bootstrap` container images to ECR:
   ```bash
   ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
   REGION=us-east-1
   REGISTRY="${ACCOUNT_ID}.dkr.ecr.${REGION}.amazonaws.com"

   aws ecr get-login-password --region "$REGION" | docker login --username AWS --password-stdin "$REGISTRY"

   docker build -t "${REGISTRY}/lambda-capstone-dev-hello-web:bootstrap" ../services/hello-web
   docker push "${REGISTRY}/lambda-capstone-dev-hello-web:bootstrap"

   docker build -t "${REGISTRY}/lambda-capstone-dev-hello-api:bootstrap" ../services/hello-api
   docker push "${REGISTRY}/lambda-capstone-dev-hello-api:bootstrap"
   ```

5. Apply the full infrastructure stack:
   ```bash
   terraform apply -var-file=environments/dev.tfvars
   ```

6. Verify the live deployment:
   ```bash
   API_URL=$(terraform output -raw api_gateway_url)
   bash ../scripts/smoke-test.sh "$API_URL"
   ```
   Open `$API_URL/` in your browser to view the **Hello World** webpage!

Repeat Steps 3.2–3.5 for `staging` and `prod` workspaces (`environments/staging.tfvars`, `environments/prod.tfvars`).

---

## Step 4: Configure GitHub Actions CI/CD

In your GitHub repository settings (**Settings -> Secrets and variables -> Actions**):

### Repository Secrets
| Secret Name | Value | Required |
|---|---|---|
| `AWS_ROLE_ARN` | `github_actions_role_arn` output from `terraform/bootstrap` | Yes |
| `TF_STATE_BUCKET` | `state_bucket_name` output from `terraform/bootstrap` | Yes |
| `SONAR_TOKEN` | Token from SonarQube Server or SonarQube Cloud | Optional (enables SonarQube scan) |
| `SONAR_HOST_URL` | Self-hosted SonarQube URL (omit for `https://sonarcloud.io`) | Optional (SonarQube Server only) |

### Repository Variables (Optional)
| Variable Name | Default |
|---|---|
| `AWS_REGION` | `us-east-1` (set `ap-south-2` if deploying there) |
| `PROJECT_NAME` | `lambda-capstone` |
| `TF_WORKSPACE` | `dev` |
| `SONAR_ORGANIZATION` | *(empty; set if using SonarQube Cloud)* |

### Workflow Behavior (`main`-only Branch Flow)
All workflows run directly on the `main` branch without requiring GitHub Environments configuration:
1. **Pull Requests targeting `main` (`terraform/**`)**: `.github/workflows/terraform.yml` runs `terraform fmt -check`, `terraform validate`, `tflint`, **Trivy** IaC scan, **Checkov** IaC scan, and `terraform plan`, posting the plan output as a PR comment.
2. **Merges to `main` (`terraform/**`)**: `.github/workflows/terraform.yml` executes `terraform apply` against the active Terraform workspace (`vars.TF_WORKSPACE`, defaulting to `dev`).
3. **Pull Requests targeting `main` (`services/**`)**: `.github/workflows/build-and-push.yml` runs `ruff` linting, `pytest` unit tests + coverage XML, **SonarQube** analysis (when `SONAR_TOKEN` is set), builds both Docker images, and runs **Trivy** vulnerability scans (`CRITICAL,HIGH`) on the container images.
4. **Merges to `main` (`services/**`)**: `.github/workflows/build-and-push.yml` runs tests, SonarQube, Docker build + Trivy image scan, pushes immutable `sha-<shortsha>` tags to ECR, and calls `.github/workflows/update-lambda.yml` to update both Lambda functions and run post-deploy smoke tests.
5. **Manual Plan, Apply, or Destroy (`dev` / `staging` / `prod`)**: Trigger `.github/workflows/terraform.yml` via `workflow_dispatch` selecting the target `workspace` and `action` (`plan`, `apply`, or `destroy`), or use `.github/workflows/update-lambda.yml` to roll out/promote an immutable ECR tag.

---

## Cleanup / Teardown

To avoid ongoing AWS charges (such as VPC Interface Endpoints or NAT Gateways if enabled), either trigger `.github/workflows/terraform.yml` via **Actions -> Terraform IaC Pipeline -> Run workflow** with `action = destroy` and your target `workspace`, or destroy resources per workspace locally:

```bash
cd terraform
for env in dev staging prod; do
  if terraform workspace select "$env" 2>/dev/null; then
    terraform destroy -var-file="environments/${env}.tfvars"
  fi
done
```

Then optionally destroy `terraform/bootstrap` once the state bucket is empty.
