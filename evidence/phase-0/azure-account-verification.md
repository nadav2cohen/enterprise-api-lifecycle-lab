# Azure account verification — 2026-12-07 (Phase 0)

Command context: `export AZURE_CONFIG_DIR=~/.azure-apilab` (isolated Azure CLI profile).
Login: `az login --tenant <tenant-domain> --use-device-code` (browser flow did not complete; device code succeeded).

| Check | Command | Actual result |
|---|---|---|
| Signed-in user | `az ad signed-in-user show` | `admin@<tenant-domain>` (<admin-display-name>) |
| Tenant | `az account show --query tenantId` + Graph `/organization` | Tenant ID `<tenant-id>`, verified domain `<tenant-domain>` (display name "Contoso") |
| Subscriptions | `az account list --all -o table` | Exactly **one**: `<subscription-name>` (`<subscription-id>`), Enabled |
| Subscription RBAC | `az role assignment list --assignee <oid> --all --include-inherited` | Owner (subscription + tenant root MG), User Access Administrator (/) |
| Entra role | Graph `/me/memberOf/microsoft.graph.directoryRole` | Global Administrator |
| Spending limit | ARM `subscriptions/<id>` | Off (quotaId Internal_2014-09-01) |
| Existing resources | `az group list`, `az resource list` | 28 RGs / 220 resources pre-exist (other projects). **No** `rg-api-lifecycle-*` groups. Lab will not touch them. |

## Resource provider registration
| Provider | State |
|---|---|
| Microsoft.ApiManagement | Registered |
| **Microsoft.ApiCenter** | **NotRegistered** → must register before deployment |
| Microsoft.Web, OperationalInsights, Insights, Storage, KeyVault, ManagedIdentity | Registered |

## Regional availability (from `az provider show`, 2026-12-07)
| Service | West Europe | Israel Central |
|---|---|---|
| API Management (service) | Yes | Yes |
| App Service (sites) | Yes | Yes |
| **API Center (services)** | **Yes** | **No** |

API Center supported regions returned: East US, Central US, East US 2, West Europe, UK South, Central India,
Australia East, France Central, Sweden Central, Canada Central, East Asia.

Name availability sample: `apim-api-lifecycle-dev-nc01` → available.

Status: **Passed** (identity, tenant, subscription). Note: browser-based `az login` was not completed by the user within the timeout; device-code flow was used instead.
