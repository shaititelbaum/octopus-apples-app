#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

BASE_URL="${BASE_URL:-http://localhost:8080}"

echo "==> 1. Checking /health endpoint..."
HEALTH_BODY="$(curl -fsS "${BASE_URL}/health")"
echo "    Response: ${HEALTH_BODY}"
echo "${HEALTH_BODY}" | grep -q '"status":"ok"'

echo "==> 2. Checking HTML page returns apples count (5)..."
HTML_BODY="$(curl -fsS "${BASE_URL}/")"
echo "${HTML_BODY}" | grep -q "Hello World"
echo "${HTML_BODY}" | grep -q 'data-testid="apple-count">5<'

echo "==> 3. Verifying all 4 seeded fruit documents in MongoDB..."
MONGO_COUNT="$(docker compose exec -T mongodb mongosh --quiet fruitsdb --eval 'db.fruits.countDocuments({})')"
echo "    Documents in fruitsdb.fruits: ${MONGO_COUNT}"
[ "${MONGO_COUNT}" = "4" ]

echo "==> ALL TESTS PASSED (apples = 5, total fruit docs = 4)"
