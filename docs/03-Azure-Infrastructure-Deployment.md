# 03 — Azure Infrastructure Deployment

> Status: **In progress.** §3.1 validated 2026-12-07. Terraform sections are added as they are implemented.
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
az storage account check-name --name stapilctfstate<suffix> --query nameAvailable
```
**Actual:** all reference names with suffix `nc01` available (journal J-0.8).
