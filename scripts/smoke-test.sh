#!/usr/bin/env bash
set -euo pipefail

# Smoke-test live API Gateway endpoints after deployment.
# Usage: bash scripts/smoke-test.sh <base_stage_url>

BASE_URL="${1:?Usage: smoke-test.sh <base_stage_url>}"
BASE_URL="${BASE_URL%/}"

echo "Checking GET ${BASE_URL}/ ..."
WEB_HTML="$(curl -fsS --retry 3 --retry-delay 2 "${BASE_URL}/")"
if ! grep -q "Hello World" <<< "${WEB_HTML}"; then
  echo "FAIL: Expected 'Hello World' in HTML response from ${BASE_URL}/" >&2
  exit 1
fi
echo "PASS: Webpage renders 'Hello World'"

echo "Checking GET ${BASE_URL}/api/hello ..."
API_JSON="$(curl -fsS --retry 3 --retry-delay 2 "${BASE_URL}/api/hello")"
if ! grep -Eq '"message":[[:space:]]*"Hello World"' <<< "${API_JSON}"; then
  echo "FAIL: Expected '\"message\": \"Hello World\"' in JSON response: ${API_JSON}" >&2
  exit 1
fi
echo "PASS: /api/hello returns 'Hello World'"

echo "Checking GET ${BASE_URL}/health ..."
HEALTH_JSON="$(curl -fsS --retry 3 --retry-delay 2 "${BASE_URL}/health")"
if ! grep -Eq '"status":[[:space:]]*"healthy"' <<< "${HEALTH_JSON}"; then
  echo "FAIL: Expected healthy status from ${BASE_URL}/health: ${HEALTH_JSON}" >&2
  exit 1
fi
echo "PASS: /health reports healthy"
