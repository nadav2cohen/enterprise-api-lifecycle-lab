# 04 — Git and GitHub Setup

> Status: **Validated 2026-12-07** (steps 4.1–4.8). Placeholders: `<owner>` = GitHub user/org, `<repo>` = repository name.
> Commands run from the **repository root** in a lab shell (`source scripts/setup/lab-shell.sh`).
> Reference build: `<owner>` = `nadav2cohen`, `<repo>` = `enterprise-api-lifecycle-lab`, **public** repository on GitHub Free (ADR-010).

## 4.1 Concepts and branch strategy

| Element | Lab choice | Why |
|---|---|---|
| Repository | One monorepo (app, OpenAPI, APIM artifacts, Terraform, workflows, docs) | Simple to reproduce; see 4.10 for the enterprise multi-repo split |
| Branching | Trunk-based: `main` + short-lived `feature/*` branches | No long-lived environment branches; the **same commit** is promoted DEV → PROD |
| Merge | Squash merge only, branch auto-deleted | Linear, reviewable history; one commit per change |
| Protection | Ruleset `protect-main` (PR required, status check required, no force push, no deletion, **no bypass**) | Git is the source of truth; nobody (including admins) changes `main` without a PR |
| Environments | `dev` (main only), `prod` (main only + required reviewer) | Promotion gate for simulated PROD |
| Releases | Annotated tags `vX.Y.Z` + GitHub Releases | Immutable reference for rollback |

## 4.2 Step 1 — Install and authenticate Git and GitHub CLI
Installation: doc 02. Authentication (browser + MFA; no tokens are ever pasted):
```bash
gh auth login --hostname github.com --git-protocol https --web -s workflow,read:user,user:email
gh auth status
gh api user --jq '.login'
gh api user/emails --jq '.[] | {email, primary, verified}'      # confirms the account owns the expected e-mail
```
**Actual:** login `nadav2cohen`, plan `free`, 2FA enabled; expected e-mail is primary and verified (evidence/phase-0/github-account-verification.md).

| Scope requested | Why |
|---|---|
| `repo` (default) | create/push the repository |
| `workflow` | push files under `.github/workflows/` |
| `read:user`, `user:email` | verify account ownership of the expected e-mail |

## 4.3 Step 2 — Initialize the local repository and commit identity
```bash
git init -b main
git config --local user.name "<Your Name>"
# Public repo: use your GitHub no-reply address so your personal e-mail is not published (ADR-013)
git config --local user.email "$(gh api user --jq '"\(.id)+\(.login)@users.noreply.github.com"')"
git config --local --list | grep '^user\.'
```
PowerShell:
```powershell
git init -b main
git config --local user.name "<Your Name>"
$id = gh api user --jq '.id'; $login = gh api user --jq '.login'
git config --local user.email "$id+$login@users.noreply.github.com"
```
**Actual:** `user.email=<id>+nadav2cohen@users.noreply.github.com` (local scope only).

**Optional — repository-scoped credentials (multi-account workstations).** If the OS keychain may hold credentials of a different
GitHub account, make this repository authenticate through the lab's GitHub CLI profile only:
```bash
git config --local credential.https://github.com.helper ""
git config --local --add credential.https://github.com.helper '!f() { GH_CONFIG_DIR="$HOME/.config/gh-apilab" gh auth git-credential "$@"; }; f'
printf 'protocol=https\nhost=github.com\n\n' | git credential fill | grep '^username='     # expect your lab account
```
**Actual:** `username=nadav2cohen`.

