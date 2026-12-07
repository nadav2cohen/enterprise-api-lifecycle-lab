# Enterprise Azure API Lifecycle Management & APIOps Lab

A reproducible, hands-on lab that shows how an enterprise can run an **API-first lifecycle** on Azure:
design → govern → build → deploy → publish → discover → secure → observe → version → retire.
It uses Azure-native services and Git-based automation in a SwaggerHub-like operating model.

| Layer | Technology |
|---|---|
| Sample backend | ASP.NET Core (.NET 10) **Orders API** on Azure App Service |
| Gateway | Azure API Management (DEV + simulated PROD) |
| API configuration as code | **APIOps CLI** (primary) and the original **APIOps Toolkit** (legacy/migration demo) |
| Catalog & discovery | Azure API Center + API Center portal |
| Infrastructure as code | Terraform (azurerm + azapi) |
| CI/CD | GitHub Actions with OIDC (workload identity federation) |
| Design governance | Spectral rulesets + oasdiff breaking-change detection |
| Observability | Log Analytics + Application Insights |

> **Status:** Phase 0 (planning). See [PROJECT-STATUS.md](PROJECT-STATUS.md).

## Start here
1. [Architecture](docs/01-Architecture.md)
2. [Prerequisites & installation](docs/02-Prerequisites-and-Installation.md)
3. [Customer implementation guide](docs/customer-guide/Customer-Implementation-Guide.md)
4. [Demo runbook](docs/21-Customer-Demo-Runbook.md)
5. [Cost estimate](docs/19-Cost-Estimation.md) · [Cleanup](docs/20-Cleanup.md)

## Configure for your own environment
```bash
cp config/lab.env.example config/lab.env   # git-ignored; fill in your tenant, subscription, GitHub owner, suffix
set -a; source config/lab.env; set +a
./scripts/prerequisites/check-environment.sh
./scripts/setup/verify-context.sh
```

## Repository layout
| Path | Content |
|---|---|
| `src/`, `tests/` | Orders API and tests |
| `openapi/` | Design-first OpenAPI definitions |
| `infrastructure/terraform/` | Bootstrap, modules, environments |
| `apim-artifacts/` | APIM configuration managed by APIOps |
| `apiops/` | APIOps Toolkit and CLI configuration, environment overrides |
| `api-center/` | Catalog metadata and registration scripts |
| `governance/` | Spectral rulesets and breaking-change config |
| `.github/workflows/` | CI/CD pipelines |
| `scripts/` | Prerequisites, setup, deployment, validation, cleanup |
| `docs/` | Customer documentation (Markdown is authoritative) |
| `evidence/` | Sanitized validation evidence |

## Security
No secrets, tokens, Terraform state or `*.tfvars` are committed. Pipelines authenticate with OIDC only.
