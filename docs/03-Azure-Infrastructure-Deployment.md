# 03 — Azure Infrastructure Deployment

> Status: **In progress.** §3.1–3.2 validated 2026-12-07; §3.3 validated up to `terraform plan` (apply pending owner review).
> Commands run from the **repository root** in a lab shell (`source scripts/setup/lab-shell.sh`).

## 3.1 Step 1 — Prepare the subscription

### 3.1.1 Verify the context (every time, before any change)
```bash
./scripts/setup/verify-context.sh --azure-only
```
**Expected:** `[OK]` for user, tenant ID, subscription and tenant domain, then `Context verification passed.` Stop on any `[FAIL]`.

### 3.1.2 Register resource providers
- **Why:** Azure rejects resource creation for a namespace that is not registered in the subscription.
- **Required permission:** `*/register/action` on the subscription (Owner or Contributor).

| Namespace | Used for |
|---|---|
| Microsoft.ApiManagement | APIM DEV / PROD |
| Microsoft.ApiCenter | API Center |
| Microsoft.Web | App Service plan + web apps |
| Microsoft.OperationalInsights | Log Analytics |
| Microsoft.Insights | Application Insights, diagnostic settings |
| Microsoft.Storage | Terraform state |
| Microsoft.ManagedIdentity | CI/CD user-assigned identities + federated credentials |
| Microsoft.KeyVault | Optional Key Vault |

```bash
for ns in Microsoft.ApiManagement Microsoft.ApiCenter Microsoft.Web Microsoft.OperationalInsights \
          Microsoft.Insights Microsoft.Storage Microsoft.ManagedIdentity Microsoft.KeyVault; do
  printf '%-32s %s\n' "$ns" "$(az provider show -n "$ns" --query registrationState -o tsv)"
done
az provider register --namespace Microsoft.ApiCenter --wait      # repeat for any NotRegistered namespace
```
PowerShell: `az provider register --namespace Microsoft.ApiCenter --wait` (identical).

**Azure Portal:** *Subscriptions* → select the subscription → *Settings* → **Resource providers** → search `Microsoft.ApiCenter` → **Register**.

**Actual (2026-12-07):** all namespaces were `Registered` except `Microsoft.ApiCenter` (`NotRegistered`).
`az provider register --namespace Microsoft.ApiCenter --wait` → state **Registered**.

**Rollback:** `az provider unregister --namespace Microsoft.ApiCenter` (only possible when no API Center resources exist; normally unnecessary — registration has no cost).

### 3.1.3 Check regional availability (read-only)
```bash
az provider show -n Microsoft.ApiCenter --query "resourceTypes[?resourceType=='services'].locations | [0]" -o tsv | tr '\t' '\n'
az webapp list-runtimes --os linux | grep -i dotnetcore
```
**Actual (2026-12-07):** API Center available in West Europe (not Israel Central); `DOTNETCORE|10.0` available. → Region **westeurope** (ADR-001).

### 3.1.4 Check global name availability (read-only)
```bash
SUB=$(az account show --query id -o tsv)
az rest --method post --url "https://management.azure.com/subscriptions/$SUB/providers/Microsoft.ApiManagement/checkNameAvailability?api-version=2024-05-01" \
  --body '{"name":"apim-api-lifecycle-dev-<suffix>"}' --query nameAvailable
az storage account check-name --name stapilitfstate<suffix> --query nameAvailable
```
**Actual:** all reference names with suffix `nc01` available (journal J-0.8).

## 3.2 Step 2 — Bootstrap the foundation (one time, administrator)

- **Why:** Terraform needs a remote state backend and CI identities before it can run; a CI identity should not manage its own
  permissions (ADR-014, ADR-015).
- **Required permission:** Owner (or Contributor + Role Based Access Control Administrator) on the subscription; Entra ID user who can
  read their own object ID.
- **Directory:** repository root, lab shell (`source scripts/setup/lab-shell.sh`).

