# Architecture Decision Records (ADR)

Status values: **Proposed** (awaiting approval) · **Accepted** · **Superseded**.

---

## ADR-001 — Primary region: West Europe
- **Status:** Accepted (owner approval 2026-12-07 13:54)
- **Context:** Both West Europe and Israel Central were evaluated (2026-12-07).
  - Azure API Center `services` resource type is **not offered in Israel Central** (`az provider show -n Microsoft.ApiCenter`;
    Learn overview region list).
  - APIM v2 tiers (Basic v2 / Standard v2) have **no price meters and no region-table entry** for Israel Central.
  - APIM Developer and App Service are available in both. Israel Central classic prices are ~10% higher (Basic $162 vs $147/mo).
- **Decision:** Deploy every lab resource in **West Europe** (single region keeps networking, diagnostics and latency simple).
  *Amended by ADR-019:* App Service plan and web apps run in Sweden Central.
- **Alternative:** APIM + App Service in Israel Central and API Center in West Europe (supported: APIM→API Center sync only
  requires the same Entra tenant). Rejected for the lab because it adds cross-region complexity with no demo value; documented for customers
  with data-residency requirements.

## ADR-002 — Isolated CLI profiles on the reference workstation
- **Status:** Accepted
- **Context:** The workstation's default `az`/`gh` profiles were logged in to other (non-approved) accounts used for other work.
- **Decision:** Use `AZURE_CONFIG_DIR=~/.azure-apilab` and `GH_CONFIG_DIR=~/.config/gh-apilab`. All scripts honour these variables.
  `scripts/setup/verify-context.sh` blocks work on any mismatch.

## ADR-003 — APIM tier: Developer (classic) for DEV and simulated PROD
- **Status:** Accepted (owner approval 2026-12-07 13:54)
- **Context:** Required features: developer portal, policy fragments, versions/revisions, `validate-jwt`, `rate-limit-by-key`,
  managed identity, Log Analytics resource logs, API Center sync, APIOps extract/publish. All are supported in Developer.
  Developer: $0.0658/h ≈ **$48/month** per instance (West Europe). Basic v2: ≈ $150/month. Standard v2: ≈ $700/month.
- **Decision:** Two **Developer** instances (DEV, simulated PROD).
- **Consequences:** No SLA, single unit, 30–40 min provisioning, cannot be stopped/paused (billed while idle).
  "PROD" is simulated — recommended enterprise tier is documented in `docs/23`. Developer has a static public IP, which enables
  the backend IP allow-list (ADR-006).

## ADR-004 — API Center: Free plan, Terraform via AzAPI
- **Status:** Accepted (owner approval 2026-12-07 13:54)
- **Context:** API Center Standard ≈ $699/month. Free plan: 200 APIs, 5 versions/API, **1 linked API source**,
  10 analyzed definitions / 24 h, no semantic search. `azurerm` has **no** API Center resources (provider v5.16.0).
- **Decision:** Free plan. Provision with `azapi` (`Microsoft.ApiCenter/services@2024-03-01`, the only stable api-version).
  Link **APIM PROD** as the single synchronized source (represents the runtime inventory); DEV inventory and design-stage APIs
  are registered from Git by CI. Register `Microsoft.ApiCenter` resource provider first.
- **Note (2026-12-07, Phase 4):** the `2024-03-01` contract has **no `sku` property** (azapi schema validation rejects it); new services
  are created on the Free plan. Upgrading to Standard is a Portal/billing action, not Terraform.

## ADR-005 — App Service: one Linux B1 plan, two web apps (DEV, PROD)
- **Status:** Accepted (owner approval 2026-12-07 13:54)
- **Context:** Linux B1 ≈ $13/month; S1 ≈ $69/month. Separate plans would double cost with no lifecycle demo value.
- **Decision:** One shared Linux **B1** plan hosting `app-orders-api-dev-<suffix>` and `app-orders-api-prod-<suffix>`
  (separate apps, settings, identities and deployments; shared compute). .NET runtime `DOTNETCORE|10.0` (verified in
  `az webapp list-runtimes --os linux`).
