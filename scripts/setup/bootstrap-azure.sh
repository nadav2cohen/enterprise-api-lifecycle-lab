#!/usr/bin/env bash
# One-time, idempotent bootstrap of the lab's Azure foundation (ADR-014, ADR-015). Run by an administrator.
# Creates: resource groups, Terraform state storage (Entra ID auth only), CI identities for Terraform with
# GitHub OIDC federated credentials, and their role assignments. Writes backend.hcl files for the Terraform roots.
#
# Usage (from repo root, in a lab shell):
#   ./scripts/setup/bootstrap-azure.sh --dry-run     # print the plan only
#   ./scripts/setup/bootstrap-azure.sh               # apply (asks for confirmation)
#   ./scripts/setup/bootstrap-azure.sh --yes         # apply without prompt
#
# Required variables (config/lab.env): AZURE_TENANT_ID, AZURE_SUBSCRIPTION_ID, AZURE_LOCATION, LAB_PREFIX, LAB_SUFFIX,
#   GITHUB_OWNER, GITHUB_REPO. Optional: LAB_OWNER_TAG, TFSTATE_STORAGE_ACCOUNT.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
DRY_RUN=false; ASSUME_YES=false
for a in "$@"; do case "$a" in --dry-run) DRY_RUN=true ;; --yes) ASSUME_YES=true ;; *) echo "Unknown option $a" >&2; exit 2 ;; esac; done

"$ROOT/scripts/setup/verify-context.sh" --azure-only
set -a; source "$ROOT/config/lab.env"; set +a
: "${AZURE_SUBSCRIPTION_ID:?}" "${AZURE_LOCATION:?}" "${LAB_PREFIX:?}" "${LAB_SUFFIX:?}" "${GITHUB_OWNER:?}" "${GITHUB_REPO:?}"

P="$LAB_PREFIX"; S="$LAB_SUFFIX"; LOC="$AZURE_LOCATION"; SUB="$AZURE_SUBSCRIPTION_ID"
RG_STATE="rg-${P}-tfstate"; RG_SHARED="rg-${P}-shared"; RG_DEV="rg-${P}-dev"; RG_PROD="rg-${P}-prod"
SA="${TFSTATE_STORAGE_ACCOUNT:-st$(echo "$P" | tr -d '-' | cut -c1-5)tfstate${S}}"
CONTAINER="tfstate"
ID_INFRA="id-gh-infra-${S}"; ID_PLAN="id-gh-infra-plan-${S}"
ISSUER="https://token.actions.githubusercontent.com"
# GitHub immutable OIDC subjects include numeric IDs: repo:<owner>@<owner-id>/<repo>@<repo-id> (config/lab.env).
REPO_SUBJECT="${GITHUB_OIDC_SUBJECT_PREFIX:-repo:${GITHUB_OWNER}/${GITHUB_REPO}}"
OWNER_TAG="${LAB_OWNER_TAG:-platform-team}"
TAGS=(project=enterprise-api-lifecycle-lab purpose=api-lifecycle-demo cost-class=lab owner="$OWNER_TAG" managed-by=bootstrap-script)

# Roles the constrained RBAC administrator (Terraform) may assign or delete (ADR-016). Monitoring Reader (43d0d8ad…) added in
# Phase 6: the app-deploy identity reads the web app's HealthCheckStatus metric. Reader (acdd72a7…) added in Phase 9: the
# APIOps CLI reads the resource group in its pre-flight check.
ALLOWED_ROLE_IDS="312a565d-c81f-4fd8-895a-4e21e48d571c, 71522526-b88f-4d52-b57f-d31fc3546d0d, de139f84-1756-47ae-9be6-808fbbe84772, dd24193f-ef65-44e5-8a7e-6fa6e03f7713, c7244dfb-f447-457d-b2ba-3999044d1706, 4633458b-17de-408a-b874-0445c86b69e6, 43d0d8ad-25c7-4714-9337-8ba259a9fe05, acdd72a7-3385-48ef-bd42-f606fba81ae7"
CONDITION="((!(ActionMatches{'Microsoft.Authorization/roleAssignments/write'})) OR (@Request[Microsoft.Authorization/roleAssignments:RoleDefinitionId] ForAnyOfAnyValues:GuidEquals {${ALLOWED_ROLE_IDS}})) AND ((!(ActionMatches{'Microsoft.Authorization/roleAssignments/delete'})) OR (@Resource[Microsoft.Authorization/roleAssignments:RoleDefinitionId] ForAnyOfAnyValues:GuidEquals {${ALLOWED_ROLE_IDS}}))"

cat <<EOF

