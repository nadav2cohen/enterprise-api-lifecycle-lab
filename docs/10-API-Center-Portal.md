# 10 — API Center Portal

> Status: **Phase 10 — portal setup documented; owner performs the Entra ID step in the Azure portal** (no API/CLI/Terraform
> support for the automatic app registration). Baseline captured before setup; post-setup validation in Step 3.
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

## 10.0 What the portal is
An Azure-managed, read-only website at `https://apic-<prefix>-<suffix>.portal.<location>.azure-apicenter.ms` (lab: `westeurope`)
where signed-in developers search and filter the **whole** inventory (design-stage Payments API and runtime Orders API alike),
view definitions, download specs or open them in VS Code. It reads through the API Center **data plane**
(`https://apic-<prefix>-<suffix>.data.<location>.azure-apicenter.ms`). Included in the Free plan; semantic search needs Standard.

Access model (ADR-023): **Microsoft Entra ID sign-in, no anonymous access.** Users need the **Azure API Center Data Reader** role on the
API center. The portal's app registration (`apic-<prefix>-<suffix>-apic-aad`) is created by the Azure portal — it is the only
manual step in Phase 10 and is deliberately not automated (it needs Entra app-registration rights that the lab's CI identities do not have).

## Step 1 — Baseline (before setup)
```bash
source scripts/setup/lab-shell.sh && ./scripts/setup/verify-context.sh
N=apic-<prefix>-<suffix>; LOC=westeurope
curl -s -o /dev/null -w "%{http_code}\n" "https://$N.portal.$LOC.azure-apicenter.ms"
T=$(az account get-access-token --resource https://azure-apicenter.net --query accessToken -o tsv)
curl -s -o /dev/null -w "%{http_code}\n" -H "Authorization: Bearer $T" "https://$N.data.$LOC.azure-apicenter.ms/workspaces/default/apis"
az ad app list --display-name "$N-apic-aad" --query "[].appId" -o tsv
az role assignment list --scope "$(az apic show -g rg-<prefix>-shared -n $N --query id -o tsv)" -o table
```
- **Actual (2026-12-08 15:10, owner account):** portal `404` (not published); data plane `401`; no app registration; no role
  assignments on the API center.

## Step 2 — Configure Entra ID sign-in (Azure portal, owner)
- **Prerequisites:** permission to create app registrations in the tenant (default user setting, or Application Developer) and to
  assign roles on the API center (Owner / User Access Administrator). Owner approval: given 2026-12-08 ("Both C and D").
- **Navigation:**
  1. Azure portal → **API Centers** → `apic-<prefix>-<suffix>`.
  2. Left menu **Consumption → Portal settings**.
  3. Tab **Access** → **Configure Entra ID** → on *Set up user sign-in with Microsoft Entra ID* select **Configure**.
  4. Back on **Access** → **Save + publish**.
  5. Optional: tab **Site profile** → name `API Lifecycle Lab` → **Save + publish**.
- Do **not** select *Allow anonymous access* (the catalog contains internal and `confidential`-classified APIs).
- **Expected:** app registration `apic-<prefix>-<suffix>-apic-aad` (single tenant, SPA redirect URI = portal URL); the configuring user
  automatically receives **Azure API Center Data Reader** on the API center; **View API Center portal** opens the portal.
- **First sign-in:** the first user is asked to consent to the app registration's permissions; later users are not.
- **Other users:** assign **Azure API Center Data Reader** (API center → Access control (IAM) → Add role assignment), preferably to an
  Entra group. CLI equivalent:
```bash
az role assignment create --role "Azure API Center Data Reader" --assignee-object-id <group-object-id> \
  --assignee-principal-type Group --scope "$(az apic show -g rg-<prefix>-shared -n apic-<prefix>-<suffix> --query id -o tsv)"
```

## Step 3 — Validation (after setup)
Re-run the Step 1 commands, then sign in to the portal.
- **Expected:** portal `200`; data plane `200` listing `payments-api` and the Orders API; app registration present; the owner holds
  *Azure API Center Data Reader*; in the browser, after sign-in, both APIs are listed and filterable by lifecycle stage
  (`design`, `production`), and the Payments API shows its OpenAPI definition.
- **Actual:** *pending — owner performs Step 2.*

## Troubleshooting
- Portal shows no APIs after sign-in → the user lacks *Azure API Center Data Reader* (assignment can take a few minutes), or
  **Consumption → Data API settings** has visibility filters.
- `AADSTS50011` redirect URI mismatch → the app registration's SPA redirect URI must equal the portal URL exactly.
- Consent prompt blocked → tenant requires admin consent; an Entra admin grants it on the app registration.

## Security / cost
- No secrets: the SPA uses delegated sign-in; no client secret is created. Data plane access is RBAC-controlled per user/group.
- The portal home page is reachable without sign-in, but lists nothing until the user signs in and holds the role.
- Cost: none (Free plan feature).

## Rollback / cleanup
Portal settings → **Access** → remove the Entra configuration; delete the app registration `apic-<prefix>-<suffix>-apic-aad`
(Entra ID → App registrations); remove the *Azure API Center Data Reader* assignments. Deleting the API center (doc 20) removes the
portal but **not** the app registration.

## References
- Set up the API Center portal: https://learn.microsoft.com/azure/api-center/set-up-api-center-portal
- Self-host the API Center portal: https://learn.microsoft.com/azure/api-center/self-host-api-center-portal
