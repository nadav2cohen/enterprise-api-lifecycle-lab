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
- [x] (A) Owner approval: region/SKUs/cost, repo creation, tool installs, ApiCenter provider registration (2026-12-07 13:54)
- [x] (A) Owner decision ADR-013 (commit e-mail) → no-reply

## Phase 1 — Local tools
- [x] (A) Install Terraform 1.17.3 (official signed binary in ~/.local/bin; brew blocked by CLT version — journal J-1.3)
- [~] (A) Install Pandoc (DOCX) — done (3.14); PDF engine pending
- [x] Spectral CLI 6.17.1 + oasdiff 1.42.0 (project-local, pinned; J-5.1)
- [x] APIOps CLI 1.0.5 (project-local `package.json` + lock)
- [x] APIOps Toolkit v7.0.4 osx-arm64 binaries (downloaded to git-ignored folder, checksum recorded)
- [x] `az extension add --name apic-extension` (stable 1.1.0)
- [x] Windows PowerShell alternatives in docs/02 (not reproduced on Windows)

## Phase 2 — Git & GitHub
- [x] `git init -b main`, repo-level identity
- [x] First local commit
- [x] (A) Create **public** repo `enterprise-api-lifecycle-lab`, push (ADR-010)
- [x] Repo settings: Actions read-only token, ruleset `protect-main`, environments dev/prod, secret scanning

## Phase 3 — Orders API
- [x] .NET 10 minimal API v1/v2, validation, ProblemDetails, correlation id, health, OpenAPI + Swagger UI, JSON logs, App Insights hook
- [x] Design-first contracts `openapi/orders-v1.yaml`, `orders-v2.yaml`
- [x] Unit, integration, contract tests (60/60) + local smoke test (19/19); samples in `demo/samples`
- [ ] Live tests for App Service/APIM in `tests/integration`, `tests/security` (Phases 6–11)

## Phase 4 — Terraform
- [x] Bootstrap script applied (RGs, state storage, Terraform CI identities, RBAC) — tenant policy issue resolved by owner (J-4.2/4.3)
- [x] Modules (naming, monitoring, web-app, apim, api-center, github-oidc-identity, environment); roots shared/dev/prod
- [x] fmt/validate/plan (shared 8, dev 13, prod 13 to add)
- [x] (A) Owner review of plans → apply shared, dev, prod (approved 14:47; App Service moved to Sweden Central, ADR-019)
- [ ] (A) Decide state-backend network access for GitHub-hosted runners (before Phase 12)

## Phase 5 — Azure deployment (A)
- [x] Register Microsoft.ApiCenter
- [x] Apply shared → dev → prod; drift check `No changes` ×3; smoke 403/200 (J-4.7)
- [ ] Portal navigation docs/screenshots for the deployed resources

