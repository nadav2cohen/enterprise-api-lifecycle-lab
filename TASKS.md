# TASKS

Legend: `[x]` done (validated) · `[ ]` open · `[!]` blocked (reason) · `(A)` requires owner approval

## Phase 0 — Discovery and Planning
- [x] Inspect workstation, tools, versions, disk, env vars
- [x] Detect non-approved default CLI contexts; create isolated profiles
- [x] GitHub login + verify `nadav2cohen` ↔ <owner-personal-email>
- [x] Azure login + verify user, tenant domain, subscription
- [x] Read-only checks: RBAC, Entra role, providers, regions, name availability
- [x] Research APIOps Toolkit / CLI, APIM tiers, API Center, pricing, GitHub plan limits
- [x] Project skeleton, `.gitignore`, `config/lab.env(.example)`, scripts (check-environment, verify-context, sanitize)
- [x] CLAUDE.md, AGENTS.md, PROJECT-STATUS.md, TASKS.md, Implementation-Journal, ADRs, References
- [x] Architecture (01), Security/permissions (14), Cost (19), doc skeletons
- [x] Owner decision: public GitHub repository (ADR-010)
- [ ] (A) Owner approval: region/SKUs/cost, repo creation, tool installs, ApiCenter provider registration
- [ ] (A) Owner decision ADR-013 (commit e-mail)

## Phase 1 — Local tools
- [ ] (A) Install Terraform 1.17.x via `hashicorp/tap` (new tool, no upgrade of existing)
- [ ] (A) Install Pandoc (DOCX) + PDF engine
- [ ] Spectral CLI 6.17.1 + oasdiff 1.42.0 (project-local, pinned)
- [ ] APIOps CLI 1.0.5 (project-local `package.json` + lock)
- [ ] APIOps Toolkit v7.0.4 osx-arm64 binaries (downloaded to git-ignored folder, checksum recorded)
- [ ] `az extension add --name apic-extension` (pinned version)
- [ ] Windows PowerShell alternatives in docs/02

## Phase 2 — Git & GitHub
- [x] `git init -b main`, repo-level identity
- [ ] First local commit
- [ ] (A) Create private repo `enterprise-api-lifecycle-lab`, push
- [ ] Repo settings: Actions read-only token, CODEOWNERS, PR template, protection per ADR-010 option

## Phase 3 — Orders API
- [x] .NET 10 minimal API v1/v2, validation, ProblemDetails, correlation id, health, OpenAPI + Swagger UI, JSON logs, App Insights hook
- [x] Design-first contracts `openapi/orders-v1.yaml`, `orders-v2.yaml`
- [x] Unit, integration, contract tests (60/60) + local smoke test (19/19); samples in `demo/samples`
- [ ] Live tests for App Service/APIM in `tests/integration`, `tests/security` (Phases 6–11)

## Phase 4 — Terraform
- [ ] Bootstrap state storage script; modules (monitoring, app-service, apim, api-center, identity); env roots
- [ ] fmt/validate/plan

## Phase 5 — Azure deployment (A)
- [ ] Register Microsoft.ApiCenter; apply shared → dev → prod; validate; portal docs

## Phase 6 — App deployment
## Phase 7 — APIM bootstrap (Portal + CLI)
## Phase 8 — APIOps Toolkit (extract DEV → PR → publish PROD)
## Phase 9 — APIOps CLI (init, extract, compare, dry-run, publish, promote)
## Phase 10 — API Center + portal + APIM sync + design-only Payments API
## Phase 11 — Governance (Spectral, oasdiff) + policy fragments + security profiles
## Phase 12 — OIDC identities, workflows, environments/approvals
## Phase 13 — Versions/revisions, monitoring KQL, drift, rollback, retirement
## Phase 14 — 13 demo scenarios end-to-end, evidence, validation matrix
## Phase 15 — Final docs, diagrams export, DOCX/PDF, Hebrew summary