### 3.2.1 Dry run, then apply
```bash
./scripts/setup/bootstrap-azure.sh --dry-run     # prints the plan, changes nothing
./scripts/setup/bootstrap-azure.sh               # asks for 'yes'; --yes skips the prompt
```
PowerShell: run the script from Git Bash or WSL (it is a bash script); the individual `az` commands are identical in PowerShell.

| Creates | Name (reference) | Notes |
|---|---|---|
| Resource groups | `rg-<prefix>-tfstate`, `-shared`, `-dev`, `-prod` | Tagged `managed-by=bootstrap-script` |
| State storage + container | `stapilitfstate<suffix>` / `tfstate` | Standard LRS, **shared keys disabled**, TLS 1.2, no public blobs, versioning, 30-day soft delete |
| Terraform apply identity | `id-gh-infra-<suffix>` | Federated subject `<prefix>:environment:infra` (prefix: `GITHUB_OIDC_SUBJECT_PREFIX`, ADR-020); Contributor + ABAC-constrained RBAC Administrator on the 3 workload RGs; Storage Blob Data Contributor on the state account |
| Terraform plan identity | `id-gh-infra-plan-<suffix>` | Subject `<prefix>:pull_request`; Reader on the 3 RGs; Storage Blob Data Reader on the state account |
| Admin data access | signed-in user | Storage Blob Data Contributor on the state account |
| `backend.hcl` (git-ignored) | `infrastructure/terraform/{shared,environments/dev,environments/prod}/` | Template: `backend.hcl.example` |

**Expected / Actual (2026-12-07):** `Bootstrap complete.` — 2 identities, 2 federated credentials, 11 role assignments, 3 `backend.hcl`
files (`evidence/azure/bootstrap-apply.txt`).

**Azure Portal:** *Resource groups* → `rg-api-lifecycle-tfstate` → the storage account → *Data storage → Containers* shows `tfstate`;
*Managed Identities* → `id-gh-infra-<suffix>` → *Federated credentials* and *Azure role assignments*.

### 3.2.2 Validate
```bash
echo probe > /tmp/probe.txt
az storage blob upload   --account-name stapilitfstate<suffix> -c tfstate -n _probe.txt -f /tmp/probe.txt --auth-mode login --overwrite -o none
az storage blob delete   --account-name stapilitfstate<suffix> -c tfstate -n _probe.txt --auth-mode login --delete-snapshots include -o none
az role assignment list --assignee-object-id "$(az identity show -n id-gh-infra-<suffix> -g rg-api-lifecycle-tfstate --query principalId -o tsv)" \
  --all --query "[].{role:roleDefinitionName,scope:scope,condition:condition!=null}" -o table
```
**Actual:** upload/delete succeeded with Entra ID auth; the RBAC Administrator assignments show `condition = True`.

### 3.2.3 Troubleshooting — tenant policy disables storage public network access
- **Symptom:** container creation fails with `The request may be blocked by network rules of storage account`;
  `az storage account show -n <sa> --query publicNetworkAccess` returns `Disabled` although the script did not request it.
- **Cause:** a management-group Azure Policy with effect **modify** (here: initiative `MCAPSGovDeployPolicies`, definition
  `StorageAccount_PublicNetwork_Modify`). Find it with:
  `az monitor activity-log list --resource-id <storage-id> --offset 2h --query "[?contains(operationName.value,'modify')].properties.policies"`.
- **Options:** (1) organization-approved exclusion (this policy honors tag `SecurityControl=Ignore`) plus a firewall IP rule for the
  administrator workstation; (2) private endpoint + self-hosted runner (enterprise pattern); (3) local-only Terraform.
- **Reference build:** the owner applied option (1) for the work session: tag on the storage account only, `defaultAction=Deny`,
  one IP rule (workstation). GitHub-hosted runners therefore cannot reach the backend yet (decision deferred to Phase 12).
- The script now stops early with a clear message when `publicNetworkAccess=Disabled`.

**Rollback:** `az group delete -n rg-api-lifecycle-tfstate` (and the other RGs) — see doc 20. Deleting the state account loses Terraform state.

## 3.3 Step 3 — Terraform: shared, DEV and PROD layers