- **Limitation:** DEV load can affect PROD performance (shared compute). Documented; enterprise guidance uses separate plans.

## ADR-006 — Backend isolation via access restrictions (no private networking)
- **Status:** Accepted (owner approval 2026-12-07 13:54)
- **Decision:** App Service access restrictions allow only the matching APIM instance's public IP (+ deny all). Private endpoints / VNet
  integration are documented as the enterprise architecture but not deployed (requires Premium/Standard v2/Premium v2 or extra cost).
- **Limitation:** Traffic still traverses public endpoints; IP allow-listing is weaker than private networking.

## ADR-007 — Ownership boundary Terraform vs APIOps
- **Status:** Accepted
- **Decision:**
  - **Terraform** owns: resource groups, APIM *service* (SKU, identity, diagnostics settings, Application Insights logger),
    App Service, Log Analytics, Application Insights, API Center service + workspace/environments + metadata schema,
    managed identities, federated credentials, RBAC, Key Vault, Entra app registrations.
  - **APIOps** owns APIM *child configuration*: APIs, operations, policies (global/product/API/operation), policy fragments,
    products, named values, backends, version sets, API diagnostics, tags.
  - **Application workflow** owns the App Service code deployment.
  - **API Center** catalog entries: design-stage APIs from Git (CI); runtime APIs from APIM→API Center sync.
- **Rule:** Terraform never declares `azurerm_api_management_api*`, `*_policy`, `*_product*`, `*_named_value`, `*_backend`.

## ADR-008 — APIOps tooling: CLI is primary; Toolkit demonstrated as legacy
- **Status:** Accepted (owner approval 2026-12-07 13:54)
- **Context:** `Azure/apiops` was **archived** on 2026-08-27; final release **v7.0.4** (2026-07-15) with osx-arm64 and
  linux-x64 binaries. Its README directs users to the APIOps CLI. `@azure-tools/apiops-cli` **1.0.5** (2026-10-10, MIT, Node ≥ 22)
  is maintained by the APIM product team and has `extract`, `publish --dry-run`, `--commit-id`, `--delete-unmatched`, `init`.
- **Decision:** Demonstrate the Toolkit (pinned v7.0.4) for the brownfield extract→publish scenario and migration story, in a
  **separate artifact folder** (`apiops/toolkit/artifacts`). The CLI (pinned 1.0.5, `package-lock.json`, `npm ci`) owns the primary
  `apim-artifacts/` tree and the ongoing promotion pipeline. The two publishers share one GitHub Actions concurrency group per APIM instance.
- **Open risk:** Toolkit writes `named values/`, `policy fragments/`, `version sets/`; CLI writes `namedValues/`, `policyFragments/`,
  `versionSets/`. Compatibility will be tested, not assumed.

## ADR-009 — CI/CD authentication: user-assigned managed identities + GitHub OIDC
- **Status:** Accepted (owner approval 2026-12-07 13:54)
- **Decision:** One user-assigned managed identity (UAMI) per responsibility/environment, each with a federated credential for this repo.
  No client secrets. Identities created by Terraform (`azurerm_user_assigned_identity`, `azurerm_federated_identity_credential`).
- **Note:** The federated credential **subject** depends on GitHub plan (ADR-010): `environment:<name>` when Environments are available,
  otherwise `ref:refs/heads/main` / `pull_request`.

## ADR-010 — Public GitHub repository (GitHub Free)
- **Status:** Accepted (owner decision, 2026-12-07)
- **Context:** The lab GitHub account is on **GitHub Free**. For **private** repositories on Free: no protected branches, no rulesets,
  no Environments, no environment secrets, no required reviewers. Required reviewers / wait timers in private repos require
  **GitHub Enterprise Cloud** (not Pro/Team). Options evaluated: Pro upgrade, Free private with workarounds, public repo,
  organization with Enterprise Cloud trial.
