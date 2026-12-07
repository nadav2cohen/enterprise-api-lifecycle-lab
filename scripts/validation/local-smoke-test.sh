#!/usr/bin/env bash
# Local smoke test for the Orders API: builds (Release), starts the app on a local port, exercises every
# endpoint, verifies status codes, and stops the app. Read-only with respect to Azure/GitHub.
# Usage (from repo root): ./scripts/validation/local-smoke-test.sh [port]
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
PORT="${1:-5190}"
BASE="http://127.0.0.1:${PORT}"
LOG="${TMPDIR:-/tmp}/orders-api-smoke.log"
SEED_ID="3f1c2a9e-1b7d-4c55-9a0e-000000000001"
pass=0; fail=0

check() { # name expected actual
  if [[ "$2" == "$3" ]]; then printf '  [PASS] %-45s %s\n' "$1" "$3"; pass=$((pass+1));
  else printf '  [FAIL] %-45s expected %s got %s\n' "$1" "$2" "$3"; fail=$((fail+1)); fi
}
code() { curl -s -o /dev/null -w '%{http_code}' "$@"; }

dotnet build "$ROOT/src/Orders.Api" -c Release --nologo -v quiet >/dev/null
( cd "$ROOT/src/Orders.Api" && ASPNETCORE_URLS="$BASE" exec dotnet bin/Release/net10.0/Orders.Api.dll >"$LOG" 2>&1 ) &
APP_PID=$!
trap 'kill "$APP_PID" 2>/dev/null || true' EXIT
for _ in $(seq 1 30); do curl -sf "$BASE/health" >/dev/null 2>&1 && break; sleep 0.5; done

echo "Orders API smoke test against $BASE"
check "GET /health"                          200 "$(code "$BASE/health")"
check "GET /api/v1/orders"                   200 "$(code "$BASE/api/v1/orders")"
check "GET /api/v1/orders?status=Pending"    200 "$(code "$BASE/api/v1/orders?status=Pending")"
check "GET /api/v1/orders?status=Bogus"      400 "$(code "$BASE/api/v1/orders?status=Bogus")"
check "GET /api/v1/orders/{seed}"            200 "$(code "$BASE/api/v1/orders/$SEED_ID")"
check "GET /api/v1/orders/{unknown}"         404 "$(code "$BASE/api/v1/orders/00000000-0000-0000-0000-000000000000")"
JSON='content-type: application/json'
check "POST valid"                           201 "$(code -X POST "$BASE/api/v1/orders" -H "$JSON" -d '{"customerId":"CUST-2001","items":[{"sku":"SKU-A","quantity":2,"unitPrice":10.5}],"currency":"EUR"}')"
check "POST invalid (validation)"            400 "$(code -X POST "$BASE/api/v1/orders" -H "$JSON" -d '{"customerId":"","items":[]}')"
check "POST malformed JSON"                  400 "$(code -X POST "$BASE/api/v1/orders" -H "$JSON" -d '{bad')"
check "PUT existing"                         200 "$(code -X PUT "$BASE/api/v1/orders/$SEED_ID" -H "$JSON" -d '{"customerId":"CUST-1001","items":[{"sku":"SKU-A","quantity":1,"unitPrice":1}],"status":"Shipped"}')"
check "PUT unknown"                          404 "$(code -X PUT "$BASE/api/v1/orders/00000000-0000-0000-0000-000000000000" -H "$JSON" -d '{"customerId":"C","items":[{"sku":"S","quantity":1,"unitPrice":1}]}')"
check "DELETE existing"                      204 "$(code -X DELETE "$BASE/api/v1/orders/$SEED_ID")"
check "DELETE again"                         404 "$(code -X DELETE "$BASE/api/v1/orders/$SEED_ID")"
check "GET /api/v2/orders?page=1&pageSize=2" 200 "$(code "$BASE/api/v2/orders?page=1&pageSize=2")"
check "GET /api/v2/orders?pageSize=500"      400 "$(code "$BASE/api/v2/orders?pageSize=500")"
check "GET /openapi/v1.json"                 200 "$(code "$BASE/openapi/v1.json")"
check "GET /openapi/v2.json"                 200 "$(code "$BASE/openapi/v2.json")"
check "GET /swagger/index.html"              200 "$(code "$BASE/swagger/index.html")"
check "Correlation id echoed" "demo-123" \
  "$(curl -s -D - -o /dev/null -H 'x-correlation-id: demo-123' "$BASE/health" | tr -d '\r' | awk -F': ' 'tolower($1)=="x-correlation-id"{print $2}')"

echo "Sample structured log line:"
grep -m1 '"Category":"Orders.Api.OrdersV1"' "$LOG" | jq -c '{LogLevel, Category, Message, Scopes}' 2>/dev/null || tail -1 "$LOG"
echo "Result: $pass passed, $fail failed"
[[ $fail -eq 0 ]]
