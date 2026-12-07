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