Bootstrap plan (subscription ${SUB:0:8}…, region $LOC)
  Resource groups : $RG_STATE (env=tfstate), $RG_SHARED (env=shared), $RG_DEV (env=dev), $RG_PROD (env=prod)
  State storage   : $SA / container '$CONTAINER' (Standard_LRS, shared key disabled, TLS1.2, versioning, soft delete 30d)
  Identities      : $ID_INFRA  -> federated subject $REPO_SUBJECT:environment:infra
                    $ID_PLAN   -> federated subject $REPO_SUBJECT:pull_request
  Role assignments:
    signed-in admin : Storage Blob Data Contributor on $SA
    $ID_INFRA : Contributor + RBAC Administrator (ABAC-constrained) on $RG_SHARED, $RG_DEV, $RG_PROD; Storage Blob Data Contributor on $SA
    $ID_PLAN  : Reader on $RG_SHARED, $RG_DEV, $RG_PROD; Storage Blob Data Reader on $SA
  Files           : infrastructure/terraform/{shared,environments/dev,environments/prod}/backend.hcl (git-ignored)
EOF

if $DRY_RUN; then echo; echo "Dry run — no changes made."; exit 0; fi
if ! $ASSUME_YES; then read -r -p "Apply this bootstrap? Type 'yes' to continue: " ans; [[ "$ans" == "yes" ]] || { echo "Aborted."; exit 1; }; fi

log() { printf '\n[%s] %s\n' "$(date +%H:%M:%S)" "$*"; }

log "Resource groups"
for pair in "$RG_STATE:tfstate" "$RG_SHARED:shared" "$RG_DEV:dev" "$RG_PROD:prod"; do
  rg="${pair%%:*}"; env="${pair##*:}"
  az group create --name "$rg" --location "$LOC" --tags "${TAGS[@]}" environment="$env" --query "{name:name,state:properties.provisioningState}" -o tsv
done

log "State storage account $SA"
if ! az storage account show -n "$SA" -g "$RG_STATE" >/dev/null 2>&1; then
  az storage account create -n "$SA" -g "$RG_STATE" -l "$LOC" --sku Standard_LRS --kind StorageV2 \
    --min-tls-version TLS1_2 --allow-blob-public-access false --allow-shared-key-access false \
    --https-only true --default-action Allow --tags "${TAGS[@]}" environment=tfstate -o none
fi
az storage account blob-service-properties update -n "$SA" -g "$RG_STATE" \
  --enable-versioning true --enable-delete-retention true --delete-retention-days 30 \
  --enable-container-delete-retention true --container-delete-retention-days 30 -o none
SA_ID="$(az storage account show -n "$SA" -g "$RG_STATE" --query id -o tsv)"
az storage account show -n "$SA" -g "$RG_STATE" --query "{name:name,sku:sku.name,sharedKey:allowSharedKeyAccess,tls:minimumTlsVersion,publicBlob:allowBlobPublicAccess}" -o table

TMPDIR_BOOT="$(mktemp -d)"; trap 'rm -rf "$TMPDIR_BOOT"' EXIT
assign() { # principalId principalType role scope [condition]
  local pid="$1" ptype="$2" role="$3" scope="$4" cond="${5:-}"
  local existing; existing="$(az role assignment list --assignee-object-id "$pid" --scope "$scope" --role "$role" --query "[?scope=='$scope'] | [0]" -o json)"
  if [[ "$existing" != "null" && -n "$existing" ]]; then
    if [[ -n "$cond" && "$(jq -r '.condition // ""' <<<"$existing")" != "$cond" ]]; then
      jq --arg c "$cond" '.condition = $c | .conditionVersion = "2.0"' <<<"$existing" > "$TMPDIR_BOOT/ra.json"
      az role assignment update --role-assignment "@$TMPDIR_BOOT/ra.json" -o none
      echo "  updated: $role @ ${scope##*/} (condition)"
    else
      echo "  exists : $role @ ${scope##*/}"
    fi
    return
  fi
  if [[ -n "$cond" ]]; then
    az role assignment create --assignee-object-id "$pid" --assignee-principal-type "$ptype" --role "$role" --scope "$scope" \
      --condition "$cond" --condition-version "2.0" -o none
  else
    az role assignment create --assignee-object-id "$pid" --assignee-principal-type "$ptype" --role "$role" --scope "$scope" -o none
  fi
  echo "  created: $role @ ${scope##*/}"
}

log "Admin data-plane access to state"
ADMIN_OID="$(az ad signed-in-user show --query id -o tsv)"
assign "$ADMIN_OID" User "Storage Blob Data Contributor" "$SA_ID"

