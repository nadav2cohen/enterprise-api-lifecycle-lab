# Implementation Journal

Chronological, factual record of every action in this lab. **Expected** results describe what should happen;
**Actual** results are only what was observed. Identifiers are sanitized (GUIDs masked to the first 8 chars).

Conventions: `REPO` = repository root (`~/Development/enterprise-api-lifecycle-lab` in the reference build).

---

## Phase 0 — Discovery and Planning (2026-12-07)

### J-0.1 Workstation inspection
- **Objective:** Establish the baseline before installing or changing anything.
- **Directory:** `REPO`
- **Commands:**
  ```bash
  pwd; ls -la; sw_vers; uname -m; sysctl -n machdep.cpu.brand_string; df -h .
  for t in az git gh terraform node npm dotnet docker brew code pandoc jq yq python3; do command -v $t || echo "$t NOT FOUND"; done
  ```
  Reusable script: `scripts/prerequisites/check-environment.sh`
- **Actual result:**

  | Item | Value |
  |---|---|
  | OS | macOS 27.2.1 (build 26B131) |
  | CPU / arch | Apple M3 Max / arm64 |
  | Working directory | `~/Development/enterprise-api-lifecycle-lab` (empty, not a git repo) |
  | Free disk | 742 GiB |
  | Shell | zsh (system bash 3.2.57 — scripts written for bash 3.2 compatibility) |

  | Tool | Version | Status |
  |---|---|---|
  | Azure CLI | 2.90.0 (no extensions) | Installed |
  | Git | 2.50.1 (Apple Git-155) | Installed |
  | GitHub CLI | 2.102.0 | Installed |
  | Node.js / npm | 24.21.0 / 11.19.0 | Installed |
  | .NET SDK | 10.0.403 (ASP.NET Core runtime 10.0.14) | Installed (Homebrew) |
  | Homebrew | 7.0.19 | Installed |
  | jq | 1.7.1 | Installed |
  | Python | 3.9.6 (system) | Installed |
  | Terraform | — | **Missing** |
  | Docker | — | Missing (not required so far) |
  | Pandoc | — | Missing (needed for DOCX/PDF) |
  | VS Code | `Visual Studio Code - Insiders.app` present; `code` CLI not on PATH | Partial |
  | Microsoft Word / Edge | Present | Installed |
- **Notes:** No `ARM_*`, `AZURE_*`, `TF_*`, `GH_*` environment variables set. No global git identity configured.

### J-0.2 Discovery of pre-existing (non-approved) authentication contexts
- **Actual result:** The default Azure CLI profile was logged in as a **different** tenant/user
  (`<other-tenant-account>`), and the default GitHub CLI profile was logged in as **`<other-github-account>`**.
  Neither matches the approved accounts.
- **Decision (ADR-002):** Do not log out the user's other sessions (they serve other work). Use **isolated CLI profiles** for this lab:
  ```bash
  export AZURE_CONFIG_DIR=~/.azure-apilab
  export GH_CONFIG_DIR=~/.config/gh-apilab
  ```

### J-0.3 GitHub authentication and account verification
- **Command (directory: any):**
  ```bash
  export GH_CONFIG_DIR=~/.config/gh-apilab
  gh auth login --hostname github.com --git-protocol https --web --skip-ssh-key -s workflow,read:user,user:email
  ```
- **Issue:** The first device-code session was interrupted before the user entered the code. **Fix:** re-ran the command and used the new code. User completed browser authorization.
- **Validation:**
  ```bash
  gh auth status
  gh api user --jq '{login, plan: .plan.name, two_factor: .two_factor_authentication}'
  gh api user/emails --jq '.[] | {email, primary, verified}'
  ```
- **Actual:** login `nadav2cohen`, plan `free`, 2FA enabled; `<owner-personal-email>` primary + verified → **account verified**.
  Target repo `nadav2cohen/enterprise-api-lifecycle-lab` does not yet exist.
- Evidence: `evidence/phase-0/github-account-verification.md`

### J-0.4 Azure authentication and tenant/subscription verification
- **Command:**
  ```bash
  export AZURE_CONFIG_DIR=~/.azure-apilab
  az login --tenant <tenant-domain>
  ```
- **Issue:** The browser (authorization-code) flow did not complete in time and was interrupted.
  **Fix:** used device-code flow: `az login --tenant <tenant-domain> --use-device-code`. Succeeded (exit 0).
- **Validation:** `az account show`, `az account list --all -o table`, `az ad signed-in-user show`,
  `az rest --url https://graph.microsoft.com/v1.0/organization`
- **Actual:** user `admin@<tenant-domain>`; tenant `<tenant-id>` with verified domain
  `<tenant-domain>`; **one** subscription `<subscription-name>` (`<subscription-id>`);
  roles: Owner (subscription), User Access Administrator (root), Entra Global Administrator.
- Subscription contains 28 pre-existing resource groups (other projects, incl. 3 Developer-tier APIM instances
  in Germany West Central). **None are touched by this lab.** No `rg-api-lifecycle-*` groups exist.
- Evidence: `evidence/phase-0/azure-account-verification.md`

### J-0.5 Provider registration and regional availability (read-only)
- **Commands:** `az provider show -n <ns> --query registrationState`; `az provider show -n Microsoft.ApiCenter --query "resourceTypes[?resourceType=='services'].locations"`
- **Actual:** `Microsoft.ApiCenter` is **NotRegistered** (all other required providers Registered).
  API Center is **not available in Israel Central**; available in West Europe. APIM and App Service are available in both.
- `az webapp list-runtimes --os linux` includes `DOTNETCORE|10.0`.
- `az extension list-available` → `apic-extension` 1.2.0b3 (preview).

### J-0.6 Local repository and project skeleton
- **Directory:** `REPO`
- **Commands:**
  ```bash
  mkdir -p .github/workflows src tests/{integration,contracts,security} openapi \
    infrastructure/terraform/{modules,environments/{dev,prod},shared,bootstrap} apim-artifacts \
    apiops/{toolkit,cli,configurations} api-center/{metadata,scripts} governance/{spectral,rulesets} \
    scripts/{prerequisites,setup,deployment,validation,cleanup} \
    docs/{architecture,implementation,installation,operations,troubleshooting,customer-guide,screenshots} \
    evidence/{phase-0,local,azure,github} demo config
  git init -b main
  git config --local user.name "Nadav Cohen"
  git config --local user.email "<owner-personal-email>"
  git config --local --list
  ```
- **Actual:** repository initialized on `main`; local identity set (no global identity changed).
- Created: `.gitignore`, `.editorconfig`, `config/lab.env.example`, `config/lab.env` (git-ignored — verified with
  `git check-ignore -v config/lab.env`), `scripts/prerequisites/check-environment.sh`,
  `scripts/setup/verify-context.sh`, `scripts/validation/sanitize.sh`, `CLAUDE.md`, `AGENTS.md`.

### J-0.7 Context verification script
- **Command:** `./scripts/setup/verify-context.sh`
- **Issue:** first draft used bash-4 `${var,,}` lowercase expansion; macOS ships bash 3.2. **Fix:** replaced with `tr`.
- **Actual:** all 5 checks `[OK]` → "Context verification passed." (`evidence/phase-0/verify-context-output.txt`)

### J-0.8 Global name availability (read-only)
- APIM `checkNameAvailability`, Web `checknameavailability`, `az storage account check-name`, `az keyvault check-name`
- **Actual:** `apim-api-lifecycle-dev-nc01`, `apim-api-lifecycle-prod-nc01`, `app-orders-api-dev-nc01`,
  `app-orders-api-prod-nc01`, `stapilifecyclenc01`, `stapilctfstatenc01`, `kv-api-lifecycle-nc01` → all **available**.

