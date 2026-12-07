#!/usr/bin/env bash
# Builds and zip-deploys the Orders API to one environment's web app.
# Usage (from repo root, after `source scripts/setup/lab-shell.sh`):
#   ./scripts/deployment/deploy-app.sh <dev|prod> [path-to-existing-publish-dir]
# CI sets WEB_APP_NAME and WEB_APP_RESOURCE_GROUP (GitHub Environment variables) instead of LAB_PREFIX/LAB_SUFFIX.
# The web app accepts inbound traffic only from APIM (ADR-006), so this script verifies the deployment through
# the deployment status and the App Service health-check metric, not by calling the app directly.
# Requires: Website Contributor (or higher) on the web app. CI uses id-gh-app-<env>-<suffix> via OIDC (doc 13).
set -euo pipefail
ENV_NAME="${1:?usage: deploy-app.sh <dev|prod> [publish-dir]}"
PUBLISH_DIR="${2:-}"
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"

case "$ENV_NAME" in dev|prod) ;; *) echo "environment must be dev or prod" >&2; exit 2 ;; esac
if [[ -n "${WEB_APP_NAME:-}" && -n "${WEB_APP_RESOURCE_GROUP:-}" ]]; then
  APP="$WEB_APP_NAME"; RG="$WEB_APP_RESOURCE_GROUP"
else
  : "${LAB_PREFIX:?source scripts/setup/lab-shell.sh first (or set WEB_APP_NAME and WEB_APP_RESOURCE_GROUP)}" "${LAB_SUFFIX:?}"
  RG="rg-$LAB_PREFIX-$ENV_NAME"
  APP="app-orders-api-$ENV_NAME-$LAB_SUFFIX"
fi
work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT

if [[ -z "$PUBLISH_DIR" ]]; then
  echo "==> dotnet publish (Release)"
  dotnet publish "$ROOT/src/Orders.Api" -c Release -o "$work/publish" --nologo -v quiet
  PUBLISH_DIR="$work/publish"
fi
[[ -f "$PUBLISH_DIR/Orders.Api.dll" ]] || { echo "Orders.Api.dll not found in $PUBLISH_DIR" >&2; exit 1; }

echo "==> zip package"
(cd "$PUBLISH_DIR" && zip -qr "$work/orders-api.zip" .)
ls -lh "$work/orders-api.zip" | awk '{print "    size: "$5}'

echo "==> az webapp deploy -> $APP ($RG)"
DEPLOY_START="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
az webapp deploy -g "$RG" -n "$APP" --src-path "$work/orders-api.zip" --type zip --clean true --restart true \
  --track-status true --timeout 600000 -o none

echo "==> verify"
az webapp show -g "$RG" -n "$APP" --query "{name:name,state:state,location:location,runtime:siteConfig.linuxFxVersion}" -o tsv
# The platform pings /health every minute (health_check_path); 100 = all instances healthy.
# HealthCheckStatus supports only 5-minute (or coarser) grains. Only buckets that start after the deploy count,
# so a redeploy cannot pass on a reading from the previous build.
APP_ID="$(az webapp show -g "$RG" -n "$APP" --query id -o tsv)"
for i in $(seq 1 20); do
  v="$(az monitor metrics list --resource "$APP_ID" --metric HealthCheckStatus --interval PT5M --offset 30m \
        --query "value[0].timeseries[0].data[?average != null].[timeStamp, average]" -o tsv \
        | awk -v s="$DEPLOY_START" '$1 > s { v = $2 } END { print v }')"
  if [[ "$v" == "100"* ]]; then echo "    HealthCheckStatus = $v (healthy, 5-min bucket after deploy)"; exit 0; fi
  echo "    HealthCheckStatus = ${v:-<no post-deploy bucket yet>} (attempt $i/20, waiting 30 s)"; sleep 30
done
echo "Health-check metric did not report 100 within 10 minutes; inspect: az webapp log tail -g $RG -n $APP" >&2
exit 1
