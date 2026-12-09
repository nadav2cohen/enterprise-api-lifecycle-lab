# Validation Report

Statuses: **Passed** · **Failed** · **Blocked** · **Not Tested** · **Not Applicable**. A criterion is never marked Passed without actual validation.

| # | Acceptance criterion | Status | Validation method | Date | Actual result | Evidence | Limitations / follow-up |
|---|---|---|---|---|---|---|---|
| 1 | Approved Azure account verified | Passed | `az ad signed-in-user show` | 2026-12-07 | Expected UPN | evidence/phase-0/azure-account-verification.md | |
| 2 | Approved Azure tenant verified | Passed | `az account show`, Graph `/organization` verified domains | 2026-12-07 | Tenant domain matched | same | |
| 3 | Approved Azure subscription verified | Passed | `az account list --all` | 2026-12-07 | Single subscription, Owner | same | |
| 4 | Approved GitHub account verified | Passed | `gh api user`, `gh api user/emails` | 2026-12-07 | `nadav2cohen`, email primary+verified | evidence/phase-0/github-account-verification.md | Plan Free — ADR-010 |
| 5 | Private GitHub repo created under correct owner | Not Tested | | | | | Awaiting approval |
| 6 | Application runs locally | Passed | `local-smoke-test.sh` (19 checks) + `dotnet test` (60 unit/integration/contract tests) | 2026-12-07 | 19/19 and 60/60 passed | evidence/local/phase3-smoke-test.txt, evidence/local/phase3-test-results.txt | In-memory data only |
| 7 | Application runs in Azure | Passed | `deploy-app.sh` + `app-deploy` run `47907626305`; `HealthCheckStatus` metric; `/health` | 2026-12-07 | DEV and PROD `HealthCheckStatus = 100`, `/health` 200 `Healthy` | Implementation-Journal J-6.1, J-6.2 | |
| 8 | APIM DEV operational | Passed | `apim-smoke-test.sh dev` | 2026-12-08 | 16/16 checks | evidence/azure/phase-7/apim-dev-smoke-test.txt | |
| 9 | APIM PROD operational | Passed | `READ_ONLY=true apim-smoke-test.sh prod` (local + workflow) | 2026-12-08 | 13/13 | Implementation-Journal J-8.1 | |
| 10 | Orders API accessible through APIM | Passed | `apim-smoke-test.sh dev`: v1/v2 list, CRUD round trip, 401 without key, direct backend 403 | 2026-12-08 | 16/16 checks | evidence/azure/phase-7/apim-dev-smoke-test.txt | PROD after Phases 8–9 |
| 11 | Repo contains all relevant code | Not Tested | | | | | |
| 12 | Terraform infrastructure reproducible | Not Tested | | | | | |
| 13 | GitHub OIDC authentication works | Passed | `app-deploy` run `47907626305` (`azure/login` with `id-gh-app-<env>`) | 2026-12-07 | DEV and PROD login ✓ after immutable-subject fix | Implementation-Journal J-6.2, ADR-020 | APIOps/Terraform identities tested in Phases 8–12 |
| 14 | Toolkit extraction works | Passed | local `toolkit.sh extract`; workflow `apiops-toolkit-extract` run `48014728045` | 2026-12-08 | 14 files, round trip identical; CI extract captured a portal-style change as a 1-file diff | Implementation-Journal J-8.1 | PR creation by Actions disabled (compare link) |
| 15 | Toolkit publishing works | Passed | workflow `apiops-toolkit-publish` run `48013853696` (dev → approved prod) | 2026-12-08 | 12 artifacts per env; PROD overrides verified; smoke dev 16/16, prod 13/13 (read-only) | Implementation-Journal J-8.1 | |
| 16 | CLI extraction works | Passed | `cli.sh extract` locally; workflow `apiops-cli-extract` run `48031244618` | 2026-12-08 | 23 resources, no absolute IDs; CI extract → 1-file PR (churn suppressed) | Implementation-Journal J-9.1, J-9.2 | PR creation by Actions disabled (compare link) |
| 17 | CLI dry run works | Passed | `cli.sh publish dev|prod --dry-run`, incremental dry runs | 2026-12-08 | DEV/PROD `15 creates/updates, 7 patches, 0 deletes` | Implementation-Journal J-9.1 | |
| 18 | CLI publishing works | Passed | workflow `apiops-cli-publish` run `48024538024` (dev → approved prod) | 2026-12-08 | DEV/PROD contract intact (828-line spec), PROD overrides verified, smoke 16/16 and 13/13 | Implementation-Journal J-9.1, J-9.2 | |
| 19 | Toolkit/CLI artifact compatibility evaluated | Passed | file-tree/JSON/spec/policy comparison; CLI dry run of Toolkit tree | 2026-12-08 | specs and policies identical; CLI skips Toolkit version sets and product links | docs/22-APIOps-Toolkit-vs-CLI.md | Not interchangeable — re-extract to migrate |
| 20 | API Center contains registered APIs | Passed | `az apic api list`; spec export + diff | 2026-12-08 | `payments-api` (design, from Git) and Orders API v1/v2 (production, synced); sample `swagger-petstore` removed | Implementation-Journal J-10.1, doc 09 | Inventory linted with `api-style.yaml` (J-11.3): Orders runtime specs carry invalid APIM-generated examples |
| 21 | Design-only API visible in API Center | Passed | `register-design-apis.sh` (×3, idempotent); `az apic api show`; spec round trip | 2026-12-08 | stage `design`, 3 custom properties, spec identical to Git | Implementation-Journal J-10.1 | Portal view after doc 10 Step 2 |
| 22 | APIM→API Center sync verified | Passed | Terraform `apiSources/apim-prod`; `az apic api list`, deployments, spec export | 2026-12-08 | Orders v1/v2 in `production`, deployed to `prod`, OpenAPI imported | Implementation-Journal J-10.1 | `linkState` stays `syncing`; APIM blade does not show the link |
| 23 | API Center portal operational | Passed | doc 10 Step 3: portal URL, app registration, RBAC, anonymous view, signed-in view (owner, lab account) | 2026-12-08 | Published (200); anonymous: "Sign in required"; signed in: Orders API + Payments API listed | evidence/azure/phase-10/api-center-portal-signed-in.png, Implementation-Journal J-10.1 #15–16 | Synced Orders card has no summary (cosmetic) |
| 24 | OpenAPI documentation accessible | Not Tested | Locally: /openapi/v1.json, /openapi/v2.json, /swagger return 200 | 2026-12-07 | Local only | evidence/local/phase3-smoke-test.txt | Pending API Center portal / APIM developer portal |
| 25 | Governance passes for compliant spec | Passed | `npm run lint:openapi`; `check-breaking.sh` (no change); `test-ruleset.sh` | 2026-12-08 | 3 contracts: 0 errors, 0 warnings; gate `PASS` ×3 | Implementation-Journal J-11.1, doc 11 | CI: run 48070613775 ✓ |
| 26 | Governance fails for noncompliant spec | Passed | negative fixtures (self-test, local + CI); demo PR #25 removing a v1 operation | 2026-12-08 | fixtures fail with exactly the expected codes; PR #25 run `48070796602` failed at the breaking-change gate with a file annotation | Implementation-Journal J-11.1, doc 11 | Required status check of `protect-main` since 2026-12-08 |
| 27 | API security policies enforced | Passed | `apim-smoke-test.sh` in `apiops-cli-publish` run `48259636950`; read-only token test; cross-environment token | 2026-12-09 | key + Entra token required (401 problem+json) in DEV and PROD; PROD read-only identity: create → 403; DEV token in PROD → 401 `Audience is not valid` | Implementation-Journal J-11.2, doc 12 | |
| 28 | Reusable policy fragments demonstrated | Passed | 5 fragments published by APIOps to DEV and PROD; global + product policies include them; extract round trip | 2026-12-09 | `include-fragment` in global and product scope; round trip identical | Implementation-Journal J-11.2, doc 12 | |
| 29 | Rate limiting demonstrated | Passed | smoke burst on subscription `orders-dev-ratelimit` (local + CI) | 2026-12-09 | 429 at call 61–62 of 60/60 s, problem+json, `Retry-After` | Implementation-Journal J-11.2 | Policy identical in PROD; not exercised there (read-only smoke) |
| 30 | API versioning demonstrated | Not Tested | Partial: `/orders/v1` and `/orders/v2` via version set `orders` return 200 | 2026-12-08 | Segment versioning works in DEV | evidence/azure/phase-7/apim-dev-smoke-test.txt | Revisions + retirement in Phase 13 |
| 31 | Environment promotion demonstrated | Passed | Toolkit (J-8.1) and CLI (J-9.2): DEV → approved PROD with overrides | 2026-12-08 | PROD backends/serviceUrl point to the PROD web app | Implementation-Journal J-8.1, J-9.2 | |
| 32 | Drift detection demonstrated | Not Tested | | | | | |
| 33 | Rollback demonstrated | Not Tested | | | | | |
| 34 | Monitoring verified | Not Tested | | | | | |
| 35 | Customer demo runbook complete | Not Tested | | | | | |
| 36 | Customer implementation guide complete | Not Tested | | | | | |
| 37 | DOCX and PDF generated | Not Tested | | | | | |
| 38 | Secrets excluded from Git and docs | Not Tested | | | | | |
| 39 | Customer docs use generic placeholders | Not Tested | | | | | |
| 40 | Infrastructure & repo match documentation | Not Tested | | | | | |