- **Decision:** Create the repository as **public** on GitHub Free. This deviates from the original "private repository" requirement
  by explicit owner decision, in exchange for enforceable controls at no cost: rulesets/branch protection, required status checks,
  GitHub Environments with **required reviewers** for PROD, environment variables, free standard Actions runners, secret scanning
  and push protection (available for public repos).
- **Security consequences and mitigations:**
  - All committed content is world-readable → only sanitized evidence (`scripts/validation/sanitize.sh`), no tenant/subscription IDs,
    no tenant domain, no secrets; IDs live in GitHub **environment variables** (not secret, but not in Git) and `config/lab.env` (ignored).
  - Fork pull requests: workflows triggered by `pull_request` from forks get a read-only token and cannot request an OIDC token;
    `pull_request_target` is **never** used; repository setting *Require approval for all external contributors* is enabled.
  - Federated credentials trust only specific subjects (`environment:dev`, `environment:prod`, `ref:refs/heads/main`), never wildcard.
  - Gateway/backend URLs become discoverable → APIs require subscription key + JWT; backends restricted to APIM IPs (ADR-006).
  - Commit e-mail becomes public in Git history (see ADR-013).
- **Customer guidance:** enterprises should use a private repo on GitHub Enterprise Cloud (or Team + Enterprise features); the
  workflows are identical.
- **Single-maintainer limitation:** a ruleset requiring ≥1 approving review cannot be satisfied by the PR author. With one maintainer
  the lab uses *required PR + required status checks + CODEOWNERS (informational)*, and the PROD **environment** requires reviewer
  approval (GitHub allows the owner to approve deployments; "prevent self-review" left off and documented). Customers with a team
  should set required approvals ≥ 1 and enable "prevent self-review".

## ADR-011 — Single monorepo with trunk-based flow
- **Status:** Accepted
- **Decision:** One repo, `main` + short-lived feature branches. The same commit SHA is promoted DEV → PROD. No environment branches.

## ADR-012 — Personal vs customer configuration scopes
- **Status:** Accepted
- **Decision:** Personal values only in `config/lab.env` (git-ignored) and in the implementation journal/evidence (sanitized: GUIDs masked).
  Reusable scripts, Terraform and customer docs use variables/placeholders. `*.tfvars` are git-ignored; `*.tfvars.example` are committed.

## ADR-013 — Commit e-mail in a public repository
- **Status:** Accepted (owner approval 2026-12-07 13:54) — option (b), GitHub no-reply address
- **Context:** The required repository-level identity is `Nadav Cohen <<owner-personal-email>>`. In a public repository every commit's
  author e-mail is publicly visible. If the account has *Settings → Emails → Block command line pushes that expose my email* enabled,
  pushes with that address are rejected (GH007).
- **Options:** (a) keep the personal address as originally specified; (b) use the account's verified GitHub no-reply address
  (`<id>+<login>@users.noreply.github.com`), which still attributes commits to the same account.
- **Recommendation:** (b) for a public repository.

## ADR-014 — Bootstrap layer (Azure CLI) vs workload layers (Terraform)
- **Status:** Accepted (2026-12-07)
- **Context:** Terraform needs a remote state backend and CI identities before it can run in GitHub Actions; the CI identity also cannot
  safely manage its own role assignments. Resource groups must exist before identities can be scoped to them.
- **Decision:** A one-time, idempotent **bootstrap script** (`scripts/setup/bootstrap-azure.sh`, run by an administrator) creates:
  resource groups (`rg-<prefix>-tfstate`, `-shared`, `-dev`, `-prod`), the state storage account (Entra-ID auth only, shared keys disabled,
  versioning + soft delete), CI identities for Terraform (`id-gh-infra-<suffix>` for apply, `id-gh-infra-plan-<suffix>` for PR plans),
  their federated credentials and role assignments. **Terraform** (three roots: `shared`, `environments/dev`, `environments/prod`) then
  manages every workload resource inside those groups. Separate state files isolate DEV from PROD.
