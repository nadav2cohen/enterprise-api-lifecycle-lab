# 18 — Troubleshooting Guide

> Status: **Skeleton** — content is written during all phases as steps are implemented and validated.
> Every step follows the standard template below. *Expected* and *Actual* results are kept separate.

<!--
Step template:
## Step N — Title
- Objective / Why
- Prerequisites / Required permissions
- Directory
- Commands (macOS/Linux bash) + Windows PowerShell alternative
- Configuration files / variables
- Azure Portal / GitHub UI navigation
- Expected output
- Actual output (sanitized)
- Validation (command + actual result)
- Troubleshooting / common errors
- Security considerations / cost
- Rollback / cleanup
- References
-->

## 18.1 Terraform state: `403 AuthorizationFailure` although the workstation IP is allowed
- **Symptom:** `terraform init` → `Failed to get existing workspaces: listing blobs: … 403 … AuthorizationFailure`; `az storage blob list
  --auth-mode login` → `The request may be blocked by network rules of storage account`.
- **Cause:** the state account allows only listed public IPs (default action `Deny`). A split-tunnel VPN can route `*.blob.core.windows.net`
  through the VPN's egress IP, which differs from the IP shown by `curl https://api.ipify.org` (that request leaves through the local ISP).
- **Diagnose (macOS):**
  ```bash
  ip=$(dig +short <state-account>.blob.core.windows.net A | tail -1); route -n get "$ip" | grep interface   # utunN = VPN
  az storage account show -n <state-account> -g <state-rg> --query "networkRuleSet.ipRules[].ipAddressOrRange"
  ```
  Windows: `Find-NetRoute -RemoteIPAddress <ip>`.
- **Fix:** disconnect the VPN for the Terraform run, or use a network path whose egress IP is allowed. Avoid allow-listing shared corporate
  VPN egress IPs. For CI runners see TASKS Phase 4 (state-backend network decision).
- **Actual (2026-12-07 evening):** route to the blob endpoint → `utun7` (Azure VPN client connected); ISP IP was allowed → 403 until
  the VPN is disconnected.

## 18.2 GitHub Actions `azure/login`: `AADSTS700213: No matching federated identity record found`
- **Symptom:** `Azure login (OIDC)` fails with `AADSTS700213: No matching federated identity record found for presented assertion subject
  'repo:<owner>@<owner-id>/<repo>@<repo-id>:environment:dev'`.
- **Cause:** the repository issues GitHub **immutable OIDC subjects** (numeric owner and repository IDs), but the federated credential trusts
  the classic `repo:<owner>/<repo>:environment:dev`. The subject must match exactly (ADR-009, ADR-020).
- **Diagnose:**
  ```bash
  gh api repos/<owner>/<repo>/actions/oidc/customization/sub --jq .sub_claim_prefix
  az identity federated-credential list --identity-name <identity> -g <rg> --query "[].subject" -o tsv
  ```
- **Fix:** set `GITHUB_OIDC_SUBJECT_PREFIX` in `config/lab.env` to the `sub_claim_prefix` value, re-source `scripts/setup/lab-shell.sh`,
  `terraform plan` (expect only in-place `subject` updates on `azurerm_federated_identity_credential`) and `apply` in dev and prod, then
  `./scripts/setup/bootstrap-azure.sh --yes` (updates the Terraform CI identities' credentials). Re-run the failed jobs.
- **Actual (2026-12-07):** dev/prod plan `0 to add, 2 to change, 0 to destroy` each; bootstrap `updated` ×2; re-run → `Azure login` ✓.

## 18.3 Web app returns `403` "Web App - Unavailable … has blocked your access" although your IP is allow-listed
- **Cause:** the request reaches App Service from a different public IP than `curl https://api.ipify.org` reports (corporate
  networks use several egress IPs, often per destination).
- **Diagnose:** App Service logs every access-restriction decision to Log Analytics (diagnostic setting, Phase 4):
  ```kusto
  AppServiceIPSecAuditLogs | where TimeGenerated > ago(1h) | summarize count() by CIp, Result, _ResourceId
  ```
- **Fix:** allow the IP shown as `Denied` (temporary, known drift), or test through APIM.
- **Note:** `az webapp config access-restriction add` (CLI 2.90.0) can report `Bad Request` after the rule was written — check
  with `az webapp config access-restriction show` before retrying.
- **Actual (2026-12-08):** denied `<workstation-egress-2>` while `api.ipify.org` returned `<workstation-egress-1>`.

## 18.4 App Service plan changed to F1 (Free) without a Terraform change
- **Symptom:** `terraform plan` (shared) → `~ sku_name = "F1" -> "B1"`.
- **Diagnose:** `az monitor activity-log list -g rg-<prefix>-shared --offset 2d --query "[?contains(operationName.value,'serverfarms/write')]"`
  → caller application `MCAPSGovernance-AutomationApp` (Microsoft-internal subscription governance; customers' tenants do not have it).
- **Impact:** F1 has a daily CPU quota (60 CPU-minutes/day per app), no Always On and no SLA; the lab still worked (smoke 16/16).
- **Fix:** owner decision — re-apply Terraform (B1; the automation may downgrade it again) or accept F1 for the lab.
