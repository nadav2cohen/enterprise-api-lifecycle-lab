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
| 9 | APIM PROD operational | Not Tested | Gateway status endpoint only (`/status-0123456789abcdef` → 200, J-4.7) | 2026-12-07 | Service up; no APIs yet by design (ADR-021) | | Full test after APIOps publish (Phases 8–9) |
| 10 | Orders API accessible through APIM | Passed (DEV) | `apim-smoke-test.sh dev`: v1/v2 list, CRUD round trip, 401 without key, direct backend 403 | 2026-12-08 | 16/16 checks | evidence/azure/phase-7/apim-dev-smoke-test.txt | PROD after Phases 8–9 |
| 11 | Repo contains all relevant code | Not Tested | | | | | |
| 12 | Terraform infrastructure reproducible | Not Tested | | | | | |
| 13 | GitHub OIDC authentication works | Passed | `app-deploy` run `47907626305` (`azure/login` with `id-gh-app-<env>`) | 2026-12-07 | DEV and PROD login ✓ after immutable-subject fix | Implementation-Journal J-6.2, ADR-020 | APIOps/Terraform identities tested in Phases 8–12 |
| 14 | Toolkit extraction works | Passed (local) | `toolkit.sh extract` with filter; `diff -r` after publish/re-extract | 2026-12-08 | 14 files; round trip identical | Implementation-Journal J-8.1 | CI run of `apiops-toolkit-extract` pending |
| 15 | Toolkit publishing works | Passed (DEV, local) | `toolkit.sh publish dev`; dry run DEV/PROD | 2026-12-08 | 12 PUTs, smoke 16/16; dry run non-mutating | Implementation-Journal J-8.1 | PROD publish via workflow (approval) pending |
| 16 | CLI extraction works | Not Tested | | | | | |
| 17 | CLI dry run works | Not Tested | | | | | |
| 18 | CLI publishing works | Not Tested | | | | | |
| 19 | Toolkit/CLI artifact compatibility evaluated | Not Tested | | | | | Known folder-name difference |
| 20 | API Center contains registered APIs | Not Tested | | | | | |
| 21 | Design-only API visible in API Center | Not Tested | | | | | |
| 22 | APIM→API Center sync verified | Not Tested | | | | | |
| 23 | API Center portal operational | Not Tested | | | | | |
| 24 | OpenAPI documentation accessible | Not Tested | Locally: /openapi/v1.json, /openapi/v2.json, /swagger return 200 | 2026-12-07 | Local only | evidence/local/phase3-smoke-test.txt | Pending API Center portal / APIM developer portal |
| 25 | Governance passes for compliant spec | Not Tested | | | | | |
| 26 | Governance fails for noncompliant spec | Not Tested | | | | | |
| 27 | API security policies enforced | Not Tested | | | | | |
| 28 | Reusable policy fragments demonstrated | Not Tested | | | | | |
| 29 | Rate limiting demonstrated | Not Tested | | | | | |
| 30 | API versioning demonstrated | Not Tested | Partial: `/orders/v1` and `/orders/v2` via version set `orders` return 200 | 2026-12-08 | Segment versioning works in DEV | evidence/azure/phase-7/apim-dev-smoke-test.txt | Revisions + retirement in Phase 13 |
| 31 | Environment promotion demonstrated | Not Tested | | | | | |
| 32 | Drift detection demonstrated | Not Tested | | | | | |
| 33 | Rollback demonstrated | Not Tested | | | | | |
| 34 | Monitoring verified | Not Tested | | | | | |
| 35 | Customer demo runbook complete | Not Tested | | | | | |
| 36 | Customer implementation guide complete | Not Tested | | | | | |
| 37 | DOCX and PDF generated | Not Tested | | | | | |
| 38 | Secrets excluded from Git and docs | Not Tested | | | | | |
| 39 | Customer docs use generic placeholders | Not Tested | | | | | |
| 40 | Infrastructure & repo match documentation | Not Tested | | | | | |
