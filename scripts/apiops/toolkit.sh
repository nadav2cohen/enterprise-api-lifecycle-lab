#!/usr/bin/env bash
# Runs the archived APIOps Toolkit v7.0.4 (ADR-008) the same way locally and in GitHub Actions (doc 07).
# Usage (from repo root, after `source scripts/setup/lab-shell.sh` locally, or `azure/login` in CI):
#   ./scripts/apiops/toolkit.sh extract              # APIM DEV -> apiops/toolkit/artifacts (replaces the folder)
#   ./scripts/apiops/toolkit.sh publish <dev|prod>   # apiops/toolkit/artifacts -> APIM <env>
# Optional: COMMIT_ID=<sha> publishes only the artifacts changed by that commit and deletes the ones it removed.
# Targets come from APIM_NAME / APIM_RESOURCE_GROUP / WEB_APP_NAME (GitHub Environment variables in CI), otherwise
# from LAB_PREFIX / LAB_SUFFIX. Authentication: an ARM token from the current `az` login (AZURE_BEARER_TOKEN).
# Requires: tools/apiops-toolkit (scripts/prerequisites/install-tools.sh); API Management Service Contributor on the target.
set -euo pipefail
ACTION="${1:?usage: toolkit.sh extract | publish <dev|prod>}"
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
TK="$ROOT/apiops/toolkit"
ARTIFACTS="$TK/artifacts"
ARM_API_VERSION="2024-05-01"

case "$ACTION" in
  extract) ENV_NAME="dev" ;;
  publish) ENV_NAME="${2:?usage: toolkit.sh publish <dev|prod>}" ;;
  *) echo "action must be extract or publish" >&2; exit 2 ;;
esac
case "$ENV_NAME" in dev|prod) ;; *) echo "environment must be dev or prod" >&2; exit 2 ;; esac

if [[ -z "${APIM_NAME:-}" ]]; then
  : "${LAB_PREFIX:?set APIM_NAME/APIM_RESOURCE_GROUP/WEB_APP_NAME or source scripts/setup/lab-shell.sh}" "${LAB_SUFFIX:?}"
  APIM_NAME="apim-$LAB_PREFIX-$ENV_NAME-$LAB_SUFFIX"
  APIM_RESOURCE_GROUP="rg-$LAB_PREFIX-$ENV_NAME"
  WEB_APP_NAME="app-orders-api-$ENV_NAME-$LAB_SUFFIX"
fi
: "${APIM_RESOURCE_GROUP:?}" "${WEB_APP_NAME:?}"
TOOL="extractor"; [[ "$ACTION" == publish ]] && TOOL="publisher"
BIN="$ROOT/tools/apiops-toolkit/$TOOL/$TOOL"
[[ -x "$BIN" ]] || { echo "$BIN not found; run ./scripts/prerequisites/install-tools.sh" >&2; exit 1; }

export AZURE_SUBSCRIPTION_ID="${AZURE_SUBSCRIPTION_ID:-$(az account show --query id -o tsv)}"
export AZURE_RESOURCE_GROUP_NAME="$APIM_RESOURCE_GROUP" API_MANAGEMENT_SERVICE_NAME="$APIM_NAME" ARM_API_VERSION
export API_MANAGEMENT_SERVICE_OUTPUT_FOLDER_PATH="$ARTIFACTS"
AZURE_BEARER_TOKEN="$(az account get-access-token --resource https://management.azure.com/ --query accessToken -o tsv)"
export AZURE_BEARER_TOKEN
work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT

if [[ "$ACTION" == "extract" ]]; then
  # Extract into an empty folder so entities deleted in APIM disappear from Git as well.
  export API_SPECIFICATION_FORMAT="OpenAPIV3Yaml" CONFIGURATION_YAML_PATH="$TK/configuration.extractor.yaml"
  export API_MANAGEMENT_SERVICE_OUTPUT_FOLDER_PATH="$work/artifacts"
  echo "==> extract $APIM_NAME ($APIM_RESOURCE_GROUP) -> apiops/toolkit/artifacts"
  "$BIN"
  rm -rf "$ARTIFACTS"; mv "$work/artifacts" "$ARTIFACTS"
  find "$ARTIFACTS" -type f | sed "s|$ROOT/||" | sort
  exit 0
fi

# publish: render the environment's override file ({#TOKEN#} placeholders, same syntax as the Toolkit samples).
config="$TK/configuration.$ENV_NAME.yaml"
if [[ -f "$config" ]]; then
  # Derived, not read from Azure: the APIOps CI identity has rights on APIM only (ADR-018). Override for custom domains
  # or regional default host names.
  WEB_APP_HOST="${WEB_APP_HOST:-$WEB_APP_NAME.azurewebsites.net}"
  export APIM_NAME WEB_APP_HOST
  python3 - "$config" "$work/configuration.yaml" <<'PY'
import os, re, sys
text = open(sys.argv[1]).read()
missing = sorted({t for t in re.findall(r"\{#(\w+)#\}", text) if not os.environ.get(t)})
if missing: sys.exit(f"unresolved tokens in {sys.argv[1]}: {', '.join(missing)}")
open(sys.argv[2], "w").write(re.sub(r"\{#(\w+)#\}", lambda m: os.environ[m.group(1)], text))
PY
  export CONFIGURATION_YAML_PATH="$work/configuration.yaml"
  echo "==> overrides: apiops/toolkit/configuration.$ENV_NAME.yaml (WEB_APP_HOST=$WEB_APP_HOST)"
fi
[[ -n "${COMMIT_ID:-}" ]] && export COMMIT_ID && echo "==> commit mode: $COMMIT_ID"
echo "==> publish apiops/toolkit/artifacts -> $APIM_NAME ($APIM_RESOURCE_GROUP)"
"$BIN"