log "Container $CONTAINER (Entra ID auth; RBAC propagation can take a few minutes)"
# Tenant policies (e.g. "modify" effects) may force publicNetworkAccess=Disabled; see docs/18-Troubleshooting.md.
PNA="$(az storage account show -n "$SA" -g "$RG_STATE" --query publicNetworkAccess -o tsv)"
if [[ "$PNA" == "Disabled" ]]; then
  echo "ERROR: $SA has publicNetworkAccess=Disabled (likely enforced by Azure Policy). Allow network access from this machine, then re-run." >&2
  exit 1
fi
for i in $(seq 1 20); do
  if err="$(az storage container create --name "$CONTAINER" --account-name "$SA" --auth-mode login -o none 2>&1)"; then echo "  container ready"; break; fi
  [[ $i -eq 20 ]] && { echo "ERROR: could not create container: $err" >&2; exit 1; }
  echo "  waiting for RBAC propagation ($i/20)…"; sleep 15
done

log "CI identities"
for id in "$ID_INFRA" "$ID_PLAN"; do
  az identity create -n "$id" -g "$RG_STATE" -l "$LOC" --tags "${TAGS[@]}" environment=tfstate -o none
done
INFRA_PID="$(az identity show -n "$ID_INFRA" -g "$RG_STATE" --query principalId -o tsv)"
PLAN_PID="$(az identity show -n "$ID_PLAN" -g "$RG_STATE" --query principalId -o tsv)"

fedcred() { # identity name subject
  local current; current="$(az identity federated-credential show --identity-name "$1" -g "$RG_STATE" -n "$2" --query subject -o tsv 2>/dev/null || true)"
  if [[ "$current" == "$3" ]]; then echo "  exists : $1/$2"; return; fi
  if [[ -n "$current" ]]; then
    az identity federated-credential update --identity-name "$1" -g "$RG_STATE" -n "$2" \
      --issuer "$ISSUER" --subject "$3" --audiences api://AzureADTokenExchange -o none
    echo "  updated: $1/$2 -> $3"; return
  fi
  az identity federated-credential create --identity-name "$1" -g "$RG_STATE" -n "$2" \
    --issuer "$ISSUER" --subject "$3" --audiences api://AzureADTokenExchange -o none
  echo "  created: $1/$2 -> $3"
}
fedcred "$ID_INFRA" gh-environment-infra "$REPO_SUBJECT:environment:infra"
fedcred "$ID_PLAN"  gh-pull-request      "$REPO_SUBJECT:pull_request"

log "Waiting for identity service principals to replicate"
for pid in "$INFRA_PID" "$PLAN_PID"; do
  for i in $(seq 1 20); do az ad sp show --id "$pid" >/dev/null 2>&1 && break; sleep 6; done
done

log "Role assignments"
for rg in "$RG_SHARED" "$RG_DEV" "$RG_PROD"; do
  scope="/subscriptions/$SUB/resourceGroups/$rg"
  assign "$INFRA_PID" ServicePrincipal "Contributor" "$scope"
  assign "$INFRA_PID" ServicePrincipal "Role Based Access Control Administrator" "$scope" "$CONDITION"
  assign "$PLAN_PID"  ServicePrincipal "Reader" "$scope"
done
assign "$INFRA_PID" ServicePrincipal "Storage Blob Data Contributor" "$SA_ID"
assign "$PLAN_PID"  ServicePrincipal "Storage Blob Data Reader" "$SA_ID"

log "Writing backend.hcl files"
for pair in "shared:shared.tfstate" "environments/dev:dev.tfstate" "environments/prod:prod.tfstate"; do
  dir="$ROOT/infrastructure/terraform/${pair%%:*}"; key="${pair##*:}"
  mkdir -p "$dir"
  cat > "$dir/backend.hcl" <<EOT
resource_group_name  = "$RG_STATE"
storage_account_name = "$SA"
container_name       = "$CONTAINER"
key                  = "$key"
use_azuread_auth     = true
EOT
  echo "  ${pair%%:*}/backend.hcl"
done

log "Outputs (values for GitHub environment variables — identifiers, not secrets)"
echo "  AZURE_TENANT_ID           = ${AZURE_TENANT_ID:0:8}…"
echo "  AZURE_SUBSCRIPTION_ID     = ${SUB:0:8}…"
echo "  infra client id           = $(az identity show -n "$ID_INFRA" -g "$RG_STATE" --query clientId -o tsv | cut -c1-8)…  ($ID_INFRA)"
echo "  infra-plan client id      = $(az identity show -n "$ID_PLAN"  -g "$RG_STATE" --query clientId -o tsv | cut -c1-8)…  ($ID_PLAN)"
echo "  TFSTATE_STORAGE_ACCOUNT   = $SA"
echo
echo "Bootstrap complete."