- **Consequences:** `terraform destroy` does not remove bootstrap resources; the cleanup script removes them (doc 20).

## ADR-015 — Least-privilege Terraform identities
- **Status:** Accepted (2026-12-07)
- **Decision:**
  - `id-gh-infra-<suffix>` (GitHub environment `infra`, required reviewer): Contributor on the 3 workload RGs; **Role Based Access Control
    Administrator constrained by an ABAC condition** to assign/delete only: API Management Service Contributor, API Management Service
    Reader Role, Website Contributor, Monitoring Reader (added Phase 6), Azure API Center Service Contributor, Azure API Center Data Reader,
    Key Vault Secrets User;
    Storage Blob Data Contributor on the state account.
  - `id-gh-infra-plan-<suffix>` (subject `pull_request`): Reader on the 3 RGs + Storage Blob Data Reader on the state account; PR plans
    run with `-refresh=false -lock=false` (config-vs-state diff without reading secrets). Full refresh + apply only in the `infra` environment.
- No subscription-scope role for CI.

## ADR-016 — APIM loggers and service-level diagnostics are Terraform-owned
- **Status:** Accepted (2026-12-07)
- **Decision:** Terraform creates the APIM Application Insights logger (`appinsights`) and the service-level `applicationinsights`
  diagnostic in each APIM, because they are environment-bound (different App Insights resource IDs, connection-string secrets).
  APIOps filters exclude `loggers`, service-level `diagnostics` and the auto-generated `Logger-Credentials--*` named values.
  API-level diagnostics (if used) reference the logger by its stable name.

## ADR-017 — Cross-layer references by deterministic ID; inputs from environment variables
- **Status:** Accepted (2026-12-07)
- **Context:** DEV/PROD roots need the shared Log Analytics workspace and App Service plan IDs. Reading the shared state
  (`terraform_remote_state`) couples layers and fails before `shared` is applied; data sources need read access to the shared RG.
- **Decision:** A `naming` module is the single source of truth for names and builds deterministic resource IDs; every root uses it.
  The `shared` root outputs `naming_check` (real ID == computed ID). All roots take their inputs from `TF_VAR_*`/`ARM_*` environment
  variables (exported by `scripts/setup/lab-shell.sh` locally, GitHub Environment variables in CI) — no `*.tfvars` files.
- **Consequences:** each layer can be planned independently; applying DEV/PROD before `shared` fails at apply time with a clear
  "not found" error. Renaming a shared resource requires changing only `modules/naming`.

## ADR-018 — Per-environment CI identities (app deploy, APIOps) owned by Terraform
- **Status:** Accepted (2026-12-07)
- **Decision:** Each environment root creates `id-gh-app-<env>-<suffix>` (Website Contributor + Monitoring Reader on that environment's
  web app only; Monitoring Reader lets the deploy verify the `HealthCheckStatus` metric, Phase 6) and
  `id-gh-apiops-<env>-<suffix>` (API Management Service Contributor on that environment's APIM, plus Reader on its resource group
  because the APIOps CLI pre-flight reads the RG — Phase 9), both trusting the exact subject
  `<subject-prefix>:environment:<env>` (prefix: ADR-020). GitHub Environment protection rules (PROD required reviewer) therefore gate Azure access.
- **Consequences:** a workflow job can obtain PROD credentials only inside the `prod` environment. PR-time read-only access (e.g. APIOps
  extract/dry-run in PRs) will be added as a separate identity/subject when needed (Phase 9).

## ADR-019 — App Service plan and web apps in Sweden Central
- **Status:** Accepted (owner request 2026-12-07 15:01: "choose another Azure region, e.g. North Europe")
- **Context:** Creating the B1 plan in West Europe failed repeatedly with `409 Conflict … No available instances to satisfy this request`
  (ExtendedCode 03029, regional capacity). North Europe then failed with `401 … Current Limit (B1 App Service instances): 0`.
  `GET /subscriptions/<sub>/providers/Microsoft.Web/locations/<region>/usages?api-version=2024-04-01` (2026-12-07) showed Basic,
  Standard and Premium v2 limits of 0 in North Europe, Germany West Central, UK South, Italy North, Poland Central,
  Switzerland North and Israel Central; unlimited (`-1`) in West Europe, Sweden Central and France Central.
