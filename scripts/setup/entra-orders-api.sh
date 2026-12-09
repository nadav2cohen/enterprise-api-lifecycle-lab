#!/usr/bin/env bash
# Idempotent Microsoft Entra setup for the Orders API security profile (Phase 11b, doc 12/14, ADR-025). Run by an administrator
# (bootstrap layer, ADR-014): needs rights to create app registrations and to assign app roles (e.g. Application Administrator,
# or owner of the app). Creates no secrets.
#
# Per environment (dev, prod):
#   app registration   orders-api-<env>-<suffix>, single tenant, identifier URI api://<appId>, v2 access tokens
#   app roles          Orders.Read, Orders.Write (users and applications)
#   delegated scope    Orders.Access, pre-authorized for the Azure CLI (local tests with `az account get-access-token`)
#   service principal  assignment required (only assigned principals get tokens)
#   assignments        signed-in administrator: Read + Write; id-gh-apiops-<env>-<suffix>: dev Read + Write, prod Read
#
# Usage (repo root, lab shell):  ./scripts/setup/entra-orders-api.sh [--dry-run] [dev] [prod]   (default: dev prod)
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
DRY_RUN=false; ENVS=()
for a in "$@"; do case "$a" in --dry-run) DRY_RUN=true ;; dev|prod) ENVS+=("$a") ;; *) echo "Unknown option $a" >&2; exit 2 ;; esac; done
[[ ${#ENVS[@]} -eq 0 ]] && ENVS=(dev prod)

"$ROOT/scripts/setup/verify-context.sh" --azure-only
set -a; source "$ROOT/config/lab.env"; set +a
: "${LAB_PREFIX:?}" "${LAB_SUFFIX:?}" "${AZURE_TENANT_ID:?}"
G="https://graph.microsoft.com/v1.0"
AZURE_CLI_APP_ID="04b07795-8ddb-461a-bbee-02f9e1bf7b46"
# Stable IDs (uuid5 of the role/scope name) keep the definitions identical across runs and environments.
uuid5() { python3 -c "import uuid,sys; print(uuid.uuid5(uuid.NAMESPACE_URL, 'enterprise-api-lifecycle-lab/orders-api/' + sys.argv[1]))" "$1"; }
ROLE_READ="$(uuid5 Orders.Read)"; ROLE_WRITE="$(uuid5 Orders.Write)"; SCOPE_ACCESS="$(uuid5 Orders.Access)"
ADMIN_ID="$(az ad signed-in-user show --query id -o tsv)"

graph() { az rest --method "$1" --url "$G$2" ${3:+--body "$3"} --headers "Content-Type=application/json" "${@:4}"; }

for ENV in "${ENVS[@]}"; do
  NAME="orders-api-$ENV-$LAB_SUFFIX"
  ID_APIOPS="id-gh-apiops-$ENV-$LAB_SUFFIX"
  APIOPS_PRINCIPAL="$(az identity show -g "rg-$LAB_PREFIX-$ENV" -n "$ID_APIOPS" --query principalId -o tsv)"
  if [[ "$ENV" == "dev" ]]; then APIOPS_ROLES=("$ROLE_READ" "$ROLE_WRITE"); else APIOPS_ROLES=("$ROLE_READ"); fi
  echo "==> $NAME"

  APP_JSON="$(graph get "/applications?\$filter=displayName%20eq%20'$NAME'&\$select=id,appId" | python3 -c 'import json,sys; v=json.load(sys.stdin)["value"]; print(json.dumps(v[0]) if v else "")')"
  if [[ -z "$APP_JSON" ]]; then
    $DRY_RUN && { echo "  [dry-run] create app registration, service principal and assignments"; continue; }
    BODY="$(python3 - "$NAME" "$ROLE_READ" "$ROLE_WRITE" "$SCOPE_ACCESS" <<'PY'
import json, sys
name, read, write, scope = sys.argv[1:5]
print(json.dumps({
  "displayName": name, "signInAudience": "AzureADMyOrg",
  "notes": "Enterprise API Lifecycle lab: audience of the Orders API security profile in APIM (validate-azure-ad-token).",
  "tags": ["enterprise-api-lifecycle-lab"],
  "api": {"requestedAccessTokenVersion": 2, "oauth2PermissionScopes": [{
    "id": scope, "value": "Orders.Access", "type": "User", "isEnabled": True,
    "adminConsentDisplayName": "Access the Orders API", "adminConsentDescription": "Call the Orders API as the signed-in user.",
    "userConsentDisplayName": "Access the Orders API", "userConsentDescription": "Call the Orders API on your behalf."}]},
  "appRoles": [
    {"id": read, "value": "Orders.Read", "displayName": "Orders.Read", "description": "Read orders.",
     "allowedMemberTypes": ["User", "Application"], "isEnabled": True},
    {"id": write, "value": "Orders.Write", "displayName": "Orders.Write", "description": "Create, update and delete orders.",
     "allowedMemberTypes": ["User", "Application"], "isEnabled": True}]}))
PY
)"
    APP_JSON="$(graph post /applications "$BODY" --query "{id:id,appId:appId}" -o json)"
    echo "  created app registration"
  fi
  APP_OID="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["id"])' "$APP_JSON")"
  APP_ID="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["appId"])' "$APP_JSON")"
  echo "  appId $APP_ID"
  $DRY_RUN && { echo "  [dry-run] ensure identifier URI, pre-authorization, service principal, assignments"; continue; }

  # The identifier URI needs the appId; pre-authorization needs the scope to exist (second update).
  graph patch "/applications/$APP_OID" "{\"identifierUris\":[\"api://$APP_ID\"],\"api\":{\"requestedAccessTokenVersion\":2,\"preAuthorizedApplications\":[{\"appId\":\"$AZURE_CLI_APP_ID\",\"delegatedPermissionIds\":[\"$SCOPE_ACCESS\"]}]}}" -o none
  echo "  identifier URI api://$APP_ID; Azure CLI pre-authorized for Orders.Access"

  SP_ID="$(graph get "/servicePrincipals?\$filter=appId%20eq%20'$APP_ID'&\$select=id" "" --query "value[0].id" -o tsv)"
  if [[ -z "$SP_ID" ]]; then
    SP_ID="$(graph post /servicePrincipals "{\"appId\":\"$APP_ID\",\"tags\":[\"enterprise-api-lifecycle-lab\"]}" --query id -o tsv)"
    echo "  created service principal"
  fi
  graph patch "/servicePrincipals/$SP_ID" '{"appRoleAssignmentRequired":true}' -o none

  EXISTING="$(graph get "/servicePrincipals/$SP_ID/appRoleAssignedTo?\$select=principalId,appRoleId" "" --query "value[].join(':',[principalId,appRoleId])" -o tsv)"
  assign() { # principal role label
    if grep -qx "$1:$2" <<<"$EXISTING"; then echo "  ok      $3"; return; fi
    graph post "/servicePrincipals/$SP_ID/appRoleAssignedTo" "{\"principalId\":\"$1\",\"resourceId\":\"$SP_ID\",\"appRoleId\":\"$2\"}" -o none
    echo "  granted $3"
  }
  assign "$ADMIN_ID" "$ROLE_READ" "administrator Orders.Read"
  assign "$ADMIN_ID" "$ROLE_WRITE" "administrator Orders.Write"
  for r in "${APIOPS_ROLES[@]}"; do
    [[ "$r" == "$ROLE_READ" ]] && label=Orders.Read || label=Orders.Write
    assign "$APIOPS_PRINCIPAL" "$r" "$ID_APIOPS $label"
  done
done
$DRY_RUN && echo "Dry run — no changes made."
exit 0