## 4.4 Step 3 — Pre-commit hygiene (every commit)
```bash
git add -A
git status --short
./scripts/validation/sanitize.sh <evidence or doc files you changed>     # masks IDs, tenant domain, e-mails, keys
git diff --cached --name-only -z | xargs -0 grep -n -I -i -E 'AccountKey=|client_secret|-----BEGIN|ghp_|gho_|github_pat_' || echo clean
```
`.gitignore` excludes `config/lab.env`, `*.tfvars`, `*.tfstate*`, `.terraform/`, `bin/`, `obj/`, `publish/`, logs.
**Actual (first commit):** the scan found the owner's personal e-mail in 4 documentation files → replaced by `<owner-personal-email>`
via `sanitize.sh` (pattern added to `SANITIZE_EXTRA_PATTERNS` in the git-ignored `config/lab.env`) → re-scan clean.
Four obsolete `.gitkeep` files were removed. 116 files staged.

## 4.5 Step 4 — First commit, create the repository and push
```bash
git commit -m "feat: initial lab scaffold" -m "Co-authored-by: …"      # see repository history for the full message
./scripts/setup/verify-context.sh --github-only
gh repo create <owner>/<repo> --public \
  --description "Enterprise Azure API lifecycle management & APIOps hands-on lab" \
  --source . --remote origin --push
git remote -v
gh repo view <owner>/<repo> --json visibility,defaultBranchRef,url
```
**GitHub UI alternative:** github.com → **+** → **New repository** → Owner `<owner>`, name `<repo>`, **Public**, *do not* add README/.gitignore/license
(the local repo already has them) → **Create repository** → then locally:
`git remote add origin https://github.com/<owner>/<repo>.git && git push -u origin main`.

**Actual:** commit `4843b24` (116 files, author `Nadav Cohen <…@users.noreply.github.com>`);
`https://github.com/nadav2cohen/enterprise-api-lifecycle-lab` created, `visibility: PUBLIC`, default branch `main`, push `* [new branch] HEAD -> main`.

## 4.6 Step 5 — Repository security settings

| # | Setting | CLI | GitHub UI | Actual |
|---|---|---|---|---|
| 1 | Squash merge only, auto-delete head branches, wiki/projects off | `gh api -X PATCH repos/<owner>/<repo> -F allow_merge_commit=false -F allow_rebase_merge=false -F allow_squash_merge=true -F delete_branch_on_merge=true -F has_wiki=false -F has_projects=false` | Settings → General → Pull Requests / Features | applied |
| 2 | Secret scanning + **push protection** | `gh api -X PATCH repos/<owner>/<repo> --input -` with `{"security_and_analysis":{"secret_scanning":{"status":"enabled"},"secret_scanning_push_protection":{"status":"enabled"}}}` | Settings → Advanced Security → Secret Protection | `enabled` / `enabled` |
| 3 | Dependabot alerts + security updates | `gh api -X PUT repos/<owner>/<repo>/vulnerability-alerts` ; `gh api -X PUT repos/<owner>/<repo>/automated-security-fixes` | Settings → Advanced Security → Dependabot | enabled |
| 4 | Default `GITHUB_TOKEN` **read-only**; Actions cannot approve PRs | `gh api -X PUT repos/<owner>/<repo>/actions/permissions/workflow -f default_workflow_permissions=read -F can_approve_pull_request_reviews=false` | Settings → Actions → General → Workflow permissions | `{"default_workflow_permissions":"read","can_approve_pull_request_reviews":false}` |
| 5 | Fork PR workflows need approval for **all external contributors** | `gh api -X PUT repos/<owner>/<repo>/actions/permissions/fork-pr-contributor-approval -f approval_policy=all_external_contributors` | Settings → Actions → General → Approval for running fork pull request workflows | `all_external_contributors` |
| 6 | Dependabot version updates | `.github/dependabot.yml` (github-actions, nuget; weekly) | Insights → Dependency graph → Dependabot | first runs started automatically |

## 4.7 Step 6 — CI workflow, CODEOWNERS and PR template

