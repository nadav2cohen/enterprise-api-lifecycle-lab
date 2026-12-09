# Deployment Inventory

> Status: **In progress** — actual Azure/GitHub resources created so far (detailed steps: docs 03 and 04).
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

## Azure resources (actual, 2026-12-07)
| Resource | Type | Resource group | Created by | Cost |
|---|---|---|---|---|
| `rg-api-lifecycle-tfstate`, `-shared`, `-dev`, `-prod` | Resource groups | — | bootstrap script | free |
| `stapilitfstate<suffix>` + container `tfstate` | Storage account (StorageV2, LRS) | tfstate | bootstrap script | < $1/month |
| `id-gh-infra-<suffix>`, `id-gh-infra-plan-<suffix>` | User-assigned identities + federated credentials | tfstate | bootstrap script | free |
| 11 role assignments | RBAC (RG / storage scope) | — | bootstrap script | free |

Network exception (owner, temporary): state account `publicNetworkAccess=Enabled`, `defaultAction=Deny`, one workstation IP rule,
tag `SecurityControl=Ignore` (doc 03 §3.2.3).

## Created by Terraform (actual, 2026-12-07)
| Resource | Type | Resource group | Region | Cost |
|---|---|---|---|---|
| `law-api-lifecycle-<suffix>` | Log Analytics (PerGB2018, 30 d, 1 GB/day cap) | shared | West Europe | usage-based |
| `asp-api-lifecycle-<suffix>` | App Service plan B1 Linux | shared | **Sweden Central** (ADR-019) | ~$13/month |
| `apic-api-lifecycle-<suffix>` + environments `dev`, `prod` + 3 metadata schemas | API Center (Free) | shared | West Europe | free |
| `apim-api-lifecycle-{dev,prod}-<suffix>` + logger + diagnostic + diag setting | APIM Developer_1 | dev / prod | West Europe | ~$48/month each |
| `appi-orders-api-{dev,prod}-<suffix>` | Application Insights (workspace-based) | dev / prod | West Europe | usage-based |
| `app-orders-api-{dev,prod}-<suffix>` + diag setting | Linux web app (.NET 10, APIM-only inbound) | dev / prod | **Sweden Central** | on the plan |
| `id-gh-app-{env}-<suffix>`, `id-gh-apiops-{env}-<suffix>` + federated credentials + role assignments | UAMIs (ADR-018) | dev / prod | West Europe | free |

Totals: shared 8 · dev 13 · prod 13 resources. Drift check: `No changes` ×3. Evidence: `evidence/azure/terraform/`.

## APIM DEV child configuration (actual, 2026-12-08, Phase 7 — `scripts/apim/bootstrap-apim-dev.sh`, doc 06)
| Entity | IDs | Notes |
|---|---|---|
| Backends | `orders-api-v1`, `orders-api-v2` | → DEV web app `/api/v1`, `/api/v2` |
| Version set | `orders` | Segment scheme |
| APIs | `orders-v1` (5 operations), `orders-v2` (2 operations) | path `orders`, HTTPS, subscription required |
| Policies | global (correlation id), `orders-v1`, `orders-v2` (`set-backend-service`) | |
| Product | `orders` | published, subscription required, both APIs |
| Subscription | `orders-dev-smoke` | smoke tests only; keys never stored |

APIM PROD: no APIs/products by design (ADR-021) until APIOps publish (Phases 8–9). Cost impact: none.

## API Center content (actual, 2026-12-08, Phase 10 — doc 09, ADR-023)
| Entity | Created by | Notes |
|---|---|---|
| Role assignment *API Management Service Reader Role* on APIM PROD → API center system identity | Terraform (`module.api_center`) | read-only |
| Integration `apim-prod` (`apiSources`, `2024-06-01-preview`) → environment `prod`, stage `production` | Terraform | Free plan: the single allowed source |
| Orders API, versions `v1`/`v2`, deployments to `prod` | integration (sync from APIM PROD) | generated numeric IDs |
| `payments-api`, version `v1-0`, definition `openapi` (stage `design`) | `api-center/scripts/register-design-apis.sh` | from `openapi/payments-v1.yaml` |
| ~~`swagger-petstore`~~ | auto-created sample | **deleted** 2026-12-08 (owner approval) |
| Portal Entra app registration `apic-<prefix>-<suffix>-apic-aad` | owner, Azure portal (doc 10) | *pending* |

Cost impact: none (API Center Free plan).

## Security profile (actual, 2026-12-09, Phase 11b — doc 12, ADR-025)
| Entity | Where | Created by | Notes |
|---|---|---|---|
| `orders-api-dev-<suffix>`, `orders-api-prod-<suffix>` + service principals | Entra ID | `scripts/setup/entra-orders-api.sh` | no credentials; assignment required |
| App role assignments | Entra ID | same | administrator Read+Write (dev, prod); `id-gh-apiops-dev` Read+Write; `id-gh-apiops-prod` Read |
| Named values `entra-tenant-id`, `orders-api-client-id`; 5 policy fragments; product `orders` policy; global policy | APIM DEV and PROD | APIOps CLI (`apiops-cli-publish`) | per-environment values via overrides |
| Subscription `orders-dev-ratelimit` | APIM DEV | smoke test | operational, never promoted |
| GitHub Environment variable `ORDERS_API_CLIENT_ID` | `dev`, `prod` | `gh variable set` | identifier, not a secret |

Cost impact: none.

## GitHub resources (actual)
Public repository `<owner>/enterprise-api-lifecycle-lab`; ruleset `protect-main`; environments `dev`, `prod` (required reviewer);
secret scanning + push protection; Dependabot (doc 04).