## Phase 6 — App deployment
- [x] `scripts/deployment/deploy-app.sh` (zip deploy, verify via `HealthCheckStatus` metric; J-6.1)
- [x] Manual deploy DEV + PROD → `HealthCheckStatus = 100` both
- [x] `app-deploy` workflow (build once → dev → prod with required reviewer) + GitHub environment variables
- [x] Terraform: Monitoring Reader for `id-gh-app-<env>` — applied dev + prod; drift `No changes` ×3
- [x] (A) Re-run bootstrap to add Monitoring Reader to the ABAC allow-list (ADR-016)
- [x] First `app-deploy` run after merge (DEV automatic, PROD approval in GitHub) — run `47907626305`, OIDC immutable subject fix (ADR-020, J-6.2)
- [ ] Resolve portal-added workstation IP on both web apps' access restrictions (drift, J-6.2 #9) — owner: keep for now (2026-12-07); revisit before Phase 7 APIM tests
## Phase 7 — APIM bootstrap (Portal + CLI)
- [x] Scope: DEV only, PROD via APIOps (ADR-021)
- [x] `scripts/apim/bootstrap-apim-dev.sh` + policies (`scripts/apim/bootstrap/policies`) — applied to DEV, re-run idempotent (J-7.1)
- [x] `scripts/validation/apim-smoke-test.sh` — DEV 16/16
- [x] Doc 06 (CLI path, portal path, validation, rollback), inventory, validation report
- [ ] Portal walkthrough screenshots (doc 06 Step 3) — owner or agent with browser session
## Phase 8 — APIOps Toolkit (extract DEV → PR → publish PROD)
- [x] Extractor filter, PROD overrides, `scripts/apiops/toolkit.sh` (J-8.1)
- [x] Local extract → publish DEV → re-extract identical; dry runs DEV/PROD non-mutating
- [x] Workflows `apiops-toolkit-extract`, `apiops-toolkit-publish`; GitHub env variables; actionlint clean
- [x] Merge PR → `publish (dev)` → owner approves `publish (prod)` → PROD smoke (read-only) — run `48013853696` (re-run after key-propagation fix)
- [x] Run `apiops-toolkit-extract` in CI (product description change) → PR #16
- [x] Merge PR #16 → publish DEV → approve PROD (completes the brownfield loop) — run `48015091265`
- [ ] Owner: decide on the "Allow GitHub Actions to create and approve pull requests" setting
## Phase 9 — APIOps CLI (init, extract, compare, dry-run, publish, promote)
- [x] `apiops init` evaluated (scratch repo); hardened workflows instead (doc 08 Step 1)
- [x] Filter, normalization, overrides, `scripts/apiops/cli.sh` — design decisions tested on DEV (J-9.1, ADR-022)
- [x] Extract → `apim-artifacts`; dry runs DEV/PROD; full publish DEV; Toolkit vs CLI comparison (doc 22)
- [x] Workflows `apiops-cli-extract`, `apiops-cli-publish`; Toolkit publish manual-only; actionlint clean
- [x] Merge → `apiops-cli-publish` DEV → owner approves PROD (promotion with the CLI) — run `48024538024` after Reader fix (J-9.2)
- [x] Schema-ID churn suppression at extract (J-9.2)
- [x] CLI extract → PR loop in CI — PR #21 → run `48031562709` (approved PROD)
## Phase 10 — API Center + portal + APIM sync + design-only Payments API
- [x] Design-first contract `openapi/payments-v1.yaml` (spectral:oas clean)
- [x] `api-center/metadata/design-apis.json` + `register-design-apis.sh` — Payments API in stage `design`, metadata, spec round trip (J-10.1)
- [x] (A) APIM PROD → API Center integration via Terraform (role + `apiSources`) — Orders v1/v2 synced as `production` (J-10.1)
- [x] (A) Delete auto-created sample API `swagger-petstore`
- [x] (A) Apply targeted shared plan: environment `dev` `server.type` → `azure-api-management` — applied, `No changes` (J-10.1 #14)
- [x] (A) Owner: configure portal Entra ID sign-in in the Azure portal (doc 10 Step 2) — published, Entra-only (J-10.1 #15)
- [x] Owner: sign in to the portal with the lab account — both APIs listed (J-10.1 #16)
- [x] Portal screenshot `evidence/azure/phase-10/api-center-portal-signed-in.png`
## Phase 11 — Governance (Spectral, oasdiff) + policy fragments + security profiles
- [x] 11a Spectral lab ruleset + negative fixtures + self-test (`npm run lint:openapi` works)
- [x] 11a oasdiff stage-aware breaking-change gate + exceptions file
- [x] 11a Workflow `api-governance` (every PR, no credentials); actionlint clean
- [x] 11a CI run green on PR #24 (`48070613775`); demo PR #25 with a breaking change failed (`48070796602`), closed
- [x] (A) 11a `api-governance` is a required status check of `protect-main` (J-11.1 #14); PR #24 merged
- [x] (A) 11a `orders-v2.yaml` `x-lifecycle-stage` → `production` (owner approved)
- [x] (A) 11b Entra apps `orders-api-<env>-<suffix>` + app role assignments (`scripts/setup/entra-orders-api.sh`)
- [x] 11b Fragments, named values (per-environment), product security profile; DEV publish + smoke 24/24 + round trip (J-11.2)
- [x] (A) 11b PR #27 → CI DEV → owner-approved PROD; smoke fix PR #28; run `48259636950` DEV 24/24, PROD 19/19 (J-11.2)
- [x] 11c Ruleset split `api-style.yaml` ⊂ `.spectral.yaml` (ADR-026); `lint-apic-inventory.sh` (Payments 0, Orders v1 5 / v2 2 errors)
- [!] 11c Deploy `api-style.yaml` to the API Center analysis profile — blocked: service defect (BOM on inline import, zip rejected; J-11.3)
- [ ] (A) Fix APIM-generated invalid examples: add examples to `openapi/orders-v{1,2}.yaml`, re-import to APIM DEV, extract, publish
## Phase 12 — OIDC identities, workflows, environments/approvals
## Phase 13 — Versions/revisions, monitoring KQL, drift, rollback, retirement
## Phase 14 — 13 demo scenarios end-to-end, evidence, validation matrix
## Phase 15 — Final docs, diagrams export, DOCX/PDF, Hebrew summary