| File | Purpose |
|---|---|
| `.github/workflows/application-ci.yml` | Job **`build-and-test`**: restore, build (warnings = errors), unit/integration/contract tests, publish, upload artifacts. Runs on every PR to `main` and on pushes to `main`. `permissions: contents: read`; **never logs in to Azure** → safe for fork PRs. Actions pinned to commit SHAs. |
| `.github/CODEOWNERS` | Requests review from owners per path (replace with teams in an enterprise: `@<org>/api-platform-team`) |
| `.github/pull_request_template.md` | Change type, validation and security checklist, rollback plan |
| `.github/dependabot.yml` | Keeps pinned actions and NuGet packages current via PRs |

Action pins used (resolved 2026-12-07 with `gh api repos/<action>/commits/<tag> --jq .sha`):
`actions/checkout@3d3c42e5… # v7.0.1`, `actions/setup-dotnet@0f4a354d… # v6.1.0`, `actions/upload-artifact@cf430e03… # v7.0.2`.
Note: `gh api repos/azure/login/...` returned **HTTP 403 "Resource protected by organization SAML enforcement"** for an authenticated
token that is not SSO-authorized for the `Azure` org; resolve such pins unauthenticated (`curl https://api.github.com/repos/azure/login/...`).

**Actual:** first run `application-ci` on push `4843b24` → **success** (all steps green, 60 tests). Run:
`https://github.com/nadav2cohen/enterprise-api-lifecycle-lab/actions/runs/47815728819`.

## 4.8 Step 7 — Protect `main` with a ruleset
Created **after** the first CI run so the status check name `build-and-test` is known.
```bash
gh api -X POST repos/<owner>/<repo>/rulesets --input - <<'EOF'
{
  "name": "protect-main", "target": "branch", "enforcement": "active", "bypass_actors": [],
  "conditions": { "ref_name": { "include": ["~DEFAULT_BRANCH"], "exclude": [] } },
  "rules": [
    { "type": "deletion" },
    { "type": "non_fast_forward" },
    { "type": "pull_request", "parameters": { "required_approving_review_count": 0, "dismiss_stale_reviews_on_push": true,
      "require_code_owner_review": false, "require_last_push_approval": false,
      "required_review_thread_resolution": true, "allowed_merge_methods": ["squash"] } },
    { "type": "required_status_checks", "parameters": { "strict_required_status_checks_policy": false,
      "do_not_enforce_on_create": false,
      "required_status_checks": [ { "context": "build-and-test", "integration_id": 15368 } ] } }
  ]
}
EOF
```
(`integration_id` 15368 = GitHub Actions app.)

**GitHub UI:** Settings → Rules → **Rulesets** → **New branch ruleset** → name `protect-main`, Enforcement **Active**, Bypass list **empty**,
Target **Include default branch** → enable *Restrict deletions*, *Block force pushes*, *Require a pull request before merging*
(approvals 0, dismiss stale approvals, require conversation resolution, allowed merge method Squash), *Require status checks to pass*
→ add `build-and-test` (source GitHub Actions) → **Create**.

**Single-maintainer note (ADR-010):** a required approval count ≥ 1 cannot be met by the PR author alone. The lab therefore requires a PR and
a green status check but 0 approvals. **With a team, set `required_approving_review_count` ≥ 1 and `require_code_owner_review: true`.**

**Actual:** ruleset id `28930637`, `enforcement: active`, `bypass_actors: []`, rules `deletion, non_fast_forward, pull_request, required_status_checks`.
Validation of enforcement: see 4.9.

**Update (Phase 11a, 2026-12-08, owner approved):** `api-governance` (doc 11) added as a second required check. Read-modify-write so no
other rule changes:
```bash
RS=$(gh api repos/<owner>/<repo>/rulesets --jq '.[]|select(.name=="protect-main")|.id')
gh api repos/<owner>/<repo>/rulesets/$RS \
 | jq '{name,target,enforcement,conditions,bypass_actors,rules} | (.rules[]|select(.type=="required_status_checks").parameters.required_status_checks)
       += [{"context":"api-governance","integration_id":15368}]' \
 | gh api -X PUT repos/<owner>/<repo>/rulesets/$RS --input -
gh api repos/<owner>/<repo>/rules/branches/main --jq '.[]|select(.type=="required_status_checks")|[.parameters.required_status_checks[].context]'
```
**GitHub UI:** Settings → Rules → Rulesets → `protect-main` → *Require status checks to pass* → **Add checks** → `api-governance` → **Save changes**.
**Actual:** only `rules` changed (before/after comparison); effective rules for `main`: `["build-and-test","api-governance"]`.
The workflow has no path filter, so every PR produces the check; PRs opened before the change need a new push/rebase to get it.

