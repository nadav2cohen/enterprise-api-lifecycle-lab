# 01 — Architecture

> Status: **Proposed (Phase 0)**. Diagrams are rendered by GitHub/VS Code Mermaid; SVG/PNG exports are generated in Phase 15.
> Placeholders: `<suffix>` = short unique naming suffix, `<region>` = Azure region (reference build: `westeurope`).

## 1.1 Solution overview

The lab implements an API lifecycle platform with Azure services and Git-based automation:

| Concern | Product | Responsibility |
|---|---|---|
| Source of truth | GitHub (private repo) | Code, OpenAPI specs, APIM artifacts, Terraform, workflows, docs |
| Automation | GitHub Actions + OIDC | Build, lint, test, deploy, promote, detect drift |
| Infrastructure | Terraform (azurerm + azapi) | Azure resources, identities, RBAC, diagnostics |
| API config deployment | APIOps CLI (primary), APIOps Toolkit (legacy demo) | Extract/publish APIM configuration |
| Runtime gateway | Azure API Management (DEV, simulated PROD) | Security, policies, rate limiting, versioning, routing |
| Backend | Azure App Service (Linux, .NET 10) | Orders API |
| Catalog / design governance | Azure API Center + API Center portal | Inventory, metadata, lifecycle stage, discovery, linting reports |
| Design-time governance (blocking) | Spectral + oasdiff in CI | Lint rules and breaking-change detection that block merges |
| Observability | Log Analytics + Application Insights | Gateway & app telemetry, KQL |
| Identity | Microsoft Entra ID | JWT issuer, workload identities, portal sign-in |

## 1.2 High-level solution architecture

```mermaid
flowchart TB
  dev["Developer<br/>VS Code · Git · Azure CLI"]
  subgraph gh["GitHub (private repository)"]
    repo["main + feature branches<br/>src · openapi · apim-artifacts · terraform"]
    pr["Pull requests<br/>CODEOWNERS review"]
    subgraph gha["GitHub Actions"]
      ci["CI: build · test · Spectral · oasdiff"]
      apiops["APIOps CLI / Toolkit<br/>extract · publish"]
      tf["Terraform plan/apply"]
    end
  end
  entra["Microsoft Entra ID<br/>OIDC federation · JWT issuer"]
  subgraph az["Azure subscription — West Europe (App Service: Sweden Central, ADR-019)"]
    subgraph tfstate["rg-api-lifecycle-tfstate"]
      st["Storage: Terraform state<br/>CI identities (Terraform)"]
    end
    subgraph shared["rg-api-lifecycle-shared"]
      apic["API Center (Free)<br/>+ API Center portal"]
      law["Log Analytics + App Insights"]
      asp["App Service plan B1 (Linux, Sweden Central)"]
    end
    subgraph devrg["rg-api-lifecycle-dev"]
      apimd["APIM DEV (Developer)"]
      appd["App Service: Orders API DEV (Sweden Central)"]
    end
    subgraph prodrg["rg-api-lifecycle-prod"]
      apimp["APIM PROD (Developer, simulated)"]
      appp["App Service: Orders API PROD (Sweden Central)"]
    end
  end
  dev -->|push / PR| repo --> pr --> ci
  gha -.->|OIDC token exchange| entra
  tf -->|ARM| az
  apiops -->|ARM: config| apimd
  apiops -->|ARM: config, after approval| apimp
  apimd -->|runtime| appd
  apimp -->|runtime| appp
  apimp -. "catalog sync (control plane)" .-> apic
  ci -. "design-time registration" .-> apic
  apimd & apimp & appd & appp -. telemetry .-> law
```

Legend: solid arrows into APIM/App Service from Actions = deployment (control plane); APIM→App Service = runtime traffic;
dotted = control-plane metadata/telemetry. **API Center is never on the runtime request path.**

## 1.3 Azure infrastructure (proposed inventory)

