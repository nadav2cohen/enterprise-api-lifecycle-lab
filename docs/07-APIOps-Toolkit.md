# 07 — Original APIOps Toolkit

> Status: **Phase 8 implemented.** Local extract/publish validated against DEV; PROD publish runs through the `apiops-toolkit-publish` workflow (approval gate).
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

## 7.0 Role of the Toolkit in this lab
The original APIOps Toolkit (`Azure/apiops`, extractor + publisher) was **archived on 2026-08-27**; v7.0.4 is final (ADR-008).
The lab uses it for the classic brownfield story — *portal changes in DEV → extract → pull request → publish to PROD* — and
as the migration starting point for the APIOps CLI (Phase 9, doc 08). It owns `apiops/toolkit/` only; the CLI owns
`apim-artifacts/`. Both publish through the same concurrency groups (`apim-dev`, `apim-prod`), so they never run at the same time
against one instance.

| Path | Purpose |
|---|---|
| `apiops/toolkit/configuration.extractor.yaml` | Extract filter: excludes Terraform-owned loggers/diagnostics/named values (ADR-016), subscriptions and built-in groups (ADR-021) |
| `apiops/toolkit/artifacts/` | Extracted APIM DEV configuration (source of truth for the Toolkit flow) |
| `apiops/toolkit/configuration.prod.yaml` | PROD overrides: `apimServiceName`, backend URLs/titles, API `serviceUrl` (`{#TOKEN#}` placeholders) |
| `scripts/apiops/toolkit.sh` | Runs extractor/publisher identically locally and in CI; renders the override tokens |
| `.github/workflows/apiops-toolkit-extract.yml` | Manual: extract DEV → branch → PR |
| `.github/workflows/apiops-toolkit-publish.yml` | On merge: publish DEV → PROD (required reviewer) + gateway smoke tests |

```mermaid
flowchart LR
  P["Portal change in APIM DEV"] --> X["apiops-toolkit-extract<br/>OIDC id-gh-apiops-dev"]
  X --> PR["Pull request<br/>apiops/toolkit/artifacts"]
  PR -->|review + merge| D["publish (dev)<br/>COMMIT_ID mode"]
  D --> G{{"prod environment<br/>required reviewer"}}
  G --> R["publish (prod)<br/>configuration.prod.yaml<br/>OIDC id-gh-apiops-prod"]
  R --> S["smoke test (read-only)"]
```

## Step 1 — Install and verify the pinned Toolkit
- **Directory:** repository root. **Command:** `./scripts/prerequisites/install-tools.sh` (SHA-256 of every release asset is pinned).
- **Expected / Actual (Phase 1):** `sha256 OK`; `Extractor version is 7.0.4.` (journal J-5.1).
- Windows: download `extractor-win-x64.zip` / `publisher-win-x64.zip` from the v7.0.4 release and verify with `Get-FileHash`.

## Step 2 — Extractor configuration (what is extracted)
- Toolkit settings are read from environment variables. `scripts/apiops/toolkit.sh` sets: `AZURE_SUBSCRIPTION_ID`,
  `AZURE_RESOURCE_GROUP_NAME`, `API_MANAGEMENT_SERVICE_NAME`, `API_MANAGEMENT_SERVICE_OUTPUT_FOLDER_PATH`,
  `API_SPECIFICATION_FORMAT=OpenAPIV3Yaml`, `ARM_API_VERSION=2024-05-01` (default would be `2022-04-01-preview`),
  `CONFIGURATION_YAML_PATH`, and `AZURE_BEARER_TOKEN` from the current `az` login (no client secret anywhere).
- **Filter semantics (v7.0.4):** a missing key extracts everything of that type; a list containing a non-existent name
  (`- ignore`) extracts nothing — an empty list does not work (.NET configuration treats it as missing).
- **Actual (2026-12-08):** unfiltered extract → 22 files incl. `loggers/`, `diagnostics/`, `named values/<id>` (secret flag only,
  no value), 2 `subscriptions/` (no keys), product group link. Filtered → 14 files; the extractor logs one `Skipping … not in
  configuration` / `system group` / `master subscription` warning per excluded item (12).

## Step 3 — Extract APIM DEV into Git (local)
```bash
source scripts/setup/lab-shell.sh && ./scripts/setup/verify-context.sh
./scripts/apiops/toolkit.sh extract
git status -- apiops/toolkit/artifacts
```
- The script extracts into an empty temporary folder and then replaces `apiops/toolkit/artifacts`, so entities deleted in APIM
  also disappear from Git.
- **Expected:** `apis/orders-v1|orders-v2/{apiInformation.json,policy.xml,specification.yaml}`, `backends/orders-api-v1|v2`,
  `policy.xml`, `products/orders/{productInformation.json,apis/…}`, `tags/Orders`, `version sets/orders`.
- **Actual (2026-12-08):** exactly those 14 files; ~9 s.
- **Toolkit folder names contain spaces** (`version sets/`, `named values/`, `policy fragments/`); the CLI uses camelCase
  (`versionSets/` …) — compared in Phase 9.