### 3.3.1 Layout
```
infrastructure/terraform/
  modules/
    naming/                 # single source of truth for names + deterministic IDs of shared resources
    monitoring/             # workspace-based Application Insights
    web-app/                # Linux web app, APIM-only inbound access, diagnostics → Log Analytics
    apim/                   # APIM service, App Insights logger + service diagnostic, diagnostics → Log Analytics
    api-center/             # AzAPI: service, environments, metadata schemas
    github-oidc-identity/   # UAMI + federated credential(s) + role assignments
    environment/            # composition used by both DEV and PROD
  shared/                   # Log Analytics, App Service plan (B1, ADR-019), API Center → state key shared.tfstate
  environments/dev/         # module "environment" with environment = "dev"         → dev.tfstate
  environments/prod/        # module "environment" with environment = "prod"        → prod.tfstate
```
Design notes:
- Providers pinned: Terraform `>= 1.17`, `azurerm ~> 5.16`, `azapi ~> 2.14`; `.terraform.lock.hcl` is committed.
- **No `*.tfvars` needed.** `scripts/setup/lab-shell.sh` exports `ARM_SUBSCRIPTION_ID`, `ARM_TENANT_ID` and `TF_VAR_location`,
  `TF_VAR_prefix`, `TF_VAR_suffix`, `TF_VAR_owner_tag`, `TF_VAR_apim_publisher_email`, `TF_VAR_github_repository` from
  `config/lab.env`. CI sets the same variables from GitHub Environment variables.
- **App Service region.** `TF_VAR_app_service_location` (from `AZURE_APP_SERVICE_LOCATION`) places the App Service plan and both
  web apps in a different region from the rest of the lab; unset = `TF_VAR_location`. This lab uses `swedencentral` because West Europe
  had no B1 capacity and North Europe has zero Basic quota for the subscription (ADR-019). Check quota before choosing a region:
  `az rest --method get --url "https://management.azure.com/subscriptions/$AZURE_SUBSCRIPTION_ID/providers/Microsoft.Web/locations/<region>/usages?api-version=2024-04-01"`
  (`limit` `-1` = unlimited, `0` = blocked).
- Environment roots reference the shared Log Analytics workspace and App Service plan by **deterministic ID** (from `modules/naming`),
  not by reading the shared state. This lets every layer be planned independently; `shared` outputs `naming_check` to prove the IDs match.
- The App Service inbound default action is **Deny** with allow rules for the APIM public IP(s) (ADR-006); the SCM site stays open for
  zip deployment, with basic publishing credentials disabled.
- `resource_provider_registrations = "none"`: providers are registered once by an administrator (§3.1.2).
- The API Center stable API (`2024-03-01`) has no `sku` property; new services are on the **Free** plan.

### 3.3.2 Format, validate, plan
```bash
source scripts/setup/lab-shell.sh
./scripts/setup/verify-context.sh --azure-only
terraform -chdir=infrastructure/terraform fmt -recursive -check
for r in shared environments/dev environments/prod; do
  ( cd infrastructure/terraform/$r &&
    terraform init -reconfigure -backend-config=backend.hcl -input=false &&
    terraform validate &&
    terraform plan -input=false -out=tfplan )
done
```
PowerShell: identical `terraform` commands; set the `TF_VAR_*` / `ARM_*` variables with `$env:TF_VAR_suffix = "<suffix>"` etc.

**Expected / Actual (2026-12-07):** `fmt` clean; `Success! The configuration is valid.` for all roots;
`shared: Plan: 8 to add`, `dev: Plan: 13 to add`, `prod: Plan: 13 to add`, 0 to change/destroy
(`evidence/azure/terraform/plan-*.txt`).

### 3.3.3 Apply (order matters)
```bash
( cd infrastructure/terraform/shared           && terraform apply tfplan )   # ~2 min
( cd infrastructure/terraform/environments/dev  && terraform apply tfplan )   # APIM Developer: 30-45 min
( cd infrastructure/terraform/environments/prod && terraform apply tfplan )   # 30-45 min (can run in parallel with dev)
```
> ⏸ Pending owner review of the plans (CLAUDE.md rule 2 / prompt §11).