| Resource group | Resource | Name (reference) | SKU / tier | Owner |
|---|---|---|---|---|
| `rg-api-lifecycle-tfstate` | Storage account (TF state) | `stapilitfstate<suffix>` | Standard LRS, Entra ID auth only, versioning, soft delete | Bootstrap script (ADR-014) |
| | User-assigned identities (Terraform CI) | `id-gh-infra-<suffix>`, `id-gh-infra-plan-<suffix>` | — | Bootstrap script (ADR-015) |
| `rg-api-lifecycle-shared` | Log Analytics workspace | `law-api-lifecycle-<suffix>` | PerGB2018, 30-day retention | Terraform |
| | App Service plan | `asp-api-lifecycle-<suffix>` | Linux B1 | Terraform |
| | API Center | `apic-api-lifecycle-<suffix>` | Free | Terraform (azapi) |
| | Key Vault (optional, RBAC mode) | `kv-api-lifecycle-<suffix>` | Standard | Terraform (only if a secret is needed) |
| `rg-api-lifecycle-dev` | API Management | `apim-api-lifecycle-dev-<suffix>` | Developer (1 unit) | Terraform (service) / APIOps (config) |
| | Web app | `app-orders-api-dev-<suffix>` | on shared B1 plan | Terraform (infra) / app workflow (code) |
| | Application Insights (workspace-based) | `appi-orders-api-dev-<suffix>` | — | Terraform |
| | User-assigned identities (app deploy, APIOps) | `id-gh-app-dev-<suffix>`, `id-gh-apiops-dev-<suffix>` | — | Terraform |
| `rg-api-lifecycle-prod` | API Management | `apim-api-lifecycle-prod-<suffix>` | Developer (simulated PROD) | Terraform / APIOps |
| | Web app | `app-orders-api-prod-<suffix>` | on shared B1 plan | Terraform / app workflow |
| | Application Insights (workspace-based) | `appi-orders-api-prod-<suffix>` | — | Terraform |
| | User-assigned identities (app deploy, APIOps) | `id-gh-app-prod-<suffix>`, `id-gh-apiops-prod-<suffix>` | — | Terraform |
| Entra ID | App registration (Orders API audience for JWT) | `Orders API (lab)` | — | Terraform (azuread) or CLI |
| | App registration (API Center portal) | `<apic-name>-apic-aad` | — | Portal "Configure Entra ID" |

Tags on every resource: `project=enterprise-api-lifecycle-lab`, `environment=shared|dev|prod`, `owner=<owner>`,
`purpose=api-lifecycle-demo`, `cost-class=lab`, `managed-by=terraform`.

## 1.4 Runtime request flow

```mermaid
sequenceDiagram
  autonumber
  participant C as Client app
  participant E as Entra ID
  participant G as APIM gateway
  participant B as App Service (Orders API)
  participant M as App Insights / Log Analytics
  C->>E: Acquire token (client credentials) for Orders API audience
  E-->>C: JWT access token
  C->>G: GET /orders/v1/orders<br/>Authorization: Bearer · Ocp-Apim-Subscription-Key
  G->>G: Global policy → product → API → operation (fragments: correlation-id, jwt, rate-limit, cors)
  alt invalid key / token / over limit
    G-->>C: 401 / 403 / 429 (standard error body + x-correlation-id)
  else allowed
    G->>B: Forward (backend entity, x-correlation-id)
    B-->>G: 200 JSON
    G-->>C: 200 JSON + standard response headers
  end
  G-)M: Gateway logs (resource-specific tables)
  B-)M: Request telemetry (same correlation id)
```

## 1.5 Ownership boundary (control plane)

```mermaid
flowchart LR
  subgraph TF["Terraform"]
    t1[Resource groups]; t2[APIM service + logger + diag settings]; t3[App Service plan/apps]
    t4[API Center service, environments, metadata schemas]; t5[Identities, federated creds, RBAC]; t6[LAW / App Insights]
  end
  subgraph AO["APIOps (CLI primary)"]
    a1[APIs + specs]; a2[Policies: global/product/API/operation]; a3[Policy fragments]
    a4[Products]; a5[Named values]; a6[Backends]; a7[Version sets]; a8[API diagnostics]
  end
  subgraph APP["Application workflow"]
    p1[Orders API build + zip deploy]
  end
  subgraph CAT["Catalog"]
    c1[Design-stage APIs from Git → API Center]
    c2[APIM PROD → API Center sync]
  end
```

Other architecture diagrams (CI/CD, Toolkit, CLI, promotion, rollback, Backstage) are added in later phases.

## 1.6 Minimum-cost lab vs recommended enterprise architecture

| Aspect | Minimum-cost lab (this build) | Recommended enterprise |
|---|---|---|
| APIM | 2 × Developer (no SLA) | Standard v2 / Premium (v2) per environment, zones, multi-region for Premium |
| Network | Public endpoints; backend IP allow-list | VNet injection/integration, private endpoints, private DNS, App Gateway/WAF or Front Door |
| Backend | Shared Linux B1 plan, two apps | Separate plans per environment, P-series, autoscale, deployment slots |
| API Center | Free (1 linked source, 10 analyses/day) | Standard (free when linked to Standard/Premium APIM), semantic search, 5 sources |
| Secrets | Named values from Key Vault only if required | Key Vault references for every secret; managed identity everywhere |
| GitHub | See ADR-010 | GitHub Enterprise Cloud: rulesets, environment required reviewers, secret scanning/push protection |
| Monitoring | LAW 30-day retention | Retention per policy, alerts, workbooks, Sentinel / Defender for APIs |
