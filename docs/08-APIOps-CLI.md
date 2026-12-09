# 08 — APIOps CLI

> Status: **Phase 9 implemented.** Local extract/publish/dry runs validated on DEV (and PROD dry run); CI runs recorded in the journal (J-9.1).
> Every step follows the standard template below. *Expected* and *Actual* results are kept separate.

<!--
Step template:
## Step N — Title
- Objective / Why
- Prerequisites / Required permissions
- Directory
- Commands (macOS/Linux bash) + Windows PowerShell alternative
- Configuration files / variables
- Azure Portal / GitHub UI navigation
- Expected output
- Actual output (sanitized)
- Validation (command + actual result)
- Troubleshooting / common errors
- Security considerations / cost
- Rollback / cleanup
- References
-->

## 8.0 Role of the CLI
`@azure-tools/apiops-cli` (MIT, maintained by the APIM product team) is the successor of the archived Toolkit (ADR-008).
From Phase 9 it is the **automatic publisher**: merging a change under `apim-artifacts/` publishes DEV, then PROD after approval
(ADR-022). Version **1.0.5** is pinned in `package-lock.json` and installed with `npm ci` (never `npm install`/`latest`).

| Path | Purpose |
|---|---|
| `apiops/cli/configuration.extractor.yaml` | Extract filter (what Git owns) |
| `apim-artifacts/` | CLI artifact tree — source of truth for APIM child configuration |
| `apiops/cli/configuration.prod.yaml` | PROD overrides (backend URLs/titles, API `serviceUrl`); `{#[TOKEN]#}` placeholders |
| `scripts/apiops/cli.sh` | extract / publish / dry run, identical locally and in CI; token rendering; commit guard |
| `scripts/apiops/normalize-artifacts.py` | Rewrites absolute ARM IDs to instance-relative IDs after extract |
| `.github/workflows/apiops-cli-extract.yml` | Manual: extract DEV → branch → PR |
| `.github/workflows/apiops-cli-publish.yml` | On merge: dry run → publish → smoke, DEV then PROD (required reviewer) |

Authentication: `DefaultAzureCredential` — the Azure CLI login locally, the `azure/login` OIDC session in CI. No secrets.

## Step 1 — `apiops init` (evaluated, not adopted as-is)
- **Command (scratch repo):** `npx apiops init --ci github-actions --non-interactive --environments dev,prod`
- **Actual (2026-12-08):** created `run-apiops-extractor.yml`, `run-apiops-publisher.yml`, `configuration.{extractor,dev,prod}.yaml`,
  three Copilot prompt files, `APIOPS-WORKFLOW-IDENTITY-SETUP.md`, `package.json` (`"@azure-tools/apiops-cli": "latest"`).
- **Why not committed as generated:** unpinned CLI (`latest`, `npm install`) and actions (`@v5`); identifiers stored as secrets;
  push publishes DEV only (PROD only by manual dispatch); third-party token action. The lab keeps the generated *structure*
  (dry run before publish, token validation, extract → PR) in hardened workflows. Use the generated files as a starting point in a
  customer repository, then apply the same hardening (doc 13).

## Step 2 — Filter (what is extracted) — tested decisions
```yaml
loggers: []        # Terraform-owned (ADR-016)
diagnostics: []
namedValues: [entra-tenant-id, orders-api-client-id]   # allow-list since Phase 11b (doc 12); see below
subscriptions: []  # never promoted (ADR-021); includes the built-in "master"
groups: []         # built-in groups
gateways: []       # managed gateway
```
- Key omitted = include all; `[]` = include none; lists accept wildcards and quoted `'!exclusions'`.
- **Unfiltered** extract: 35 resources incl. loggers, diagnostics, 3 subscriptions, groups, the managed gateway, and Terraform's
  secret named value with `"value": "*** REDACTED ***"` — a dry-run publish planned `PUT NamedValue/<id>`, i.e. it would overwrite
  the real secret. Named values are therefore an **explicit allow-list** (Phase 11b: `entra-tenant-id`, `orders-api-client-id`; values
  reset to a placeholder by `normalize-artifacts.py`, set per environment by the overrides — doc 12).
- Named-value filters match the **resource ID** (random for `Logger-Credentials--*`), not the display name:
  `'!Logger-Credentials--*'` did not exclude it.
- **Do not use API sub-filters** (`apis: [{orders-v1: {operations: []}}]` or `schemas: []`): with any sub-filter the CLI exports a
  reduced specification (209 vs 827 lines; schema `$ref`s, `maxLength`, `pattern` missing). Publishing it stripped the contract in
  DEV (restored from Git, J-9.1). A wildcard sub-filter key (`'*':`) is ignored.
- **Actual:** filtered extract → 23 resources, 25 files (APIs with operations, schemas, tag descriptions; backends; product with
  `apis.json`/`groups.json`; tag; version set; global policy).

