# 14 — Security and Identity

> Status: **Proposed (Phase 0)** — permission matrix and identity model. Implementation steps are added in Phases 5, 10 and 12.

## 14.1 Principles
- Administrators use interactive sign-in (MFA) for bootstrap only. Pipelines never use personal credentials.
- GitHub Actions authenticate with **OIDC → Microsoft Entra workload identity federation** (no client secrets).
- One identity per responsibility and environment; RBAC scoped to the smallest resource scope.
- Pull requests from forks never receive cloud credentials (`id-token: write` only on `push`/`workflow_dispatch`/protected jobs).
- Subscription keys identify the calling application for products/quotas; they are **not** user authentication. Strong auth = JWT (Entra ID).

## 14.2 Required human permissions (bootstrap)

| Who | Scope | Role | Why |
|---|---|---|---|
| Lab administrator | Subscription | **Owner** (or Contributor + Role Based Access Control Administrator, constrained) | Create RGs, resources, role assignments for CI identities; register resource providers |
| Lab administrator | Entra ID | **Application Administrator** (or Cloud Application Administrator) | Create app registrations (Orders API audience, API Center portal) and grant consent |
| Lab administrator | GitHub repo | Admin | Configure environments, variables, branch protection/rulesets, Actions permissions |
| API consumer (developer) | API Center | **Azure API Center Data Reader** | Sign in to API Center portal |

Reference build (verified 2026-12-07): admin account holds Owner (subscription), User Access Administrator (root) and Global Administrator — sufficient.

## 14.3 Workload identity matrix (proposed; Entra apps implemented Phase 11b, doc 12)

| Identity | Type | Purpose | Auth | Azure role(s) | Scope | GitHub trigger / subject | Env |
|---|---|---|---|---|---|---|---|
| `id-gh-infra-<suffix>` | User-assigned MI | Terraform plan/apply | OIDC federated credential | Contributor + Role Based Access Control Administrator (condition: only assign roles listed below) ; Storage Blob Data Contributor | 3 lab RGs ; TF state container | `main` / `pull_request` (plan only) | shared |
| `id-gh-apiops-<env>-<suffix>` | User-assigned MI (one per env, Terraform, ADR-018) | APIOps Toolkit/CLI extract (DEV) and publish; gateway smoke test | OIDC | API Management Service Contributor; **Reader** (CLI pre-flight reads the RG, Phase 9); app role on `orders-api-<env>`: DEV `Orders.Read`+`Orders.Write`, PROD `Orders.Read` (Phase 11b) | that env's APIM; that env's resource group | environment `dev` / `prod` | dev+prod |
| `id-gh-app-<env>-<suffix>` | User-assigned MI (one per env) | Zip-deploy Orders API, read its health metric | OIDC | Website Contributor + Monitoring Reader | that env's web app | environment `dev` / `prod` | dev+prod |
| `id-gh-apic-<suffix>` | User-assigned MI | Register design-stage APIs / metadata | OIDC | Azure API Center Service Contributor | API Center | `main` | shared |
| API Center system identity | System-assigned MI | Sync APIs from APIM PROD | Managed identity | API Management Service Reader Role | APIM PROD | — | shared |
| APIM system identities | System-assigned MI | Read Key Vault secrets (if used) | Managed identity | Key Vault Secrets User | Key Vault | — | dev/prod |
| `orders-api-<env>-<suffix>` (implemented Phase 11b) | Entra app registration, one per env | Token audience `api://<appId>` (v2), app roles `Orders.Read`, `Orders.Write`, scope `Orders.Access` pre-authorized for the Azure CLI; assignment required | — (no credentials) | — | — | — | dev+prod |
| ~~`Orders API client (lab)`~~ | — | **Dropped (Phase 11b):** callers are the CI managed identities and users through the Azure CLI — no client secret exists | — | — | — | — | — |

GitHub permissions per workflow: `contents: read`, `id-token: write` (only jobs that log in to Azure), `pull-requests: write`
(only jobs that comment/open PRs). Default `GITHUB_TOKEN` permission set to read-only at repo level.

## 14.4 GitHub plan capability check (verified 2026-12-07 against docs.github.com)

| Capability | GitHub Free — private repo | GitHub Free — public repo | GitHub Pro — private | GitHub Enterprise Cloud — private |
|---|---|---|---|---|
| Protected branches / rulesets | ❌ | ✅ | ✅ | ✅ |
| Environments | ❌ | ✅ | ✅ | ✅ |
| Environment secrets | ❌ | ✅ | ✅ | ✅ |
| Environment required reviewers / wait timer | ❌ | ✅ | ❌ | ✅ |
| OIDC to Azure | ✅ | ✅ | ✅ | ✅ |
| Actions minutes | $12 included | Free (standard runners) | Pro allowance | Enterprise allowance |

## 14.5 Public repository controls (ADR-010)

| Control | Setting | Where |
|---|---|---|
| Fork PR workflows | *Require approval for all external contributors* | Settings → Actions → General → Fork pull request workflows |
| Default `GITHUB_TOKEN` | *Read repository contents and packages permissions* | Settings → Actions → General → Workflow permissions |
| Actions creating/approving PRs | Allowed only if the extractor workflow opens PRs | same page |
| Secret scanning + push protection | Enabled | Settings → Advanced Security |
| `pull_request_target` | Not used in any workflow | code review rule |
| OIDC trust | Exact subjects only: `<prefix>:environment:dev`, `…:environment:prod`, `…:environment:infra`, `…:pull_request` (read-only plan/dry-run identity). `<prefix>` = `repo:<owner>@<owner-id>/<repo>@<repo-id>` with GitHub immutable subjects, else `repo:<owner>/<repo>` (ADR-020) | Federated credentials |
| Azure IDs | GitHub **environment variables** (`AZURE_CLIENT_ID`, `AZURE_TENANT_ID`, `AZURE_SUBSCRIPTION_ID`) — identifiers, not secrets | Settings → Environments |
| Evidence | Run `scripts/validation/sanitize.sh` before committing | — |
