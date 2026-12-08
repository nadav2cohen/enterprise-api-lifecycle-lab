#!/usr/bin/env bash
# Smoke test of the Orders API through an APIM gateway (Phase 7+). Read/write calls use the in-memory sample data.
# Usage (from repo root, after `source scripts/setup/lab-shell.sh`):
#   ./scripts/validation/apim-smoke-test.sh <dev|prod> [subscription-id]
# The subscription key is read with listSecrets at run time and is never printed or written to disk.
# Default subscription: orders-<env>-smoke (created for DEV by scripts/apim/bootstrap-apim-dev.sh).
# Requires: API Management Service Contributor (listSecrets) on the APIM instance.
set -euo pipefail
ENV_NAME="${1:?usage: apim-smoke-test.sh <dev|prod> [subscription-id]}"
case "$ENV_NAME" in dev|prod) ;; *) echo "environment must be dev or prod" >&2; exit 2 ;; esac
: "${LAB_PREFIX:?source scripts/setup/lab-shell.sh first}" "${LAB_SUFFIX:?}"
SUBSCRIPTION="${2:-orders-$ENV_NAME-smoke}"
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
RG="rg-$LAB_PREFIX-$ENV_NAME"
APIM="apim-$LAB_PREFIX-$ENV_NAME-$LAB_SUFFIX"
APP="app-orders-api-$ENV_NAME-$LAB_SUFFIX"
SUB="$(az account show --query id -o tsv)"
BASE="https://management.azure.com/subscriptions/$SUB/resourceGroups/$RG/providers/Microsoft.ApiManagement/service/$APIM"
GW="$(az apim show -g "$RG" -n "$APIM" --query gatewayUrl -o tsv)"
KEY="$(az rest --method post --url "$BASE/subscriptions/$SUBSCRIPTION/listSecrets?api-version=2024-05-01" --query primaryKey -o tsv)"
pass=0; fail=0; hdr="$(mktemp)"; body="$(mktemp)"; trap 'rm -f "$hdr" "$body"' EXIT

# check <name> <expected-status> <curl args...>
check() {
  local name="$1" want="$2"; shift 2
  local got; : > "$body"; : > "$hdr"
  got="$(curl -s -o "$body" -D "$hdr" -w "%{http_code}" --max-time 60 "$@")" || got="${got:-000} (curl exit $?)"
  if [[ "$got" == "$want" ]]; then pass=$((pass+1)); echo "  PASS  $name -> $got"
  else fail=$((fail+1)); echo "  FAIL  $name -> $got (expected $want): $(head -c 300 "$body")"; fi
}
header() { grep -i "^$1:" "$hdr" | head -1 | cut -d' ' -f2- | tr -d '\r'; }
K=(-H "Ocp-Apim-Subscription-Key: $KEY")

echo "==> $GW ($ENV_NAME)"
check "v1 list without key"                401 "$GW/orders/v1/orders"
check "v1 list with invalid key"           401 -H "Ocp-Apim-Subscription-Key: invalid" "$GW/orders/v1/orders"
check "v1 list"                            200 "${K[@]}" "$GW/orders/v1/orders"
check "v2 list"                            200 "${K[@]}" "$GW/orders/v2/orders"
check "unknown version"                    404 "${K[@]}" "$GW/orders/v9/orders"

check "correlation id propagated"          200 "${K[@]}" -H "x-correlation-id: smoke-$ENV_NAME-001" "$GW/orders/v1/orders"
if [[ "$(header x-correlation-id)" == "smoke-$ENV_NAME-001" ]]; then pass=$((pass+1)); echo "  PASS  x-correlation-id echoed"
else fail=$((fail+1)); echo "  FAIL  x-correlation-id echoed: '$(header x-correlation-id)'"; fi
check "unsafe correlation id replaced"     200 "${K[@]}" -H "x-correlation-id: bad id<script>" "$GW/orders/v1/orders"
if [[ "$(header x-correlation-id)" =~ ^[A-Za-z0-9._-]{1,64}$ ]]; then pass=$((pass+1)); echo "  PASS  unsafe id replaced by $(header x-correlation-id)"
else fail=$((fail+1)); echo "  FAIL  unsafe id not replaced: '$(header x-correlation-id)'"; fi
check "401 carries correlation id"         401 "$GW/orders/v1/orders"
if [[ -n "$(header x-correlation-id)" ]]; then pass=$((pass+1)); echo "  PASS  x-correlation-id on gateway error"
else fail=$((fail+1)); echo "  FAIL  no x-correlation-id on gateway error"; fi

check "v1 create"                          201 "${K[@]}" -H "Content-Type: application/json" \
  --data "@$ROOT/demo/samples/create-order.request.json" "$GW/orders/v1/orders"
id="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["id"])' "$body" 2>/dev/null || true)"
if [[ -n "$id" ]]; then
  check "v1 get created order"             200 "${K[@]}" "$GW/orders/v1/orders/$id"
  check "v1 delete created order"          204 "${K[@]}" -X DELETE "$GW/orders/v1/orders/$id"
  check "v1 get deleted order"             404 "${K[@]}" "$GW/orders/v1/orders/$id"
fi
check "v1 invalid body (backend 400)"      400 "${K[@]}" -H "Content-Type: application/json" \
  --data "@$ROOT/demo/samples/create-order.invalid.request.json" "$GW/orders/v1/orders"

echo "==> Backend isolation (ADR-006)"
code="$(curl -s -o /dev/null -w "%{http_code}" --max-time 30 "https://$APP.azurewebsites.net/health")"
echo "  INFO  direct https://$APP.azurewebsites.net/health -> $code (403 expected unless this workstation IP is allow-listed)"

echo "==> $pass passed, $fail failed"
[[ $fail -eq 0 ]]
