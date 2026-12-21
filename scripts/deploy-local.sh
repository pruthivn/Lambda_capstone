#!/usr/bin/env bash
set -euo pipefail

# Build and test both Lambda container images locally using the built-in AWS Lambda RIE.
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

echo "==> Building hello-web container image..."
docker build -t lambda-capstone-hello-web:local "${ROOT_DIR}/services/hello-web"

echo "==> Building hello-api container image..."
docker build -t lambda-capstone-hello-api:local "${ROOT_DIR}/services/hello-api"

cleanup() {
  docker rm -f hello-web-local hello-api-local >/dev/null 2>&1 || true
}
trap cleanup EXIT

cleanup

echo "==> Starting containers with AWS Lambda Runtime Interface Emulator..."
docker run -d --name hello-web-local -p 9001:8080 \
  -e ENVIRONMENT=local \
  -e POWERTOOLS_TRACE_DISABLED=1 \
  lambda-capstone-hello-web:local >/dev/null

docker run -d --name hello-api-local -p 9002:8080 \
  -e ENVIRONMENT=local \
  -e POWERTOOLS_TRACE_DISABLED=1 \
  lambda-capstone-hello-api:local >/dev/null

sleep 2

echo "==> Invoking hello-web (GET /)..."
curl -fsS -X POST "http://localhost:9001/2015-03-31/functions/function/invocations" \
  -d '{"httpMethod":"GET","path":"/","requestContext":{"stage":"local"}}'
echo ""

echo "==> Invoking hello-api (GET /api/hello)..."
curl -fsS -X POST "http://localhost:9002/2015-03-31/functions/function/invocations" \
  -d '{"httpMethod":"GET","path":"/api/hello","requestContext":{"stage":"local"}}'
echo ""