- `specification.yaml` is APIM's export, not the design-first file in `openapi/`: `servers` points at the DEV gateway and the
  `info.version` is the APIM version (`v1`). Governance (Phase 11) lints the design-first files.

## Step 4 — Publish (local) and dry run
```bash
DRY_RUN=true ./scripts/apiops/toolkit.sh publish dev    # lists "Putting …" per artifact, changes nothing
./scripts/apiops/toolkit.sh publish dev
DRY_RUN=true ./scripts/apiops/toolkit.sh publish prod   # renders configuration.prod.yaml, reads PROD, changes nothing
```
- v7.0.4 supports `DRY_RUN=true` (shown in its configuration summary; not in the archived docs).
- **Actual (2026-12-08):**
  - Dry run proved non-mutating: a backend title edited only in the artifacts was **not** changed in DEV.
  - Real publish to DEV: 12 `Putting …`, exit 0. Round trip *DEV → Git → DEV → Git* produced **identical** files; smoke 16/16.
  - PROD dry run: 12 planned PUTs; trace log shows `Found override for backends/orders-api-v1|v2, apis/orders-v1|v2`; PROD still
    0 APIs afterwards.
- **Overrides:** `configuration.prod.yaml` uses `{#NAME#}` tokens (same syntax as the Toolkit samples). `toolkit.sh` replaces them
  from environment variables and fails on any unresolved token (including tokens inside comments). `WEB_APP_HOST` is derived as
  `<WEB_APP_NAME>.azurewebsites.net` because the APIOps identity cannot read the web app (ADR-018); set `WEB_APP_HOST` to override.

## Step 5 — GitHub workflows
- **GitHub Environment variables** (`dev`, `prod`; identifiers, not secrets): `AZURE_CLIENT_ID_APIOPS`, `APIM_NAME`,
  `APIM_RESOURCE_GROUP` added in Phase 8 from Terraform output `github_variables`
  (`terraform -chdir=infrastructure/terraform/environments/<env> output -json github_variables`), plus the Phase 6 variables.
- **Extract:** Actions → *apiops-toolkit-extract* → *Run workflow* (branch `main`; the `dev` environment allows only `main`).
  The repository setting *Allow GitHub Actions to create and approve pull requests* is **off** in this lab
  (`can_approve_pull_request_reviews: false`); the workflow then pushes `apiops/toolkit-extract-<run-id>` and links the compare
  page in the job summary. PRs created with `GITHUB_TOKEN` do not trigger other workflows (GitHub rule).
- **Publish:** runs on merge to `main` when `apiops/toolkit/artifacts/**` or `configuration.*.yaml` change; `publish (dev)` then
  `publish (prod)` after approval in the `prod` environment. Push runs use `COMMIT_ID=<sha>` (only changed artifacts; deleted
  folders are deleted in APIM); manual runs publish everything. Each job runs the gateway smoke test (PROD: `READ_ONLY=true`,
  which skips the create/delete round trip). The smoke test creates its `orders-<env>-smoke` subscription when missing.
- **Validation:** `actionlint` 1.7.12 → no findings.
- **Actual (2026-12-08):**
  - Publish run `48013853696`: `publish (dev)` ✓; `publish (prod)` (approved) published 12 artifacts with PROD overrides; the first
    smoke attempt failed because a newly created subscription key was not yet accepted by the gateway (`401`), so the smoke test
    now waits for the key; re-run ✓ (`13 passed`).
  - Extract run `48014728045` after a DEV product-description change: branch with exactly one changed file
    (`products/orders/productInformation.json`); PR opened from the compare page (PR #16).
  - PR #16 merged → run `48015091265`: DEV ✓, PROD ✓ after approval. Commit mode sent **only** `products/orders` to each instance
    (the v7.0.4 docs say configuration-defined artifacts are also included; v7.0.4 did not re-put them). PROD description verified.

## Troubleshooting
| Symptom | Cause / fix |
|---|---|
| `unresolved tokens in …configuration.prod.yaml: X` | variable `X` missing in the GitHub Environment / shell, or a literal `{#X#}` in a comment |
| Loggers/diagnostics appear in artifacts | `CONFIGURATION_YAML_PATH` not set or key missing in the filter |
| `403 AuthorizationFailed` in CI | wrong `AZURE_CLIENT_ID_APIOPS` for the environment, or role missing (`az role assignment list --assignee <principal>`) |
| `AADSTS700213` | federated credential subject — see doc 18 §18.2 |
| Deleting an API in Git does nothing | Toolkit deletes only in `COMMIT_ID` mode and only when the whole API folder (information file) is removed |

## Security
- No secrets: OIDC token → ARM bearer token at run time; named-value secrets are never extracted (filter) and secret values are
  never exported by APIM anyway; subscription keys are read only by the smoke test (`listSecrets`) and not printed.
- The Toolkit is archived: no security fixes. Keep it pinned and checksum-verified, and plan the CLI migration (Phase 9).

## References
- APIOps Toolkit v7.0.4: https://github.com/Azure/apiops/releases/tag/v7.0.4 (extractor/publisher docs under `docs/apiops/3-apimTools`)
- Sample configuration files: `configuration.extractor.yaml`, `configuration.prod.yaml` in the v7.0.4 tag
