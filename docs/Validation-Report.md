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
| 7 | Application runs in Azure | Not Tested | | | | | |
| 8 | APIM DEV operational | Not Tested | | | | | |
| 9 | APIM PROD operational | Not Tested | | | | | |
| 10 | Orders API accessible through APIM | Not Tested | | | | | |
| 11 | Repo contains all relevant code | Not Tested | | | | | |
| 12 | Terraform infrastructure reproducible | Not Tested | | | | | |
| 13 | GitHub OIDC authentication works | Not Tested | | | | | |
| 14 | Toolkit extraction works | Not Tested | | | | | |
| 15 | Toolkit publishing works | Not Tested | | | | | |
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
| 30 | API versioning demonstrated | Not Tested | | | | | |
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