### J-0.9 Documentation and pricing research
- Reviewed (2026-12-07): Azure/apiops, Azure/apiops-cli, Learn pages for APIOps CLI, APIM tiers/policies, API Center
  (overview, limits, portal, APIM sync, CLI, GitHub Actions registration, managed linting), App Service .NET, Azure Monitor cost,
  GitHub plans/environments/billing, Terraform/azurerm releases, Spectral, oasdiff. Retail Prices API queried for West Europe and Israel Central.
- Key findings → `docs/References.md`, `docs/Architecture-Decisions.md` (ADR-001…012), `docs/19-Cost-Estimation.md`:
  - APIOps Toolkit repository **archived** (final v7.0.4); APIOps CLI 1.0.5 is the maintained successor.
  - Toolkit vs CLI artifact folder naming differs (`named values/` vs `namedValues/`) — compatibility to be tested.
  - API Center not available in Israel Central; APIM v2 tiers not available in Israel Central.
  - azurerm has no API Center resources → azapi `Microsoft.ApiCenter/services@2024-03-01`.
  - GitHub Free + private repo: no protected branches/rulesets/Environments/required reviewers.

### J-0.10 Phase 0 deliverables created
`docs/01-Architecture.md`, `docs/14-Security-and-Identity.md`, `docs/19-Cost-Estimation.md`, `docs/References.md`,
`docs/Architecture-Decisions.md`, `docs/Validation-Report.md`, documentation skeletons (02–24, customer-guide/*),
`README.md`, `PROJECT-STATUS.md`, `TASKS.md`. No Azure or GitHub resources were created in Phase 0.

### J-0.11 Owner decision — public repository (2026-12-07 13:39)
- Owner chose **"Make the repo public"** (ADR-010 accepted). Consequences recorded in ADR-010 and `docs/14` §14.5.
- Because the repository will be public, all files intended for Git were sanitized:
  `scripts/validation/sanitize.sh` was extended to replace tenant/subscription IDs (full or prefix form), tenant domain,
  subscription name, home-directory paths, other non-lab account names (`SANITIZE_EXTRA_PATTERNS` in `config/lab.env`),
  subscription keys and bearer tokens.
- **Validation:** `grep -rn -i -E "<tenant short name>|<other account names>|<id prefixes>" --exclude=lab.env .` → `CLEAN`.
- ADR-013 (commit e-mail exposure in a public repo) opened for owner decision.

---

## Phase 3 — Sample application (2026-12-07)

### J-3.1 Package-source discovery
- `curl https://api.nuget.org/v3/index.json` → `Recv failure: Socket is not connected` (direct nuget.org/npmjs.org blocked on the reference workstation).
- `dotnet nuget list source` → only a corporate proxy feed configured globally; `npm config get registry` → corporate proxy.
  Both proxies resolve public packages. **Decision:** no feed configuration committed; customers/GitHub runners use public registries.

### J-3.2 Scaffolding
Commands in `docs/05` §5.3 (globaljson, `dotnet new web`, `dotnet new xunit`, `dotnet new sln` → `.slnx`). All succeeded.

### J-3.3 Implementation and build iterations
| # | Command | Result | Root cause → fix |
|---|---|---|---|
| 1 | `dotnet build src/Orders.Api -c Release` | 7 × `CS1061 … 'WithOperationId'` | Not an ASP.NET Core 10 API → added `OperationIdMetadata` + operation transformer + `WithOperationId` extension |
| 2 | same | `CS1061` in OrdersV2Endpoints | missing `using Orders.Api.Infrastructure;` → added |
| 3 | same | **Build succeeded**, 0 warnings | — |
| 4 | Generated OpenAPI inspection | numbers as `anyOf[number,string]`+pattern; enum without `type` | Web JSON defaults → `NumberHandling.Strict`; schema transformer sets `type: string` for enums |
| 5 | JSON log inspection | scope rendered as `System.Collections.Generic.Dictionary…` in simple console | switched to message-template scope |
| 6 | Ad-hoc `dotnet run` test | ran in Development (launch profile) and could not be stopped by `kill $!` (wrapper PID) | created `scripts/validation/local-smoke-test.sh` that runs the DLL and stops it via trap |

### J-3.4 Local validation (actual)
- `./scripts/validation/local-smoke-test.sh` → **19 passed, 0 failed** (`evidence/local/phase3-smoke-test.txt`).
- `dotnet test EnterpriseApiLifecycleLab.slnx -c Release` → first run 58/59: test `Malformed_body_returns_400` case
  `{"…","status":"Nope"}` on **POST** returned 201. Root cause: test error — `CreateOrderRequest` has no `status` property, unknown
  JSON properties are ignored by design. Fix: moved the invalid-enum case to a PUT test. Re-run → **60/60 passed**
  (`evidence/local/phase3-test-results.txt`).
- Contract negative check: renamed `totalCount` in the v2 design → contract test failed with a precise message; restored → passed.
- `dotnet publish -c Release` → 5.7 MB output.
- Captured generated OpenAPI: `evidence/local/generated-openapi-v{1,2}.json`; sample request/response JSON: `demo/samples/`.

### J-3.5 Files created
`global.json`, `EnterpriseApiLifecycleLab.slnx`, `src/Orders.Api/**`, `tests/Orders.Api.Tests/**`, `openapi/orders-v1.yaml`,
`openapi/orders-v2.yaml`, `demo/samples/*.json`, `scripts/validation/local-smoke-test.sh`, `docs/05-Sample-Application.md`.

---

## Approvals (2026-12-07 13:54)
Owner approved, in writing (chat):
1. Azure plan and cost — West Europe, 2 × APIM Developer, 1 × Linux B1 plan (2 apps), API Center Free, ≈ $110–115/month.
2. Create the **public** repository `nadav2cohen/enterprise-api-lifecycle-lab` and push.
3. Install Terraform and Pandoc with Homebrew (no upgrades of existing tools).
4. Register the `Microsoft.ApiCenter` resource provider.
5. Use the GitHub no-reply e-mail for commits (ADR-013 option b).
ADR-001, 003, 004, 005, 006, 008, 009, 013 → Accepted. A Terraform plan will still be reviewed before `apply` (prompt §11).

---

## Phase 1 — Local tool installation (2026-12-07)

### J-1.1 Homebrew guard rails
`export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_UPGRADE=1 HOMEBREW_NO_INSTALLED_DEPENDENTS_CHECK=1 HOMEBREW_NO_INSTALL_CLEANUP=1`
so that no existing package is upgraded (owner requirement).

### J-1.2 Pandoc
- `brew install pandoc` → **Actual:** installed `pandoc 3.14` + dependency `gmp 6.3.0` (new). `pandoc --version` → `pandoc 3.14`.

### J-1.3 Terraform
| # | Command | Actual result |
|---|---|---|
| 1 | `brew tap hashicorp/tap` | Tapped 2 casks and 34 formulae |
| 2 | `brew info hashicorp/tap/terraform` | `Error: Refusing to load formula … from untrusted tap` (Homebrew 7 tap trust) |
| 3 | `brew trust --formula hashicorp/tap/terraform` | `Trusted formula: hashicorp/tap/terraform` (only this formula trusted, not the whole tap) |
| 4 | `brew install hashicorp/tap/terraform` | **Failed:** `Error: Your Command Line Tools are too outdated … download the Command Line Tools for Xcode 27.0` (installed CLT 26.6.0) |
- **Root cause:** Homebrew enforces a minimum Xcode CLT version for this formula. Updating CLT requires `sudo`/system change → out of scope.
- **Corrective action:** official HashiCorp release binary (doc 02 §2.4.3 Option B) into `~/.local/bin` (no sudo).
- **Validation (actual):** `shasum -a 256 -c` → `terraform_1.17.3_darwin_arm64.zip: OK`; `codesign --verify --strict` OK, `TeamIdentifier=D38WU7D763`;
  `terraform version` → `Terraform v1.17.3 on darwin_arm64`. (`spctl` reports "not an app" — expected for CLI binaries.)
- Created `scripts/setup/lab-shell.sh` (loads `config/lab.env`, isolated CLI profiles, adds `~/.local/bin` to PATH; does not edit shell profiles).

### J-1.4 Azure CLI `apic-extension`
| # | Command | Actual result |
|---|---|---|
| 1 | `az extension add --name apic-extension --version 1.2.0b3 --yes` | `ERROR: Version '1.2.0b3' not found` (preview hidden without `--allow-preview`) |
| 2 | `az apic --help` (dynamic install) | Installed stable **1.1.0**; subgroups `api`, `environment`, `metadata` — **no `integration`** group |
- **Decision:** keep stable 1.1.0; APIM→API Center linking approach decided in Phase 10 (preview extension, Portal, or ARM/azapi).

Guide updated: `docs/02-Prerequisites-and-Installation.md`.

---

## Phase 2 — Git identity and credentials (2026-12-07)

### J-2.1 Repository-level commit identity (ADR-013)
```bash
NR=$(gh api user --jq '"\(.id)+\(.login)@users.noreply.github.com"')   # GH_CONFIG_DIR=~/.config/gh-apilab
git config --local user.name "<Your Name>"
git config --local user.email "$NR"
```
**Actual:** `user.email=<id>+nadav2cohen@users.noreply.github.com` (local scope only; global git config untouched).

### J-2.2 Repository-scoped credential helper
- **Finding:** system git config sets `credential.helper osxkeychain`, which may return stored credentials of a different GitHub account.
- **Action (local scope only):**
  ```bash
  git config --local credential.https://github.com.helper ""
  git config --local --add credential.https://github.com.helper '!f() { GH_CONFIG_DIR="$HOME/.config/gh-apilab" gh auth git-credential "$@"; }; f'
  ```
- **Validation:** `printf 'protocol=https\nhost=github.com\n\n' | git credential fill | grep ^username=` → `username=nadav2cohen` (token not displayed).

---

## Phase 5 (preparation) — Resource provider registration (2026-12-07)

### J-5.0 Register Microsoft.ApiCenter
- `./scripts/setup/verify-context.sh --azure-only` → passed.
- `az provider register --namespace Microsoft.ApiCenter --wait` → **Actual:** `Microsoft.ApiCenter  Registered` (was `NotRegistered`).
- Guide: `docs/03-Azure-Infrastructure-Deployment.md` §3.1.

### J-2.3 First commit, public repository, push (2026-12-07 ~14:05)
- Pre-commit scan found the owner's personal e-mail in 4 docs → sanitized (`<owner-personal-email>`); 4 obsolete `.gitkeep` removed; re-scan clean.
- `git commit` → `4843b24`, 116 files, author `Nadav Cohen <…@users.noreply.github.com>`.
- `./scripts/setup/verify-context.sh --github-only` → passed.
- `gh repo create nadav2cohen/enterprise-api-lifecycle-lab --public --source . --remote origin --push` →
  **Actual:** `https://github.com/nadav2cohen/enterprise-api-lifecycle-lab`, `visibility: PUBLIC`, `* [new branch] HEAD -> main`.
- First workflow run `application-ci` (push) → **success** (run 47815728819). Dependabot version-update runs started automatically.

### J-2.4 Repository security settings (actual API responses)
| Setting | Result |
|---|---|
| Merge settings | `allow_squash_merge: true`, merge/rebase commits off, `delete_branch_on_merge: true`, wiki off |
| Secret scanning / push protection | `enabled` / `enabled` |
| Dependabot alerts / security fixes | enabled / enabled |
| Workflow permissions | `default_workflow_permissions: read`, `can_approve_pull_request_reviews: false` |
| Fork PR approval | `approval_policy: all_external_contributors` |
- Action SHA resolution: `gh api repos/azure/login/...` → **HTTP 403 SAML enforcement** (token not SSO-authorized for that org). Not needed yet; to be resolved unauthenticated in Phase 12.

### J-2.5 Ruleset `protect-main`
`gh api -X POST repos/<owner>/<repo>/rulesets` (JSON in doc 04 §4.8) → **Actual:** id `28930637`, `enforcement: active`, `bypass_actors: []`,
rules `deletion, non_fast_forward, pull_request (0 approvals, squash only, conversation resolution), required_status_checks (build-and-test)`.

### J-2.6 Environments
- `dev`: custom branch policy `main` → rules `[branch_policy]`.
- `prod`: required reviewer `nadav2cohen`, `prevent_self_review: false`, branch policy `main` → rules `[required_reviewers, branch_policy]`.

Guide: `docs/04-Git-and-GitHub-Setup.md`.

---

## Phase 4 — Bootstrap (2026-12-07)

### J-4.1 Bootstrap dry run
`./scripts/setup/bootstrap-azure.sh --dry-run` → plan printed, no changes (evidence: `evidence/azure/bootstrap-dry-run.txt`).

### J-4.2 Bootstrap apply — FAILED at container creation
| # | Command | Actual result |
|---|---|---|
| 1 | `./scripts/setup/bootstrap-azure.sh --yes` (14:08) | RGs `rg-api-lifecycle-{tfstate,shared,dev,prod}` created; storage `stapilitfstatenc01` created; blob versioning/soft delete set; admin `Storage Blob Data Contributor` assigned; **container creation never succeeded** (20 retries) |
| 2 | Re-run (idempotent, 15:2x) | Same result: `ERROR: could not create container` |
| 3 | `az storage container create … --auth-mode login` (unsuppressed) | `The request may be blocked by network rules of storage account` |
| 4 | `az storage account show --query publicNetworkAccess` | **`Disabled`** (script did not request this) |
- **Root cause:** management-group policy initiative **MCAPSGovDeployPolicies**, definition `StorageAccount_PublicNetwork_Modify`
  ("SFI-NS2.2.1 Secure PaaS Resources"), effect **modify** → forces `publicNetworkAccess=Disabled` on every storage account unless the
  resource or its RG carries the exclusion tag `SecurityControl=Ignore`. The same initiative contains `KeyVaultPublicNetworkModify`
  (affects any Key Vault later) and `StorageAccountDisableLocalAuth` (already compatible: shared keys are disabled).
- **Impact:** neither the workstation nor GitHub-hosted runners can reach the Terraform state backend.
- **Status:** resolved by the owner (J-4.3).

### J-4.3 Resolution and completed bootstrap (14:29–14:32)
- **Owner action (Portal, temporary):** state account `publicNetworkAccess=Enabled`, `defaultAction=Deny`, one IP rule (owner's workstation
  public IP), tag `SecurityControl=Ignore` on the storage account only. Intended for the current work session only.
- `az storage container create --name tfstate … --auth-mode login` → **Actual:** `"created": true`.
- `./scripts/setup/bootstrap-azure.sh --yes` (re-run) → **Actual:** exit 0; identities `id-gh-infra-nc01`, `id-gh-infra-plan-nc01`;
  federated credentials `gh-environment-infra`, `gh-pull-request`; 11 role assignments created; 3 `backend.hcl` written (git-ignored).
  Evidence: `evidence/azure/bootstrap-apply.txt`.
- **Validation (actual):** blob upload/download/delete probe with Entra ID auth → OK; `id-gh-infra-nc01` has Contributor + ABAC-conditioned
  RBAC Administrator on shared/dev/prod RGs and Storage Blob Data Contributor on the state account; `git check-ignore` confirms backend.hcl ignored.
- Script hardened: detects `publicNetworkAccess=Disabled` and prints the real container-creation error.
- **Open issue (owner decision before Phase 12):** with the IP allow-list, GitHub-hosted runners cannot reach the state backend; CI
  Terraform needs a decision (keep exclusion + open access during CI runs, private endpoint + self-hosted runner, or local-only Terraform).

### J-4.4 Terraform code (modules + roots)
- Provider schemas inspected first (`terraform providers schema -json`, azurerm 5.16.0, azapi 2.14.0) and the API Center
  `2024-03-01` REST spec (enums: environment kind, server type, metadata entities).
- Created `infrastructure/terraform/modules/{naming,monitoring,web-app,apim,api-center,github-oidc-identity,environment}` and roots
  `shared`, `environments/dev`, `environments/prod` (ADR-017, ADR-018). `lab-shell.sh` now exports `TF_VAR_*`/`ARM_*`;
  `config/lab.env(.example)` gained `LAB_APIM_PUBLISHER_EMAIL`.

| # | Command | Actual result | Fix |
|---|---|---|---|
| 1 | `terraform validate` (shared) | `provider registry … does not have a provider named registry.terraform.io/hashicorp/azapi` | added `required_providers` (`Azure/azapi`) to `modules/api-center/versions.tf` |
| 2 | `terraform validate` (dev/prod) | `Inappropriate value for attribute "audience": list of string required` (azurerm 5.x) | `audience = ["api://AzureADTokenExchange"]` |
| 3 | `terraform validate` (shared) | azapi embedded schema: `` `sku` is not expected here `` | removed `sku` (ADR-004 note) |
| 4 | `terraform validate` (shared) | `cannot find a common base type` for `metadata_schemas` | schema passed as JSON string (`jsonencode`) |
| 5 | `terraform plan` review | web app `ip_restriction_default_action = (known after apply)`; App Insights retention 90 | explicit `restrict_inbound = true` → `"Deny"`; retention 30 |

### J-4.5 Plans (actual)
`terraform fmt -recursive -check` → clean. `terraform validate` → `Success!` ×3.
`terraform init -reconfigure -backend-config=backend.hcl` succeeded for all roots (Entra ID auth to the state account).
| Root | Result |
|---|---|
| shared | `Plan: 8 to add, 0 to change, 0 to destroy.` (LAW, B1 plan, API Center + 2 environments + 3 metadata schemas) |
| dev | `Plan: 13 to add, 0 to change, 0 to destroy.` (APIM Developer_1 + logger + diagnostic + diag setting, App Insights, web app + diag setting, 2 UAMIs + 2 federated credentials + 2 role assignments) |
| prod | `Plan: 13 to add, 0 to change, 0 to destroy.` (same as dev; Swagger UI disabled) |
Evidence: `evidence/azure/terraform/plan-{shared,dev,prod}.txt` (sanitized). **Apply awaits owner review.**

### J-4.6 Owner approval (2026-12-07 14:47)
Owner approved in chat: **apply all three plans** (shared, then dev and prod in parallel). APIM billing starts.

### J-4.7 Apply (2026-12-07)
`terraform apply` of the reviewed `shared.tfplan` created 7 of 8 resources (Log Analytics, API Center, 2 environments,
3 metadata schemas). The B1 App Service plan failed:

| # | Command | Actual result | Fix |
|---|---|---|---|
| 1 | `terraform apply shared.tfplan` (14:49) | `409 Conflict … No available instances to satisfy this request. App Service is attempting to increase capacity.` (ExtendedCode 03029, West Europe) | regional capacity, not a code issue; retried |
| 2 | `terraform apply -target=azurerm_service_plan.this` ×4 (14:50–14:57) | same 409 | background retry every 5 min (max ~90 min), same approved SKU/region/RG |

DEV and PROD applies started 14:49 in parallel. APIM, App Insights, identities and federated credentials are being created;
the web apps depend on the shared plan and will fail if it does not exist when APIM finishes.

Owner (15:01): "choose another Azure region, e.g. North Europe".

| # | Command | Actual result | Fix |
|---|---|---|---|
| 3 | `terraform apply` with `app_service_location = "northeurope"` | `401 Unauthorized … Current Limit (B1 App Service instances): 0` | quota check below |
| 4 | `az rest … Microsoft.Quota/quotas` | `MissingRegistrationForResourceProvider` (also after `az provider register -n Microsoft.Quota`) | used `Microsoft.Web/locations/<region>/usages?api-version=2024-04-01` instead |
| 5 | usages API, 10 European regions | Basic limit `-1` (unlimited) only in westeurope, swedencentral, francecentral; `0` elsewhere incl. northeurope | chose **swedencentral** (ADR-019) |
| 6 | `terraform plan` / `apply` shared (`swedencentral`) | `Plan: 1 to add` → `Creation complete after 19s` | — |

`Microsoft.Quota` resource provider is now registered on the subscription (side effect of step 4; harmless, free).

| # | Command | Actual result | Fix |
|---|---|---|---|
| 7 | dev/prod apply of reviewed plans (14:49–15:21) | 10/13 created per env (APIM Developer ~30 min); web app `404 … Cannot find serverFarm with name asp-api-lifecycle-nc01` (looked in West Europe) | re-plan with `app_service_location` |
| 8 | `terraform plan` dev/prod | `Plan: 3 to add` (web app in `swedencentral`, diag setting, Website Contributor assignment) | applied → `Apply complete! Resources: 3 added` ×2 |
| 9 | drift check `plan -detailed-exitcode` | shared `No changes`; dev/prod `1 to change`: web-app diag setting `+ log_analytics_destination_type = "Dedicated"` | App Service does not persist the property → removed from `modules/web-app` → `No changes` ×3 |
| 10 | `curl` smoke | apps `/health` → `403` (inbound restricted to APIM IPs); APIM `/status-0123456789abcdef` → `200` ×2 | — |

Evidence: `evidence/azure/terraform/apply-*.txt`, `post-apply-validation.txt` (sanitized). Infrastructure for Phase 4 is in place;
the Orders API is not deployed yet (Phase 5).

## Session 2026-12-07 evening (owner: "continue all remaining tasks by yourself"; home network)
Owner allowed the home IP on the state storage account. `verify-context.sh` → passed. PR #8 merged (squash) by the agent as
listed in the owner's resume checklist. `terraform plan -detailed-exitcode` from home: `No changes.` ×3 (state reachable).

### J-5.1 Phase 1 completion — project-local tools
| # | Command | Actual result | Fix |
|---|---|---|---|
| 1 | `npm view @stoplight/spectral-cli … --registry https://registry.npmjs.org` | `read ENOTCONN` (network blocks the public registry) | use the configured corporate feed; no project `.npmrc` |
| 2 | `npm install` (package.json, exact pins) | 297 packages; lock `resolved` URLs point to the internal feed host | rewrote `resolved` to `https://registry.npmjs.org/…` (integrity unchanged); `npm ci` re-verified → OK |
| 3 | `gh release view v7.0.4 -R Azure/apiops` | `HTTP 403: Resource protected by organization SAML enforcement` (gh token scoped by enterprise SSO) | unauthenticated `curl https://api.github.com/repos/Azure/apiops/releases/tags/v7.0.4` → asset digests |
| 4 | `./scripts/prerequisites/install-tools.sh` | `sha256 OK` ×3; `oasdiff version 1.42.0`; Toolkit `Extractor version is 7.0.4.` | — |
Versions: `apiops` 1.0.5, `spectral` 6.17.1. `scripts/setup/lab-shell.sh` now adds `tools/bin` + `node_modules/.bin` to PATH and
exports derived names (`LAB_APIM_DEV`, `LAB_APP_PROD`, …) and optional `config/secrets.local.env` (git-ignored).


### J-6.1 Phase 6 — Orders API deployed to App Service (owner: "lets continue")
| # | Command | Actual result | Fix |
|---|---|---|---|
| 1 | `az webapp log deployment list` (DEV) | 2 earlier deployments, status `4` (success); `HealthCheckStatus` 100 for the last 40 min | — |
| 2 | `./scripts/deployment/deploy-app.sh prod` | deploy status `4`; `Running`, `DOTNETCORE\|10.0`; script reported `<no data yet>` ×12 → exit 1 | see #3 |
| 3 | `az monitor metrics list --metric HealthCheckStatus --interval PT1M` | `BadRequest: Commonly allowed time grains: 00:05:00,…` (hidden by `2>/dev/null`) | `PT5M`; only buckets after the deploy start count (filtered in `awk`; JMESPath cannot compare strings); errors no longer suppressed |
| 4 | PROD metric at PT5M | `0.0` before the first deployment, `100.0` from 19:35 UTC | PROD healthy |
| 5 | `deploy-app.sh dev` (fixed script) | `HealthCheckStatus = 100.0 (healthy, 5-min bucket after deploy)` after 5 polls (~3 min) | — |
| 6 | Website Contributor actions | no `Microsoft.Insights/metrics/read` → CI could not verify | Terraform: Monitoring Reader on the web app for `id-gh-app-<env>`; bootstrap ABAC allow-list + `assign()` updates a changed condition |
| 7 | `terraform init` dev/prod | `403 AuthorizationFailure` listing blobs; home IP is allowed | route to blob endpoint → `utun7` (Azure VPN client connected) → owner to disconnect VPN (doc 18 §18.1) |
| 8 | `gh variable set` ×5 per env (dev, prod) | `AZURE_CLIENT_ID_APP_DEPLOY`, `AZURE_TENANT_ID`, `AZURE_SUBSCRIPTION_ID`, `WEB_APP_NAME`, `WEB_APP_RESOURCE_GROUP` | values read with `az identity show` / `az webapp show` (state unreachable) |
| 9 | `actionlint` 1.7.12 (release checksum verified, temp dir) | no findings for `application-ci.yml`, `app-deploy.yml` | — |
| 10 | VPN disconnected by owner ("you can continue"); route to blob endpoint → `en0` | `terraform plan` dev/prod → `Plan: 1 to add` each (`Monitoring Reader`) | — |
| 11 | `terraform apply tfplan` dev, prod | `Apply complete! Resources: 1 added` ×2; dev drift `No changes`; prod `1 to change`: removes tag `hidden-link: /app-insights-resource-id` (added by Azure when App Insights is opened from the web app in the portal) | `lifecycle.ignore_changes` for that tag in `modules/web-app` → `No changes` ×3 |
| 12 | `bootstrap-azure.sh --dry-run`, then `--yes` | `updated: Role Based Access Control Administrator @ rg-api-lifecycle-{shared,dev,prod} (condition)`; all other items `exists` | condition contains Monitoring Reader (`43d0d8ad…`) on all 3 scopes |

### J-6.2 First `app-deploy` run (PR #11 merge, run `47907626305`)
| # | Command | Actual result | Fix |
|---|---|---|---|
| 1 | PR #11 merged (squash) → `app-deploy` on `main` | `build` ✓; `deploy (dev)` ✗ at `Azure login (OIDC)`: `AADSTS700213 … subject 'repo:<owner>@<owner-id>/<repo>@<repo-id>:environment:dev'` | see #2 |
| 2 | `gh api repos/<owner>/<repo>/actions/oidc/customization/sub` | `use_immutable_subject: true`, `sub_claim_prefix: repo:<owner>@<owner-id>/<repo>@<repo-id>`; all 6 credentials trusted `repo:<owner>/<repo>:…` | new input `GITHUB_OIDC_SUBJECT_PREFIX` → `TF_VAR_github_oidc_subject_prefix` + bootstrap `REPO_SUBJECT` (ADR-020) |
| 3 | `terraform plan` dev, prod | `0 to add, 2 to change, 0 to destroy` each: only `subject` on the `id-gh-app-<env>` / `id-gh-apiops-<env>` credentials | — |
| 4 | `terraform apply tfplan` dev, prod; `bootstrap-azure.sh --yes` | `2 changed` ×2; bootstrap `updated: id-gh-infra-<suffix>/…`, `id-gh-infra-plan-<suffix>/…` (bootstrap now updates a credential whose subject differs) | — |
| 5 | `az identity federated-credential list` (6 identities) | all subjects `repo:<owner>@<owner-id>/<repo>@<repo-id>:{environment:infra,pull_request,environment:dev ×2,environment:prod ×2}` | — |
| 6 | `gh run rerun --failed` | `deploy (dev)` ✓ 6m03s; `HealthCheckStatus = 100.0`; `/health` → 200 `Healthy`, version `1.0.0+7763070…` | — |
| 7 | `prod` environment gate | owner approved ("Approve PROD now"); agent submitted approval via `pending_deployments` API with comment | — |
| 8 | `deploy (prod)` | ✓ 6m12s; `HealthCheckStatus` `<no post-deploy bucket yet>` ×7 then `100.0` (~4 min); `/health` → 200 `Healthy`, same version | — |
| 9 | `terraform plan -detailed-exitcode` shared, dev, prod | shared `No changes`; dev/prod `1 to change`: web app `ip_restriction` has an extra workstation `/32` (3 `Microsoft.Web/sites/write` from the Azure portal by the admin account, 20:09–20:31 UTC) | owner (22:38): keep for now → recorded as known drift; no apply in dev/prod without confirming (PROJECT-STATUS) |

## Session 2026-12-08 morning (owner: "lets continue"; network egress `<corporate egress>`, not the home IP)

### J-7.1 Phase 7 — APIM DEV bootstrap (CLI) and gateway smoke test
| # | Command | Actual result | Fix |
|---|---|---|---|
| 1 | `verify-context.sh` | passed | — |
| 2 | Original prompt for Phase 7 | the saved transcript keeps only the first 2,000 characters; scope derived from TASKS title, ADR-007/008/016, doc 01 §1.4–1.5 | ADR-021 records the scope |
| 3 | `az apim api/product/nv list` (dev, prod) | 0 APIs, 0 products, 1 named value `Logger-Credentials--<id>` on each | clean starting point |
| 4 | `bootstrap-apim-dev.sh --dry-run` | all `would be created`, global policy `would be updated` (default policy exists) | existence probe printed the default policy XML → output discarded |
| 5 | `bootstrap-apim-dev.sh` | all created; import 5 ops (v1), 2 ops (v2); policy PUTs echoed XML + `WARNING: Not a json response`; the multi-line `@{…}` expression was stored with `&#xA;` | `--output-file /dev/null`; expression made single-line `@(…)` |
| 6 | `apim-smoke-test.sh dev` (1st) | stopped silently after 2 checks, exit hidden by `tee` | a failing `curl` inside `$(…)` under `set -e`; now recorded as a FAIL with the curl exit code, timeout 60 s |
| 7 | manual `curl` with key | `200`, seed orders returned via APIM → backend `/api/v1/orders` | — |
| 8 | `apim-smoke-test.sh dev` (2nd, 3rd) | `16 passed, 0 failed`; direct web app `/health` → `403` (this network's IP is not allow-listed) | — |
| 9 | `bootstrap-apim-dev.sh` re-run | all `updated`, product links `linked` (link resources have no GET), exit 0 | idempotent |
| 10 | `GET apis/orders-v1` | `serviceUrl https://<dev-app>/api/v1`, path `orders`, version `v1`, version set `/apiVersionSets/orders`; global policy has no `&#xA;` | — |
| 11 | `xmllint --noout` policies | `global.xml`: attribute/tag errors — APIM `rawxml` accepts `"` inside a double-quoted attribute and `<string>` generics in text, strict XML does not | single-quoted attribute, `ContainsKey` instead of `GetValueOrDefault<string>`; re-applied; smoke `16 passed, 0 failed` |

### J-7.2 Owner network changes and an external SKU downgrade (2026-12-08 09:31, owner: "i handled the storage and the access")
| # | Command | Actual result | Fix |
|---|---|---|---|
| 1 | `az storage account show` (state) / `az webapp config access-restriction show` | state IP rules: 3 workstation IPs; web apps: APIM IP + `<workstation-egress-1>/32` (home IP replaced) | — |
| 2 | `curl` web app `/health` | `403` "Web App - Unavailable … has blocked your access" on both | see #5 |
| 3 | `terraform plan` shared/dev/prod | state reachable; shared `~ sku_name "F1" -> "B1"`; dev/prod `ip_restriction` (workstation IP, known drift) | see #4 |
| 4 | Activity log `serverfarms/write` | 2026-12-07 22:37 UTC by app `MCAPSGovernance-AutomationApp` (Microsoft tenant): plan **B1 → F1**, both sites rewritten; APIM untouched | owner decision (PROJECT-STATUS) |
| 5 | `AppServiceIPSecAuditLogs` (LAW) | denied `<workstation-egress-2>` (second corporate egress IP; `api.ipify.org` shows `<workstation-egress-1>`) | rule `workstation-egress-2` (priority 200) on both apps; CLI returned `Bad Request` although the DEV write succeeded — verified with `show` |
| 6 | `curl` `/health` ×3 | DEV `200`, PROD `200` | — |
| 7 | `apim-smoke-test.sh dev` on F1 | `16 passed`; F1 `CpuTime` usage 0 | — |

### J-8.1 Phase 8 — APIOps Toolkit v7.0.4 (extract DEV → PR → publish PROD)
| # | Command | Actual result | Fix |
|---|---|---|---|
| 1 | v7.0.4 docs, samples and workflows read from the tag (`docs/apiops/3-apimTools`, `configuration.*.yaml`, `tools/github_workflows`) | env-var configuration, `{#TOKEN#}` overrides, filter syntax | — |
| 2 | extractor, no filter (temp dir) | 22 files incl. loggers, diagnostics, `named values/<id>` (secret flag, no value), 2 subscriptions (no keys) | filter `apiops/toolkit/configuration.extractor.yaml` |
| 3 | extractor with filter, `ARM_API_VERSION=2024-05-01` | 14 files; API files identical to the default api-version extract; 12 `Skipping …` warnings (exactly the exclusions) | — |
| 4 | `toolkit.sh extract` (1st) | `tools/apiops-toolkit/extract/extract not found` | binary names `extractor`/`publisher` |
| 5 | `DRY_RUN=true … publish dev` after editing a backend title in the artifacts | 12 `Putting …`, `Running in dry-run mode`; DEV title unchanged | dry run is non-mutating |
| 6 | `DRY_RUN=true … publish prod` (1st) | `unresolved tokens …: TOKEN` | literal token in a comment; comment reworded |
| 7 | `DRY_RUN=true … publish prod` (2nd, trace log) | 12 planned PUTs; `Found override for` both backends and both APIs; PROD 0 APIs afterwards | — |
| 8 | `toolkit.sh publish dev` (real) → `extract` → `diff -r` | exit 0, 12 PUTs; re-extract **identical**; smoke 16/16 and `READ_ONLY` 13/13 | — |
| 9 | `gh variable set` (dev, prod) | `AZURE_CLIENT_ID_APIOPS`, `APIM_NAME`, `APIM_RESOURCE_GROUP` from Terraform `github_variables` | — |
| 10 | role check `id-gh-apiops-<env>` | API Management Service Contributor on its own APIM only | — |
| 11 | `actionlint` 1.7.12 (checksum OK) | no findings (4 workflows) | — |
| 12 | Repo Actions setting | `can_approve_pull_request_reviews: false` → extract workflow falls back to a compare link | owner may enable (doc 07 Step 5) |
| 13 | PR #15 merged → `apiops-toolkit-publish` run `48013853696` | `publish (dev)` ✓ (OIDC, install, COMMIT_ID publish, smoke) | — |
| 14 | owner: "Approve PROD publish" → agent approved `prod` | publish ✓ (12 `Putting …`, overrides applied); smoke ✗ 8/13: new `orders-prod-smoke` key → `401` for the first calls, later call with the same key `200` | smoke test waits until the gateway accepts a new key (≤ 2 min); verified with a throw-away DEV subscription (deleted) |
| 15 | local `READ_ONLY=true apim-smoke-test.sh prod`; `az apim backend/api show` (prod) | `13 passed`; backends `Orders API v1/v2 (PROD web app)` → `https://<prod-app>/api/v1|v2`; API `serviceUrl` PROD | — |
| 16 | `gh run rerun --failed` + approval (same commit) | `publish (prod)` ✓ 44 s, smoke `13 passed, 0 failed` | — |
| 17 | DEV change (product `orders` description, `az rest PATCH`) → `apiops-toolkit-extract` run `48014728045` | ✓; branch `apiops/toolkit-extract-<run>` with 1 file; notice `GitHub Actions is not permitted to create or approve pull requests` → compare link | PR #16 opened by the owner account from the branch |
| 18 | PR #16 merged → publish run `48015091265`; owner: "Approve this PROD change" | dev ✓; prod ✓ — commit mode published only `products/orders` (1 `Putting`; the configuration-defined overrides were **not** re-put, contrary to the v7.0.4 docs table); smoke `13 passed`; PROD product description updated | — |

### J-9.1 Phase 9 — APIOps CLI 1.0.5 (init, extract, compare, dry run, publish, promote)
| # | Command | Actual result | Fix |
|---|---|---|---|
| 1 | `npx apiops --help`, README, v1.0.5 docs (`docs/commands`, `docs/guides`) | extract/publish/init/apic; `DefaultAzureCredential`; Toolkit-compatible overrides with `{#[TOKEN]#}` | — |
| 2 | `apiops extract` (no filter, temp) | 35 resources in 18 s; named value `"value": "*** REDACTED ***"`; 29/37 files contain the subscription ID | filter + `normalize-artifacts.py` |
| 3 | filter `namedValues: ['!Logger-Credentials--*']` | named value still extracted (filters match the random resource ID) | `namedValues: []` |
| 4 | dry run publish (relative IDs, unfiltered named values) | plans `PUT NamedValue/<id>` (would write `*** REDACTED ***`) | named values excluded |
| 5 | publish relative-ID artifacts to DEV → extract | publish OK, smoke 16/16; round trip differs only in regenerated `schemaId`/schema folder | — |
| 6 | sub-filter `'*': {operations: [], schemas: []}` | ignored (wildcard key) | explicit names tested |
| 7 | sub-filter `orders-v1: {operations: [], schemas: []}` | 14 files, **spec reduced to 209 lines** | — |
| 8 | normalizer variant stripping `schemaId` from operations → publish DEV | **DEV contract degraded** (Toolkit view: refs/maxLength removed); smoke still 16/16 | variant removed |
| 9 | restore: `toolkit.sh publish dev` | first attempt republished an already-degraded working-tree spec; after `git checkout` of the artifacts: Toolkit view = Git (0 changes) | always restore from committed artifacts |
| 10 | `schemas: []` only / `operations: []` only | both export the reduced spec | no API sub-filters at all |
| 11 | deterministic schema IDs → publish DEV | APIM created `orders-v1-schema-1`, contract changed | rejected; DEV restored from Git (spec re-import removed the extra schema); smoke 16/16 |
| 12 | full CLI extract (ops + schemas, relative IDs) → publish DEV → Toolkit extract | **DEV contract identical to Git**, one schema per API, smoke 16/16 | chosen design |
| 13 | `--delete-unmatched --dry-run` (full scope) | 8 deletes: 2 diagnostics, 2 loggers, logger named value, 3 subscriptions incl. `master` | only with `--commit-id` (ADR-022) |
| 14 | `apiops init` (scratch repo) | workflows/configs/prompt files; `latest`, `@v5`, secrets for identifiers | evaluated, hardened copies instead |
| 15 | CLI source `git-diff-service.js` | diff `<commit>~1..<commit>`; missing commit → warning, nothing published | `cli.sh` guard; pass `github.sha` |
| 16 | `cli.sh extract` → `apim-artifacts` | 23 resources, 25 files, 0 absolute IDs | — |
| 17 | `cli.sh publish prod --dry-run` | `15 creates/updates, 7 patches, 0 deletes`; overrides rendered | — |
| 18 | CLI dry run of the Toolkit tree | 9 of 14 artifacts; version set and product links skipped silently | doc 22 §22.3 |
| 19 | `COMMIT_ID=HEAD … --dry-run` (dev, prod); unknown SHA | OK, 0 deletes; guard `commit … not found` | — |
| 20 | `actionlint` | no findings (6 workflows) | — |

### J-9.2 CLI in CI: Reader for the APIOps identities, first CLI promotion, schema-ID churn
| # | Command | Actual result | Fix |
|---|---|---|---|
| 1 | PR #19 merged → `apiops-cli-publish` run `48024538024` | `publish (dev)` ✗ at dry run: `Insufficient permissions to read resource group 'rg-api-lifecycle-dev'` | CLI pre-flight (`ApimClient.validatePreFlight`) always GETs the RG — not skippable |
| 2 | Terraform: `Reader` on the environment RG for `id-gh-apiops-<env>`; bootstrap ABAC allow-list + Reader (`acdd72a7…`) | targeted plans `-target=module.environment.module.id_apiops`: `1 to add` each (no web-app IP change) | owner approved ("Approve Reader on env RGs") |
| 3 | `terraform apply tfplan-reader` dev, prod; `bootstrap-azure.sh --yes` | `1 added` ×2; `updated: … (condition)` ×3 | — |
| 4 | `gh run rerun --failed` | `publish (dev)` ✓ dry run, publish, smoke; DEV contract vs Git (Toolkit view) 0 changes | — |
| 5 | PROD dry run (local, same commit); owner: "Approve CLI PROD publish" | `15 creates/updates, 7 patches, 0 deletes` → `publish (prod)` ✓, smoke `13 passed`; PROD backends/serviceUrl PROD; spec 828 lines in DEV and PROD | — |
| 6 | DEV backend description change → `apiops-cli-extract` run `48030390399` | branch with the real change **plus 9 schema-ID churn files** (spec re-import by the previous publish) | — |
| 7 | incremental dry run of that branch commit (dev, prod) | PROD would get DEV's schema ID + 7 operation PUTs without spec re-import (the J-9.1 #11 failure mode) | branch not merged, deleted |
| 8 | `suppress-schema-churn.py` (in `cli.sh extract`) on the branch tree | 9 items restored; only `backends/orders-api-v2` remains; negative test (spec change) keeps spec + operation change | — |
| 9 | incremental dry run of the 1-file commit | dev and prod: `PUT Backend/orders-api-v2` only | — |
| 10 | PR #20 merged (no artifact change → no publish); `apiops-cli-extract` run `48031244618` from `main` | `schema-ID churn suppressed in 9 item(s)`; branch with exactly `backends/orders-api-v2` → PR #21 | — |
| 11 | PR #21 merged → `apiops-cli-publish` run `48031562709`; owner: "Approve this PROD change" | dev ✓; prod ✓: dry run `1 creates/updates`, `PUT Backend/orders-api-v2`, smoke `13 passed`; PROD description updated, PROD URL/title kept (overrides) | — |

### J-10.1 Phase 10 — API Center: design-only Payments API, APIM PROD sync, sample removal, portal preparation
| # | Command | Actual result | Fix |
|---|---|---|---|
| 1 | `openapi/payments-v1.yaml` → `spectral lint` with `extends: ["spectral:oas"]` | `No results with a severity of 'error' found!`, 0 warnings | lab ruleset follows in Phase 11 (`npm run lint:openapi` → `ENOENT` until then) |
| 2 | `register-design-apis.sh` (1st real run) | version ID `v1` rejected: API Center names need 3–90 chars `[a-zA-Z0-9-]` | `versionId` `v1-0` in `design-apis.json` |
| 3 | `register-design-apis.sh` (2nd and 3rd run), `--dry-run` | API, version, definition `created/updated`; catalog `payments-api  design`; dry run changes nothing | — |
| 4 | `az apic api show`, `definition export-specification` + `diff` | stage `design`; `business-owner`, `data-classification=confidential`, `api-audience=internal`; spec identical to Git except trailing newline | — |
| 5 | Terraform `api_sources` (module api-center), targeted plan (role + apiSource) | `2 to add, 0 to change, 0 to destroy`; no App Service plan / web app change | owner: "Approve APIM PROD sync" |
| 6 | `terraform apply` (1st) | role assignment created; apiSource rejected: `targetEnvironmentId` full ARM ID — `correct format is /workspaces/{0}/environments/{1}` | service-relative `/workspaces/default/environments/<env>` |
| 7 | `terraform apply` (2nd) | apiSource `apim-prod` created 12:15 UTC; Orders API (IDs generated, numeric) with versions `v1`, `v2`, stage `production`, deployments to `prod` (`…/orders/v1`, `…/orders/v2`), OpenAPI 3.0.0 specs imported (2 paths each) | — |
| 8 | `linkState` (14:21, 14:59, 15:15 local) | `syncing` throughout although the inventory was complete | documented (doc 09 Step 3); success judged by inventory |
| 9 | APIM PROD → *API Center* blade (owner screenshot) | onboarding card "Synchronize APIs" still shown — the blade does not display API-Center-side integrations | doc 09: do not press it (would create a 2nd, unmanaged source) |
| 10 | targeted plan `-target=module.api_center` | `1 to change`: environment `prod` `server.type` `azure-api-management` → `Azure API Management`; the integration had rewritten it at 12:15:54 UTC | module uses `azure-api-management`; plan now: `dev` metadata-only in-place update (owner approval pending) |
| 11 | `az rest DELETE …/apis/swagger-petstore` (owner approved) | deleted; `GET` → `404`; inventory: `payments-api`, Orders API | — |
| 12 | portal baseline: portal URL, `az ad app list`, role assignments on the API center | `404`; no `apic-<prefix>-<suffix>-apic-aad`; none | owner configures Entra ID in the Azure portal (doc 10 Step 2) |
| 13 | data plane via `az account get-access-token --resource https://azure-apicenter.net` | `AADSTS65002` (Azure CLI not pre-authorized for the data plane) → empty bearer → `401` (the baseline `401` was not meaningful) | browser validation only (doc 10) |
| 14 | owner: "approve" → `terraform apply /tmp/tfplan-apic-envtype`; plan `-target=module.api_center` | `0 added, 1 changed`; then `No changes` | — |
| 15 | owner configured portal Entra ID; re-check | portal `200`; app registration single tenant, SPA redirect = portal URL, 0 secrets; Data Reader → owner; anonymous view "Sign in required", no APIs | signed-in check by the owner (lab account not in the agent's browser) |
| 16 | owner signs in to the portal (lab account), consent once | Orders API and Payments API listed; screenshot `evidence/azure/phase-10/api-center-portal-signed-in.png` (browser bar cropped) | Orders card empty: synced `summary` = null, `description` = APIM version set description (cosmetic) |

### J-11.1 Phase 11a — Spectral ruleset, oasdiff gate, `api-governance` workflow
| # | Command | Actual result | Fix |
|---|---|---|---|
| 1 | spec survey (`js-yaml`): info keys, servers, security, error responses of the 3 contracts | consistent: `x-` metadata, `https://{apimHost}/<api>/v<n>`, `subscriptionKey`+`bearerAuth`, problem+json, 401/429 everywhere | rules encode these conventions |
| 2 | `spectral lint` with the lab ruleset on `openapi/*.yaml` | `No results with a severity of 'error' found!`, 0 warnings | — |
| 3 | lint `noncompliant.yaml` (`-f json`) | 20 findings; all lab rules except `lab-security-subscription-key`, `lab-info-owning-team` (need security present / a value) | 2nd fixture `noncompliant-security.yaml` |
| 4 | `test-ruleset.sh` | `PASS` ×3; with a wrong `# expect:` → `FAIL`, `missing: lab-made-up-rule`, `unexpected: lab-security-subscription-key`, exit 1 | — |
| 5 | `check-breaking.sh` cases (no change / v1 operation removed / design operation removed / v1 file deleted / err-ignore entry) | `PASS` / `FAIL` exit 1 / `WARN` / `FAIL … removed while stage production` / `PASS` | — |
| 6 | `OASDIFF_FORMAT=githubactions` | annotation indented by the script and pointing at the temp base copy | no indent for non-text formats; temp path → `openapi/` |
| 7 | `install-tools.sh --oasdiff-only`; full run | oasdiff only; full run unchanged | — |
| 8 | `actionlint` 1.7.12 (darwin_arm64, checksum OK, temp dir) | no findings, 7 workflows | — |
| 9 | stage check `x-lifecycle-stage` | orders-v2 `development` in Git vs `production` in API Center (PROD sync) | owner decision |
| 10 | PR #24 → `api-governance` run `48070613775` | ✓ all steps; `sha256 OK oasdiff_1.42.0_linux_amd64.tar.gz`; self-test `PASS` ×3; lint 0 errors; gate vs `origin/main` `PASS` ×3 | — |
| 11 | demo draft PR #25 (v1 `DELETE /orders/{orderId}` removed) → run `48070796602` | ✗ only at *Breaking-change gate*: `FAIL openapi/orders-v1.yaml (stage production)`; annotation `openapi/orders-v1.yaml api-removed-without-deprecation` on the PR | PR closed unmerged, branch deleted |
| 12 | owner approved: `orders-v2.yaml` `x-lifecycle-stage` → `production` | lint 0 errors; gate vs `origin/main` `PASS` (base stage still `development`); from now on v2 is protected | — |
| 13 | PR #24 (+ v2 stage) runs `48074724028` / `48074724192` ✓ → squash-merged `653dd05`; `main` runs `48074895619`, `48074895513` ✓ | — | — |
| 14 | ruleset `protect-main` read → add `api-governance` (app 15368) → `PUT` | before/after: only `rules` changed; `rules/branches/main` → `["build-and-test","api-governance"]` | owner approved |

### J-11.2 Phase 11b — Entra apps, policy fragments, product security profile (DEV)
| # | Command | Actual result | Fix |
|---|---|---|---|
| 1 | `entra-orders-api.sh --dry-run` | 2 apps to create | — |
| 2 | `entra-orders-api.sh` (1st) | DEV app created, then `az rest: argument --body/-b: expected one argument` | helper passed `--query` as body; empty body for GETs |
| 3 | 2nd / 3rd run | rest created (SPs, PROD app, 7 assignments) / only `ok` lines | — |
| 4 | `az account get-access-token --scope api://<appId>/.default` (dev, prod) | `ver 2.0`, `aud` appId, `roles [Orders.Write, Orders.Read]`, `scp Orders.Access` | — |
| 5 | probe: fragment + named value created in DEV, extracted to a temp dir, deleted | fragment XML stored as JSON string with CRLF in `policyFragmentInformation.json`; named value **value extracted** | artifacts authored in that form; per-environment value reset by `normalize-artifacts.py` |
| 6 | `cli.sh publish dev --dry-run` / publish | named values → fragments → service/product policy; `23 creates/updates, 7 patches, 0 deletes` | — |
| 7 | `apim-smoke-test.sh dev` | **24 passed, 0 failed** (401 no key/token, problem+json, 429 at call 62 + `Retry-After: 36`, CRUD with token) | — |
| 8 | `cli.sh extract` ×2 | 1st: only missing final newline in 5 fragment files; 2nd: identical | adopted the CLI format |
| 9 | 403 test: administrator `Orders.Write` removed, token for `api://<appId>/.default` | token still had `Orders.Write` (CLI cache) → POST created an order (deleted) | — |
| 10 | token for `api://<appId>/Orders.Access` 30 s after removal | still `Orders.Write` (Entra propagation) → order created (deleted) | — |
| 11 | token for `<appId>/.default` 3 min after removal | `roles [Orders.Read]`; GET 200; POST **403** problem+json `The access token has no Orders.Write role.`; Write role restored by the script | documented (doc 12 Troubleshooting) |
| 12 | `gh variable set ORDERS_API_CLIENT_ID` (dev, prod); `cli.sh publish prod --dry-run` | variables set; PROD plan `23 creates/updates, 7 patches, 0 deletes`, tokens rendered | `cli.sh` no longer prints the client id (public logs) |
| 13 | `actionlint` | no findings (7 workflows) | Toolkit publish smoke gets `ORDERS_API_CLIENT_ID` |
| 14 | PR #27 checks ✓ → merged `725a7bf` → `apiops-cli-publish` run `48258684586` | `publish (dev)` ✓: incremental `9 creates/updates, 0 deletes`; smoke with the CI identity's token (`Orders.Write,Orders.Read`) **24 passed**, first 429 at call 61 | — |
| 15 | owner-approved `prod` (approved via API on the owner's instruction) | publish ✓ (`9 creates/updates`); smoke `roles Orders.Read`: **create → 403 problem+json** ✓, all 401/read checks ✓; ✗ `invalid body (backend 400) → 403` | test bug: the invalid-body check is a write; with a read-only token the gateway rejects it first → run only with `Orders.Write` |
| 16 | local `READ_ONLY=true apim-smoke-test.sh prod` (administrator token) | 18 passed, 0 failed | fix PR |
| 17 | PR #28 merged `9cfaffe`; manual `apiops-cli-publish` run `48259636950` (full publish, no deletes) + owner-approved `prod` | ✓ DEV `23 creates/updates, 7 patches, 0 deletes`, smoke **24 passed**; PROD same plan, smoke `roles Orders.Read` **19 passed, 0 failed** incl. create → 403 | — |
| 18 | named value `orders-api-client-id` per env vs app registration; DEV token sent to PROD | DEV and PROD each match their own app; PROD → **401 `Audience is not valid`** | environment isolation verified |

### J-11.3 Phase 11c — API Center analysis of the registered inventory
| # | Command | Actual result | Fix |
|---|---|---|---|
| 1 | Learn: managed API analysis | default `spectral:oas`; Free plan: 1 profile; ruleset deployment documented via VS Code only | — |
| 2 | `GET …/analyzerConfigs` (`2024-06-01-preview`); `POST …/exportRuleset` | profile `spectral-openapi` (active, filter openapi/asyncapi); ruleset `extends: [['spectral:oas', all], 'spectral:asyncapi']` | — |
| 3 | `apic-extension` source: `az apic api-analysis import-ruleset` exists only in 1.2.0b3 (beta) | lab has 1.1.0 (no upgrade without approval, rule 9) | call the ARM operation directly |
| 4 | export the 3 registered definitions; lint with the contract ruleset | Payments clean; Orders v1/v2: `lab-info-metadata-present`, `lab-server-apim-versioned`, `lab-security-subscription-key`, `oas3-valid-media-example` | runtime specs are APIM exports → ruleset split (ADR-026) |
| 5 | `api-style.yaml` + `.spectral.yaml` (extends); `test-ruleset.sh` | `PASS` ×3 (CI behaviour unchanged) | — |
| 6 | `importRuleset` `inline-yaml` (style guide) ×3 | `202`; export unchanged after 10 min; later `429 Ruleset import is already in progress`; operation result `Terminated … Internal error occurred during ruleset import.` | — |
| 7 | `inline-yaml` with the unchanged default ruleset | `Terminated`: `Property '\ufeffextends' has not been defined and the schema does not allow additional properties.` | service defect |
| 8 | `inline-json` default; base64 yaml/json | `Unexpected character … \ufeff` / `Error reading JObject … String` | — |
| 9 | `inline-zip` (VS Code extension format, `microsoft/vscode-azureapicenter`) with `2024-06-01-preview` and `2024-03-15-preview` | `400 Only inline JSON and YAML rulesets are supported.` | stopped; profile unchanged (default ruleset) |
| 10 | `deploy-apic-ruleset.sh` | now polls the operation and reports the service error; dry run shows the diff | — |
| 11 | `lint-apic-inventory.sh` | Payments 0; Orders v1 5, v2 2 errors — all `oas3-valid-media-example` | — |
| 12 | trace of the invalid examples | `apim-artifacts/apis/orders-v1/specification.yaml`: `id: string`, `quantity: 0` (generated by APIM at import, Phase 7); `openapi/orders-v1.yaml` has no examples | remediation proposed (contract examples) |