## 4.9 Step 8 — GitHub Environments (DEV and simulated PROD)
```bash
# dev: deployable only from main
gh api -X PUT repos/<owner>/<repo>/environments/dev --input - <<< '{"deployment_branch_policy":{"protected_branches":false,"custom_branch_policies":true}}'
gh api -X POST repos/<owner>/<repo>/environments/dev/deployment-branch-policies -f name=main -f type=branch
# prod: main only + required reviewer
REVIEWER_ID=$(gh api users/<reviewer-login> --jq .id)
gh api -X PUT repos/<owner>/<repo>/environments/prod --input - <<EOF
{"wait_timer":0,"prevent_self_review":false,"reviewers":[{"type":"User","id":$REVIEWER_ID}],
 "deployment_branch_policy":{"protected_branches":false,"custom_branch_policies":true}}
EOF
gh api -X POST repos/<owner>/<repo>/environments/prod/deployment-branch-policies -f name=main -f type=branch
gh api repos/<owner>/<repo>/environments --jq '.environments[] | {name, rules: [.protection_rules[].type]}'
```
**GitHub UI:** Settings → **Environments** → **New environment** `dev` → Deployment branches and tags → *Selected branches and tags* → add `main`.
Repeat for `prod` and additionally tick **Required reviewers** → add the approver(s).

**Actual:** `dev` → rules `[branch_policy]`; `prod` → rules `[required_reviewers (nadav2cohen), branch_policy]`.
Environment variables (`AZURE_CLIENT_ID`, `AZURE_TENANT_ID`, `AZURE_SUBSCRIPTION_ID`, APIM names) are added in Phase 12 after the identities exist.
`prevent_self_review: false` because the lab has one maintainer; enterprises should set it to `true`.

## 4.10 Enterprise variant — splitting the monorepo
| Repository | Content | Owners | Pipelines |
|---|---|---|---|
| `orders-api` | `src/`, `tests/`, `openapi/` | product team | build/test, app deploy, spec lint, API Center registration |
| `apim-config` | `apim-artifacts/`, `apiops/`, policy fragments | API platform team (+ security as CODEOWNERS for policies) | APIOps extract/dry-run/publish, drift detection |
| `platform-infra` | `infrastructure/terraform` | cloud platform team | Terraform plan/apply |
| `api-governance` | Spectral rulesets, reusable workflows | architecture/governance | consumed by the other repos (`uses: <org>/api-governance/.github/workflows/lint.yml@v1`) |
Cross-repo promotion uses the spec version/tag from `orders-api` as input to `apim-config` PRs.

## 4.11 Troubleshooting
| Symptom | Cause | Fix |
|---|---|---|
| `remote: error: GH013: Repository rule violations found for refs/heads/main` | Direct push to protected `main` | Push a branch and open a PR (expected behaviour) |
| `refusing to allow an OAuth App to create or update workflow … without workflow scope` | Token lacks `workflow` scope | `gh auth refresh -h github.com -s workflow` |
| `GH007: Your push would publish a private email address` | Account blocks pushes with private e-mail | Use the no-reply address (4.3) and amend unpushed commits |
| `Resource protected by organization SAML enforcement (HTTP 403)` | Token not SSO-authorized for that org | Authorize SSO, or call the public API unauthenticated |
| Environment `required_reviewers` rejected | Private repo on Free/Pro/Team | Public repo, or GitHub Enterprise Cloud (doc 14 §14.4) |
