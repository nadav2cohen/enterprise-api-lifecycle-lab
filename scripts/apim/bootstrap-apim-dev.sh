#!/usr/bin/env bash
# Phase 7 — one-time "brownfield" bootstrap of APIM DEV with the Azure CLI (doc 06).
# Creates the configuration that APIOps later extracts from DEV and publishes to PROD (Phases 8–9, ADR-007/008):
#   backends orders-api-v1/-v2 -> DEV web app, version set "orders" (segment), APIs orders-v1/-v2 imported from openapi/,
#   global + API policies (scripts/apim/bootstrap/policies), product "orders", and a test subscription.
# PROD is intentionally not supported: it only receives configuration through APIOps publish.
#
# Usage (from repo root, after `source scripts/setup/lab-shell.sh` and `./scripts/setup/verify-context.sh`):
#   ./scripts/apim/bootstrap-apim-dev.sh [--dry-run]
# Idempotent: every call is an ARM PUT of the full desired state; re-running re-imports the OpenAPI specs.
# Requires: API Management Service Contributor on the DEV APIM instance.
set -euo pipefail
DRY_RUN=false
[[ "${1:-}" == "--dry-run" ]] && DRY_RUN=true
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
POLICIES="$ROOT/scripts/apim/bootstrap/policies"
: "${LAB_PREFIX:?source scripts/setup/lab-shell.sh first}" "${LAB_SUFFIX:?}"
command -v python3 >/dev/null || { echo "python3 is required (JSON bodies)" >&2; exit 1; }

API_VERSION="2024-05-01"
RG="rg-$LAB_PREFIX-dev"
APIM="apim-$LAB_PREFIX-dev-$LAB_SUFFIX"
APP="app-orders-api-dev-$LAB_SUFFIX"
work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT

SUB="$(az account show --query id -o tsv)"
BASE="https://management.azure.com/subscriptions/$SUB/resourceGroups/$RG/providers/Microsoft.ApiManagement/service/$APIM"
APP_HOST="$(az webapp show -g "$RG" -n "$APP" --query defaultHostName -o tsv)"
az apim show -g "$RG" -n "$APIM" --query "{name:name,sku:sku.name,gateway:gatewayUrl}" -o tsv

# put <path> <json-file> <label>
put() {
  local url="$BASE/$1?api-version=$API_VERSION" state="created"
  if [[ "$1" == products/*/apis/* ]]; then state="linked" # product-API links support PUT/HEAD/DELETE only
  else az rest --method get --url "$url" --output-file /dev/null 2>/dev/null && state="updated"; fi
  if $DRY_RUN; then echo "  [dry-run] would be $state: $1"; return; fi
  # APIM requires If-Match when updating an existing entity (not when creating one).
  local headers=("Content-Type=application/json"); [[ "$state" == "updated" ]] && headers+=("If-Match=*")
  az rest --method put --url "$url" --body "@$2" --headers "${headers[@]}" --output-file /dev/null
  echo "  $state: $1"
}

# json <file> <python-expression building the body>  (keeps quoting of XML/YAML safe)
json() { python3 -c "import json,sys,pathlib; P=pathlib.Path; json.dump($2, open('$1','w'))"; }

policy_body() { json "$work/$2.json" "{'properties': {'format': 'rawxml', 'value': P('$POLICIES/$1').read_text()}}"; }

echo "==> Backends (DEV web app $APP_HOST)"
for v in v1 v2; do
  json "$work/backend-$v.json" "{'properties': {'title': 'Orders API $v (DEV web app)', 'protocol': 'http',
    'url': 'https://$APP_HOST/api/$v', 'description': 'Orders API $v backend. URL differs per environment.',
    'tls': {'validateCertificateChain': True, 'validateCertificateName': True}}}"
  put "backends/orders-api-$v" "$work/backend-$v.json"
done

echo "==> Version set"
json "$work/vs.json" "{'properties': {'displayName': 'Orders API', 'versioningScheme': 'Segment',
  'description': 'Orders API versions; consumers call /orders/<version>/...'}}"
put "apiVersionSets/orders" "$work/vs.json"

echo "==> APIs (import openapi/orders-<version>.yaml)"
for v in v1 v2; do
  json "$work/api-$v.json" "{'properties': {'format': 'openapi', 'value': P('$ROOT/openapi/orders-$v.yaml').read_text(),
    'path': 'orders', 'apiVersion': '$v', 'apiVersionSetId': '/apiVersionSets/orders', 'protocols': ['https'],
    'serviceUrl': 'https://$APP_HOST/api/$v', 'subscriptionRequired': True,
    'subscriptionKeyParameterNames': {'header': 'Ocp-Apim-Subscription-Key', 'query': 'subscription-key'}}}"
  put "apis/orders-$v" "$work/api-$v.json"
  if ! $DRY_RUN; then # import is asynchronous (202); wait until the API and its operations exist
    for i in $(seq 1 30); do
      n="$(az rest --method get --url "$BASE/apis/orders-$v/operations?api-version=$API_VERSION" --query "length(value)" -o tsv 2>/dev/null || echo 0)"
      [[ "$n" -gt 0 ]] && { echo "           $n operations"; break; }
      [[ $i -eq 30 ]] && { echo "import of orders-$v did not complete" >&2; exit 1; }; sleep 5
    done
  fi
done

echo "==> Policies"
policy_body global.xml global;          put "policies/policy" "$work/global.json"
for v in v1 v2; do
  policy_body "api-orders-$v.xml" "api-$v-policy"; put "apis/orders-$v/policies/policy" "$work/api-$v-policy.json"
done

echo "==> Product"
json "$work/product.json" "{'properties': {'displayName': 'Orders', 'state': 'published', 'subscriptionRequired': True,
  'approvalRequired': False, 'description': 'Access to the Orders API (all versions). Subscription key identifies the calling application.'}}"
put "products/orders" "$work/product.json"
for v in v1 v2; do
  echo '{}' > "$work/empty.json"; put "products/orders/apis/orders-$v" "$work/empty.json"
done

echo "==> Test subscription (keys are never printed)"
json "$work/subscription.json" "{'properties': {'displayName': 'Orders DEV smoke tests', 'scope': '/products/orders', 'state': 'active'}}"
put "subscriptions/orders-dev-smoke" "$work/subscription.json"

$DRY_RUN && { echo "Dry run complete; nothing changed."; exit 0; }
echo "==> Summary"
az rest --method get --url "$BASE/apis?api-version=$API_VERSION" \
  --query "value[].{api:name, path:properties.path, version:properties.apiVersion, subscriptionRequired:properties.subscriptionRequired}" -o table
echo "Next: ./scripts/validation/apim-smoke-test.sh dev"