- **Decision:** New optional input `app_service_location` (`AZURE_APP_SERVICE_LOCATION` → `TF_VAR_app_service_location`; `null` = `location`).
  This lab sets **`swedencentral`**. Only the App Service plan and both web apps use it (a web app must share its plan's region);
  APIM, App Insights, Log Analytics, API Center and identities stay in West Europe (ADR-001). Same B1 SKU and price (Linux B1 $0.018/h in both regions, Retail Prices API 2026-12-07).
- **Consequences:** APIM (West Europe) calls the backend in Sweden Central over the public endpoint (~30 ms extra latency, cross-region
  egress on a demo volume is negligible). Inbound restriction to APIM IPs (ADR-006) is unaffected. Diagnostic settings to the West Europe
  workspace are supported cross-region. CI must set `TF_VAR_app_service_location` in addition to `TF_VAR_location`.
- **Alternative:** keep retrying West Europe (capacity usually returns, but blocked the apply), or P0v3 in North Europe (quota exists,
  higher monthly cost).


## ADR-020 — Federated credentials use GitHub's immutable OIDC subject
- **Status:** Accepted (2026-12-07, Phase 6 — first `app-deploy` run)
- **Context:** The first `app-deploy` run failed at `azure/login` with `AADSTS700213: No matching federated identity record found for
  presented assertion subject 'repo:<owner>@<owner-id>/<repo>@<repo-id>:environment:dev'`. The repository issues **immutable subject
  claims** (`gh api repos/<owner>/<repo>/actions/oidc/customization/sub` → `use_immutable_subject: true`), which add the numeric owner
  and repository IDs. The credentials trusted the classic `repo:<owner>/<repo>:…` form.
- **Decision:** The subject prefix is an explicit input: `GITHUB_OIDC_SUBJECT_PREFIX` in `config/lab.env` (value = `sub_claim_prefix`
  from the API above) → `TF_VAR_github_oidc_subject_prefix` (Terraform identities, ADR-018) and `REPO_SUBJECT` in `bootstrap-azure.sh`
  (Terraform CI identities). Empty/`null` keeps the classic `repo:<owner>/<repo>` prefix. The bootstrap now **updates** a federated
  credential whose subject differs instead of skipping it.
- **Consequences:** renaming or transferring the repository or owner no longer silently re-targets trust to a new repository with the same
  name (IDs are stable). Recreating the repository changes its ID → update the prefix and re-apply. The suffix (`:environment:<env>`,
  `:pull_request`) and the exact-match rule (ADR-009) are unchanged.

## ADR-021 — APIM bootstrap only in DEV; PROD configured exclusively by APIOps
- **Status:** Accepted (2026-12-08, Phase 7)
- **Context:** APIOps extracts an existing APIM and publishes the artifacts to other instances. The lab must show that promotion,
  so the two instances must not be configured the same way by hand.
- **Decision:** `scripts/apim/bootstrap-apim-dev.sh` (or the equivalent portal steps, doc 06) configures **APIM DEV only**; it has no
  environment parameter (it derives the DEV names itself). PROD receives APIs, products, policies, backends and version
  sets only through APIOps publish (Phase 8 Toolkit, Phase 9 CLI). Environment-specific values are isolated in **backend
  entities** (`orders-api-v1`, `orders-api-v2`) referenced by `set-backend-service backend-id=…`, so the only PROD override is the
  backend URL. Entity IDs are stable, human-readable names (`orders`, `orders-v1`), because APIOps uses them as folder names.
  Subscriptions are not promoted (keys are per environment; created per environment by an operator or CI).
- **Consequences:** after Phase 8, portal edits in DEV are allowed only as the "brownfield change → extract → PR" demo; PROD portal
  edits are drift (Phase 13). The API `serviceUrl` is informational (routing uses the backend) but should also be overridden per
  environment to avoid confusion in the portal.

## ADR-022 — APIOps CLI is the automatic publisher; artifacts use relative IDs; no full-scope deletion
- **Status:** Accepted (2026-12-08, Phase 9)
- **Context:** CLI 1.0.5 writes absolute ARM IDs (source subscription, RG, instance) into 29 of 37 artifact files; its
  `--delete-unmatched` without `--commit-id` deletes every APIM resource absent from Git, including Terraform-owned loggers,
  diagnostics, the logger named value and all subscriptions (dry run, J-9.1); API sub-filters reduce the exported specification.
- **Decision:**
  1. `apiops-cli-publish` (merge-triggered, DEV → approved PROD) is the only automatic publisher; `apiops-toolkit-publish` is
     manual-only. Both share the `apim-dev` / `apim-prod` concurrency groups.
  2. After every extract, `normalize-artifacts.py` rewrites absolute APIM ARM IDs to instance-relative IDs (verified publishable).
  3. Deletions only incrementally: `--delete-unmatched` is passed only with `--commit-id` (what the commit removed). A full cleanup
     requires a reviewed dry run and an explicit, manual decision.
  4. The extract filter excludes Terraform-owned types and subscriptions/groups/gateways; no API sub-filters.
  5. Schema-ID churn is removed at extract time when an API's specification is unchanged (`suppress-schema-churn.py`).
- **Consequences:** schema-ID churn after spec re-imports is accepted and documented. Portal-only resources in APIM are not removed
  automatically (drift detection, Phase 13, reports them instead).

## ADR-023 — API Center inventory sources: APIM PROD sync for runtime, Git for design-stage APIs; Entra-only portal
- **Status:** Accepted (2026-12-08, Phase 10; owner approved the PROD integration and the portal/sample-API steps)
- **Context:** The Free plan allows **one** linked API source (ADR-004). The inventory must show both what runs in PROD and APIs that
  exist only as reviewed contracts. The portal's automatic Entra app registration has no ARM/CLI/Terraform API.
- **Decision:**
  1. **Runtime inventory = APIM PROD integration** (`apiSources/apim-prod`, `importSpecification = always`, environment `prod`,
     stage `production`), owned by Terraform together with its *API Management Service Reader Role* assignment for the API
     center's system identity. Entries created by the sync are never edited by hand or by scripts.
  2. **Design-stage APIs are registered from Git**: `api-center/metadata/design-apis.json` + `openapi/*.yaml`, applied by the
     idempotent `api-center/scripts/register-design-apis.sh` (create-or-update; no deletes). Custom metadata keys must match the
     Terraform metadata schemas. When such an API is implemented and published to PROD through APIOps, the sync adds the runtime
     entry; the design entry is then retired (stage `retired`) or deleted by an explicit change.
  3. **Portal access = Microsoft Entra ID only** (no anonymous access); users/groups get *Azure API Center Data Reader*. The app
     registration is created once by the owner in the Azure portal (doc 10).
  4. Auto-created sample content (`swagger-petstore`) is removed.
- **Consequences:** DEV APIs are not in the inventory (pre-production copy of PROD). Synchronized API/version IDs are generated
  (numeric) — scripts query by title. The integration normalizes environment `server.type` to `azure-api-management`; Terraform uses
  that value. The `apiSources` type exists only in a preview api-version (`2024-06-01-preview`) and may change.

## ADR-024 — Design-time governance: Spectral ruleset + stage-aware oasdiff gate on every pull request
- **Status:** Accepted (2026-12-08, Phase 11a)
- **Context:** Contracts in `openapi/` are the source for APIM (via APIOps) and API Center. Style problems and breaking changes must be
  caught before merge, but design-stage contracts (e.g. Payments) must stay free to change.
- **Decision:**
  1. One lab ruleset `governance/spectral/.spectral.yaml`: `spectral:oas` (all) + `lab-*` rules for ownership metadata (same values
     as the API Center metadata schemas), APIM server URL with the major version segment, subscription-key security, naming,
     RFC 9457 error bodies and gateway responses (401/429). `error` blocks; `warn` informs.
  2. The ruleset is tested: negative fixtures declare the exact rule codes they must trigger (`scripts/governance/test-ruleset.sh`).
  3. oasdiff compares each contract with the PR base. Breaking changes fail only when the **base** stage is `preview`, `production` or
     `deprecated`; earlier stages are reported. Released files cannot be deleted. Breaking redesigns become a new major version file.
  4. Exceptions are explicit lines in `governance/oasdiff/err-ignore.txt`, reviewed through CODEOWNERS.
  5. Workflow `api-governance` runs on every PR (no path filter) without cloud credentials, so it can be a required check.
- **Consequences:** `info.x-lifecycle-stage` in Git becomes load-bearing and must match reality (API Center shows the synced stage).
  Generated backend OpenAPI documents are not linted (they are verified by contract tests, doc 05).

## ADR-025 — Security profile: Entra app per environment, app roles, rate limit, policy fragments, no secrets
- **Status:** Accepted (2026-12-09, Phase 11b; owner approved the Entra changes and the DEV/PROD rollout)
- **Context:** The product `orders` required only a subscription key (identifies the calling application, not the caller's rights).
  The lab must show token validation, authorization, throttling and reusable policy without storing secrets in a public repository.
- **Decision:**
  1. One Entra app registration **per environment** (`orders-api-<env>-<suffix>`): a DEV token is rejected by PROD. App roles
     `Orders.Read` / `Orders.Write`; assignment required; delegated scope `Orders.Access` pre-authorized for the Azure CLI only.
     Created by an administrator script (bootstrap layer, ADR-014) — the CI identities have no Graph permissions.
  2. Callers are managed identities (CI) and users; **no client secrets**. PROD CI identity is read-only, which turns the PROD smoke
     test into a proof that writes are rejected at the gateway.
  3. Security profile at **product** scope: subscription key + `rate-limit-by-subscription` (60/60 s) + `jwt-orders`
     (`validate-azure-ad-token`, role check per HTTP method). Global policy: correlation id + RFC 9457 error bodies via fragments.
  4. Environment identifiers (tenant ID, app IDs) live in named values tagged `per-environment`: placeholder in Git, real value from
     the APIOps overrides (`configuration.{dev,prod}.yaml`, GitHub Environment variable `ORDERS_API_CLIENT_ID`). Extract resets them.
  5. CORS is out of scope until a browser client exists.
- **Consequences:** every consumer needs a key **and** a token; adding a consumer = subscription + app role assignment. Role changes
  take minutes to reach tokens. The archived Toolkit tree (Phase 8) no longer represents the APIM configuration.

## ADR-026 — Two-level ruleset: portable style guide for the inventory, contract rules for Git
- **Status:** Accepted (2026-12-09, Phase 11c)
- **Context:** API Center analyses registered definitions; for runtime APIs these are APIM exports (real host, renamed security
  schemes, no `x-` metadata, APIM-generated examples). The Free plan allows one analysis profile. Custom ruleset import currently
  fails (service defect, J-11.3).
- **Decision:** `governance/spectral/api-style.yaml` holds every rule that is valid for any lab OpenAPI document; it is the ruleset for
  the API Center analysis profile and for `lint-apic-inventory.sh`. `.spectral.yaml` extends it with the contract-only rules and is
  what CI enforces. Until the import works, the inventory is linted by the script; the managed profile keeps the default ruleset.
- **Consequences:** one source of style rules; runtime findings (like APIM-generated examples) become visible. The inventory lint is
  manual (no CI identity has API Center read access yet; `id-gh-apic` is still proposed, doc 14).
