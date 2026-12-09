#!/usr/bin/env bash
# Runs the APIOps CLI (@azure-tools/apiops-cli, pinned in package-lock.json) the same way locally and in GitHub Actions
# (doc 08, ADR-022). Requires `npm ci` and an `az` login (the CLI uses DefaultAzureCredential: Azure CLI locally,
# azure/login OIDC in CI).
# Usage (from repo root, after `source scripts/setup/lab-shell.sh` locally):
#   ./scripts/apiops/cli.sh extract                         # APIM DEV -> apim-artifacts (replaces the folder)
#   ./scripts/apiops/cli.sh publish <dev|prod> [--dry-run]  # apim-artifacts -> APIM <env>
# COMMIT_ID=<sha> publishes only the artifacts changed by that commit and deletes resources the commit removed
# (--commit-id + --delete-unmatched). Without COMMIT_ID every artifact is published and nothing is deleted: a full-scope
# --delete-unmatched would delete Terraform-owned loggers/diagnostics and every subscription (J-9.1), so it is never used.
# Targets: APIM_NAME / APIM_RESOURCE_GROUP / WEB_APP_NAME (GitHub Environment variables in CI), else LAB_PREFIX/LAB_SUFFIX.
# Override tokens: WEB_APP_HOST, AZURE_TENANT_ID, ORDERS_API_CLIENT_ID (derived/looked up locally when unset).
set -euo pipefail
ACTION="${1:?usage: cli.sh extract | publish <dev|prod> [--dry-run]}"
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
CFG="$ROOT/apiops/cli"
ARTIFACTS="$ROOT/apim-artifacts"
APIOPS="$ROOT/node_modules/.bin/apiops"
[[ -x "$APIOPS" ]] || { echo "APIOps CLI not installed; run: npm ci" >&2; exit 1; }

case "$ACTION" in
  extract) ENV_NAME="dev"; DRY_RUN="" ;;
  publish) ENV_NAME="${2:?usage: cli.sh publish <dev|prod> [--dry-run]}"; DRY_RUN="${3:-}" ;;
  *) echo "action must be extract or publish" >&2; exit 2 ;;
esac
case "$ENV_NAME" in dev|prod) ;; *) echo "environment must be dev or prod" >&2; exit 2 ;; esac
[[ -z "$DRY_RUN" || "$DRY_RUN" == "--dry-run" ]] || { echo "unknown option: $DRY_RUN" >&2; exit 2; }

if [[ -z "${APIM_NAME:-}" ]]; then
  : "${LAB_PREFIX:?set APIM_NAME/APIM_RESOURCE_GROUP/WEB_APP_NAME or source scripts/setup/lab-shell.sh}" "${LAB_SUFFIX:?}"
  APIM_NAME="apim-$LAB_PREFIX-$ENV_NAME-$LAB_SUFFIX"
  APIM_RESOURCE_GROUP="rg-$LAB_PREFIX-$ENV_NAME"
  WEB_APP_NAME="app-orders-api-$ENV_NAME-$LAB_SUFFIX"
fi
: "${APIM_RESOURCE_GROUP:?}" "${WEB_APP_NAME:?}"
export AZURE_SUBSCRIPTION_ID="${AZURE_SUBSCRIPTION_ID:-$(az account show --query id -o tsv)}"
TARGET=(--resource-group "$APIM_RESOURCE_GROUP" --service-name "$APIM_NAME")
work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT

if [[ "$ACTION" == "extract" ]]; then
  # Extract into an empty folder so entities deleted in APIM disappear from Git as well.
  echo "==> apiops extract $APIM_NAME ($APIM_RESOURCE_GROUP) -> apim-artifacts"
  "$APIOPS" extract "${TARGET[@]}" --output "$work/artifacts" --filter "$CFG/configuration.extractor.yaml"
  python3 "$ROOT/scripts/apiops/normalize-artifacts.py" "$work/artifacts"
  rm -rf "$ARTIFACTS"; mv "$work/artifacts" "$ARTIFACTS"
  # Unchanged specification -> restore schema-ID-only changes from Git (see the script header; J-9.2).
  python3 "$ROOT/scripts/apiops/suppress-schema-churn.py" "$ARTIFACTS" HEAD
  exit 0
fi

args=("${TARGET[@]}" --source "$ARTIFACTS")
config="$CFG/configuration.$ENV_NAME.yaml"
if [[ -f "$config" ]]; then
  # Derived, not read from Azure: the APIOps CI identity has rights on APIM only (ADR-018).
  WEB_APP_HOST="${WEB_APP_HOST:-$WEB_APP_NAME.azurewebsites.net}"
  # Security profile (Phase 11b, ADR-025): CI passes GitHub Environment variables; locally they are looked up.
  AZURE_TENANT_ID="${AZURE_TENANT_ID:-$(az account show --query tenantId -o tsv)}"
  if [[ -z "${ORDERS_API_CLIENT_ID:-}" && -n "${LAB_SUFFIX:-}" ]]; then
    ORDERS_API_CLIENT_ID="$(az ad app list --display-name "orders-api-$ENV_NAME-$LAB_SUFFIX" --query "[0].appId" -o tsv 2>/dev/null || true)"
  fi
  export WEB_APP_HOST AZURE_TENANT_ID ORDERS_API_CLIENT_ID
  python3 - "$config" "$work/configuration.yaml" <<'PY'
import os, re, sys
text = open(sys.argv[1]).read()
token = re.compile(r"\{#\[(\w+)\]#\}")
missing = sorted({t for t in token.findall(text) if not os.environ.get(t)})
if missing: sys.exit(f"unresolved tokens in {sys.argv[1]}: {', '.join(missing)}")
open(sys.argv[2], "w").write(token.sub(lambda m: os.environ[m.group(1)], text))
PY
  args+=(--overrides "$work/configuration.yaml")
  echo "==> overrides: apiops/cli/configuration.$ENV_NAME.yaml (WEB_APP_HOST=$WEB_APP_HOST; per-environment named values rendered)"
fi
if [[ -n "${COMMIT_ID:-}" ]]; then
  # apiops 1.0.5 diffs <commit>~1..<commit>. If either is missing (shallow clone) it only warns and publishes NOTHING.
  git -C "$ROOT" rev-parse --verify -q "$COMMIT_ID^{commit}" >/dev/null || { echo "commit $COMMIT_ID not found (fetch-depth?)" >&2; exit 1; }
  git -C "$ROOT" rev-parse --verify -q "$COMMIT_ID~1" >/dev/null || { echo "parent of $COMMIT_ID not found (use fetch-depth: 2 or more)" >&2; exit 1; }
  args+=(--commit-id "$COMMIT_ID" --delete-unmatched)
  echo "==> incremental: changes in $COMMIT_ID (deletions included)"
fi
[[ -n "$DRY_RUN" ]] && args+=(--dry-run)
echo "==> apiops publish apim-artifacts -> $APIM_NAME ($APIM_RESOURCE_GROUP)${DRY_RUN:+ [dry run]}"
"$APIOPS" publish "${args[@]}"
