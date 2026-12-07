# CLAUDE.md — Persistent Project Instructions

> Read this file first in every new agent session, then `PROJECT-STATUS.md`, `TASKS.md`,
> `docs/Implementation-Journal.md`, `docs/Architecture-Decisions.md`, `docs/Validation-Report.md`.

## Mission

Build, deploy, validate and document an enterprise-oriented **Azure API Lifecycle Management & APIOps
hands-on lab** (Orders API on App Service, APIM DEV + simulated PROD, API Center + portal, APIOps Toolkit,
APIOps CLI, Terraform, GitHub Actions with OIDC, Spectral governance, monitoring, drift, rollback).
The customer must be able to reproduce everything without an AI agent.

## Non-negotiable rules

1. **Account isolation.** Only use the approved Azure tenant/subscription and the approved GitHub account
   recorded in `config/lab.env` (git-ignored). Never assume the currently logged-in account is correct.
   - This workstation uses **isolated CLI profiles**: `export AZURE_CONFIG_DIR=~/.azure-apilab` and
     `export GH_CONFIG_DIR=~/.config/gh-apilab` before any `az` / `gh` command for this lab.
   - Run `scripts/setup/verify-context.sh` before every Azure or GitHub change. Stop on mismatch.
2. **Approvals required** before: creating billable Azure resources, creating remote GitHub repos,
   PROD deployments, destructive operations, broad role assignments, paid tier upgrades.
3. **No secrets in Git or docs.** No tokens, client secrets, subscription keys, tfstate, tfvars.
   GitHub Actions authenticate with OIDC (workload identity federation) only.
4. **No invented outputs.** Distinguish *Expected* vs *Actual (verified)* results. Failed steps are documented
   with command, error, root cause, fix, re-validation.
5. **No force push, no bypassing branch protection/approvals.**
6. **Ownership boundary:** Terraform = infrastructure (APIM service, App Service, API Center service, LAW, AI,
   identities, RBAC). APIOps = APIM child configuration (APIs, products, policies, fragments, named values,
   backends, version sets, diagnostics). Never manage the same APIM child resource with both.
7. **Toolkit and CLI publishers never run concurrently against the same APIM instance** (workflow concurrency groups).
8. **Customer portability:** reusable code/docs use placeholders (`<tenant>`, `<subscription-id>`, `<suffix>`).
   Personal identifiers live only in `config/lab.env` and `evidence/` (sanitized).
9. Do not upgrade existing workstation tools without approval (they serve other projects).
10. Documentation is continuous: update the journal and relevant doc after every step.

## Key paths

| Path | Purpose |
|---|---|
| `config/lab.env` | Personal lab config (git-ignored). Template: `config/lab.env.example` |
| `infrastructure/terraform` | IaC (bootstrap state, modules, environments) |
| `src/Orders.Api` | .NET 10 sample API |
| `openapi/` | Design-first OpenAPI specs |
| `apim-artifacts/` | APIOps artifact tree (source of truth for APIM config) |
| `apiops/` | Toolkit + CLI configuration and overrides |
| `governance/` | Spectral rulesets, breaking-change config |
| `docs/` | Customer documentation (Markdown is authoritative) |
| `evidence/` | Sanitized outputs and screenshots |

## Conventions

- Language: English for code, docs, diagrams. Hebrew only for `Executive-Summary-HE.md`.
- Commits: Conventional Commits; repository-level identity configured locally.
- Every command in docs states the directory it runs from.
