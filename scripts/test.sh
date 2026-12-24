#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

BASE_URL="${BASE_URL:-http://localhost:8080}"

echo "==> 1. Checking /health through NGINX load balancer..."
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

echo "==> 4. Verifying NGINX round-robin load balancing across both app replicas..."
REPLICAS=""
for _ in 1 2 3 4 5 6 7 8 9 10 11 12; do
  R="$(curl -fsS "${BASE_URL}/health" | sed -n 's/.*"replica":"\([^"]*\)".*/\1/p')"
  REPLICAS="${REPLICAS}${R}"$'\n'
done
UNIQUE_REPLICAS="$(printf '%s' "${REPLICAS}" | sort -u | grep .)"
UNIQUE_COUNT="$(printf '%s\n' "${UNIQUE_REPLICAS}" | wc -l | tr -d ' ')"
echo "    Distinct replicas served (${UNIQUE_COUNT}): $(printf '%s' "${UNIQUE_REPLICAS}" | tr '\n' ' ')"
[ "${UNIQUE_COUNT}" -eq 2 ]

echo "==> 5. Verifying network isolation (MongoDB has no host port; NGINX is frontend-only)..."
MONGO_PORTS="$(docker inspect -f '{{json .NetworkSettings.Ports}}' apples-mongodb)"
echo "    MongoDB host port bindings: ${MONGO_PORTS}"
echo "${MONGO_PORTS}" | grep -q '"27017/tcp":null'
NGINX_NETS="$(docker inspect -f '{{range $k, $v := .NetworkSettings.Networks}}{{$k}} {{end}}' apples-lb)"
echo "    NGINX networks: ${NGINX_NETS}"
echo "${NGINX_NETS}" | grep -q "frontend-net"
if echo "${NGINX_NETS}" | grep -q "backend-net"; then
  echo "ERROR: apples-lb must not be attached to backend-net" >&2
  exit 1
fi

echo "==> 6. Verifying Prometheus-compatible /metrics endpoint..."
METRICS_BODY="$(curl -fsS "${BASE_URL}/metrics")"
echo "${METRICS_BODY}" | grep -q "^apples_inventory_count 5$"
echo "${METRICS_BODY}" | grep -q "^http_requests_total{"

echo "==> ALL 6 TESTS PASSED (apples = 5, 4 DB docs, 2 LB replicas, isolated DB, /metrics OK)"