## Step 3 — Extract (local)
```bash
source scripts/setup/lab-shell.sh && ./scripts/setup/verify-context.sh && npm ci
./scripts/apiops/cli.sh extract
git status -- apim-artifacts
```
- Extracts into a temporary folder, rewrites absolute ARM IDs (`/subscriptions/<id>/resourceGroups/<rg>/providers/
  Microsoft.ApiManagement/service/<apim>/apiVersionSets/orders` → `/apiVersionSets/orders`) and replaces `apim-artifacts/`.
  Reason: 29 of 37 extracted files contained the source subscription ID (`id`, `apiVersionSetId`, `tagId`, `scope`, `loggerId`),
  which must not be committed to a public repository (CLAUDE.md rule 8) and is noise in PR diffs. The relative form was published
  to DEV and verified (contract unchanged, smoke 16/16).
- **Schema-ID churn:** APIM regenerates the API **schema ID** on every specification import, so after any publish the next
  extract renames `apis/<api>/schemas/<id>/` and rewrites `schemaId` in every operation file. Publishing that churn incrementally
  to PROD would PUT operations referencing a schema ID PROD does not have (J-9.2 #7). `cli.sh extract` therefore runs
  `suppress-schema-churn.py`: for each API whose **specification is unchanged** against `HEAD`, operation files that differ only in
  `schemaId`/`typeName` and an unchanged schema document are restored from Git. Real changes are kept (a changed specification
  keeps all its operation/schema changes and the publish re-imports the spec). Rewriting schema IDs to fixed names was tested and
  **rejected** (APIM created an extra schema and the contract changed; J-9.1).

## Step 4 — Dry run and publish
```bash
./scripts/apiops/cli.sh publish dev --dry-run
./scripts/apiops/cli.sh publish prod --dry-run      # renders configuration.prod.yaml, changes nothing
./scripts/apiops/cli.sh publish dev
COMMIT_ID=$(git rev-parse HEAD) ./scripts/apiops/cli.sh publish dev --dry-run   # incremental
```
- **Incremental (`COMMIT_ID`):** CLI 1.0.5 diffs `<commit>~1..<commit>` (source: `dist/services/git-diff-service.js`), i.e. the
  changes *in* that commit — pass the merge commit (`github.sha`), not `github.event.before` as the upstream docs example shows.
  If the commit or its parent is missing (shallow clone) the CLI only **warns and publishes nothing**; `cli.sh` checks both first.
  `cli.sh` adds `--delete-unmatched` only together with `--commit-id` (deletes what the commit removed).
- **Never run a full-scope `--delete-unmatched` here:** the dry run planned 8 deletes — both Terraform loggers and diagnostics,
  the logger named value and all subscriptions including `master` (it cannot be combined with `--filter`).
- **Permissions:** besides API Management Service Contributor on the instance, the CLI needs **Reader on the resource group**
  (its pre-flight check reads the RG; not skippable in 1.0.5). Terraform grants both to `id-gh-apiops-<env>` (ADR-018, J-9.2).
- **Actual (2026-12-08):** DEV dry run `15 creates/updates, 7 patches, 0 deletes`; PROD dry run identical, overrides rendered;
  real full publish to DEV → Toolkit view of DEV identical to Git, smoke 16/16; incremental dry runs (dev, prod) OK; guard
  `commit … not found` for an unknown SHA.

## Step 5 — GitHub workflows
- Same GitHub Environment variables as the Toolkit (Phase 8). Node 24 via `actions/setup-node` (pinned SHA, v7.2.0).
- `apiops-cli-publish`: on merge (paths `apim-artifacts/**`, `apiops/cli/configuration.*.yaml`) → per environment: dry run →
  publish → smoke (PROD read-only). Concurrency groups `apim-dev` / `apim-prod` are shared with the Toolkit workflows.
- `apiops-toolkit-publish` is **manual-only** since Phase 9 so a merge never publishes two trees (ADR-022).
- `apiops-cli-extract`: manual; pushes `apiops/cli-extract-<run>` and opens/links a PR (see doc 07 Step 5 for the Actions PR setting).
- **Actual (2026-12-08):** publish run `48024538024` (first CLI promotion, approved) and the brownfield loop: DEV backend change →
  extract run `48031244618` (9 churn items suppressed) → PR #21 (1 file) → run `48031562709` → approved PROD: `PUT Backend/orders-api-v2`
  only, PROD URL kept, smoke 13/13.

## Troubleshooting
| Symptom | Cause / fix |
|---|---|
| Spec in APIM lost `$ref`/schemas after publish | artifacts came from an extract with API sub-filters — re-extract without them, re-publish |
| Every extract shows changed `schemaId` | expected after a spec re-import (Step 3) |
| Incremental publish does nothing | commit or parent not in the clone (`fetch-depth`); `cli.sh` fails early |
| `Unresolved tokens` | variable missing in the GitHub Environment/shell, or a literal token inside a comment |
| Named value secret overwritten with `*** REDACTED ***` | named values were not excluded; restore the secret (Terraform apply for logger credentials) |

## References
- CLI v1.0.5 docs: https://github.com/Azure/apiops-cli/tree/v1.0.5/docs (commands/extract.md, publish.md, guides/environment-overrides.md,
  filtering-resources.md, token-substitution.md); changelog `node_modules/@azure-tools/apiops-cli/CHANGELOG.md`.
