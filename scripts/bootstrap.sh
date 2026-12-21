#!/usr/bin/env bash
set -euo pipefail

# Bootstrap AWS remote state + initial ECR images + full Terraform environment.
# Usage: bash scripts/bootstrap.sh <environment> [aws_region] [github_owner/repo]

ENVIRONMENT="${1:-dev}"
AWS_REGION="${2:-us-east-1}"
GITHUB_REPO="${3:-}"
PROJECT_NAME="${PROJECT_NAME:-lambda-capstone}"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if [[ ! "${ENVIRONMENT}" =~ ^(dev|staging|prod)$ ]]; then
  echo "Error: environment must be one of dev, staging, prod" >&2
  exit 1
fi

echo "==> Step 1: Provisioning S3 remote state bucket..."
pushd "${ROOT_DIR}/terraform/bootstrap" >/dev/null
terraform init
BOOTSTRAP_ARGS=(-var="aws_region=${AWS_REGION}" -var="project_name=${PROJECT_NAME}")
if [ -n "${GITHUB_REPO}" ]; then
  BOOTSTRAP_ARGS+=(-var="github_repository=${GITHUB_REPO}")
  if aws iam list-open-id-connect-providers --query "OpenIDConnectProviderList[?ends_with(Arn, 'token.actions.githubusercontent.com')].Arn" --output text | grep -q "token.actions.githubusercontent.com"; then
    echo "Detected existing GitHub OIDC provider in AWS account; reusing it."
    BOOTSTRAP_ARGS+=(-var="create_github_oidc_provider=false")
  fi
fi
terraform apply -auto-approve "${BOOTSTRAP_ARGS[@]}"

STATE_BUCKET="$(terraform output -raw state_bucket_name)"
GITHUB_ROLE_ARN="$(terraform output -raw github_actions_role_arn)"
popd >/dev/null

BACKEND_FILE="${ROOT_DIR}/terraform/environments/backend.hcl"
cat > "${BACKEND_FILE}" <<EOF
bucket       = "${STATE_BUCKET}"
region       = "${AWS_REGION}"
encrypt      = true
use_lockfile = true
EOF
echo "Wrote ${BACKEND_FILE}"

echo "==> Step 2: Initializing Terraform remote backend and workspace '${ENVIRONMENT}'..."
pushd "${ROOT_DIR}/terraform" >/dev/null
terraform init -reconfigure -backend-config="${BACKEND_FILE}"
terraform workspace select -or-create=true "${ENVIRONMENT}"

echo "==> Step 3: Provisioning ECR repositories before pushing initial container images..."
terraform apply -auto-approve -target=module.ecr -var-file="environments/${ENVIRONMENT}.tfvars" -var="aws_region=${AWS_REGION}"

ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
REGISTRY="${ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"
aws ecr get-login-password --region "${AWS_REGION}" | docker login --username AWS --password-stdin "${REGISTRY}"

echo "==> Step 4: Building and pushing initial ':bootstrap-v2' images to ECR..."
for SERVICE in hello-web hello-api; do
  REPO_URL="${REGISTRY}/${PROJECT_NAME}-${ENVIRONMENT}-${SERVICE}"
  docker buildx build --platform linux/amd64 --provenance=false --sbom=false --load -t "${REPO_URL}:bootstrap-v2" "${ROOT_DIR}/services/${SERVICE}"
  docker push "${REPO_URL}:bootstrap-v2"
done

echo "==> Step 5: Applying full Terraform infrastructure for '${ENVIRONMENT}'..."
terraform apply -auto-approve -var-file="environments/${ENVIRONMENT}.tfvars" -var="aws_region=${AWS_REGION}"

API_URL="$(terraform output -raw api_gateway_url)"
popd >/dev/null

echo ""
echo "Bootstrap complete!"
echo "  Environment : ${ENVIRONMENT}"
echo "  State Bucket: ${STATE_BUCKET}"
if [ -n "${GITHUB_ROLE_ARN}" ]; then
  echo "  GitHub Role : ${GITHUB_ROLE_ARN}"
fi
echo "  API URL     : ${API_URL}"
