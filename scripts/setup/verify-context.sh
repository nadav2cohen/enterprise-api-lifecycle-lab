#!/usr/bin/env bash
# Verifies the Azure and GitHub authentication context against config/lab.env.
# Exits non-zero on any mismatch. Read-only.
# Usage (from repo root): ./scripts/setup/verify-context.sh [--azure-only|--github-only]
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
ENV_FILE="${LAB_ENV_FILE:-$ROOT/config/lab.env}"
[[ -f "$ENV_FILE" ]] || { echo "ERROR: $ENV_FILE not found. Copy config/lab.env.example first." >&2; exit 2; }
set -a; source "$ENV_FILE"; set +a

MODE="${1:-all}"
fail=0
ok()  { printf '  [OK]   %s\n' "$1"; }
bad() { printf '  [FAIL] %s\n' "$1"; fail=1; }

if [[ "$MODE" != "--github-only" ]]; then
  echo "Azure context (AZURE_CONFIG_DIR=${AZURE_CONFIG_DIR:-default})"
  acct="$(az account show -o json 2>/dev/null || true)"
  if [[ -z "$acct" ]]; then
    bad "Azure CLI not logged in. Run: az login --tenant $EXPECTED_TENANT_DOMAIN"
  else
    upn="$(jq -r '.user.name' <<<"$acct")"
    tid="$(jq -r '.tenantId' <<<"$acct")"
    sid="$(jq -r '.id' <<<"$acct")"
    sname="$(jq -r '.name' <<<"$acct")"
    lc() { tr '[:upper:]' '[:lower:]' <<<"$1"; }
    [[ "$(lc "$upn")" == "$(lc "$EXPECTED_AZURE_UPN")" ]] && ok "User: $upn" || bad "User is '$upn', expected '$EXPECTED_AZURE_UPN'"
    [[ "$tid" == "$AZURE_TENANT_ID" ]] && ok "Tenant: $tid" || bad "Tenant is '$tid', expected '$AZURE_TENANT_ID'"
    [[ "$sid" == "$AZURE_SUBSCRIPTION_ID" ]] && ok "Subscription: $sname ($sid)" || bad "Subscription is '$sid', expected '$AZURE_SUBSCRIPTION_ID'"
    domains="$(az rest --method get --url 'https://graph.microsoft.com/v1.0/domains?$select=id' --query 'value[].id' -o tsv 2>/dev/null || true)"
    if grep -qix "$EXPECTED_TENANT_DOMAIN" <<<"$domains"; then ok "Tenant domain: $EXPECTED_TENANT_DOMAIN"; else bad "Tenant domain '$EXPECTED_TENANT_DOMAIN' not found in tenant"; fi
  fi
fi

if [[ "$MODE" != "--azure-only" ]]; then
  echo "GitHub context (GH_CONFIG_DIR=${GH_CONFIG_DIR:-default})"
  login="$(gh api user --jq .login 2>/dev/null || true)"
  if [[ -z "$login" ]]; then
    bad "GitHub CLI not logged in. Run: gh auth login --hostname github.com --git-protocol https --web"
  else
    [[ "$login" == "$GITHUB_OWNER" ]] && ok "GitHub user: $login" || bad "GitHub user is '$login', expected '$GITHUB_OWNER'"
  fi
fi

if [[ $fail -ne 0 ]]; then echo "Context verification FAILED — stop." >&2; exit 1; fi
echo "Context verification passed."
