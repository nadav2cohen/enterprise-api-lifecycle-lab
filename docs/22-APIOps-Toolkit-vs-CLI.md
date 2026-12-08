# 22 — APIOps Toolkit vs APIOps CLI

> Status: **Phase 9 — measured on the lab instance (2026-12-08).**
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

## 22.1 Summary
| Aspect | APIOps Toolkit v7.0.4 | APIOps CLI 1.0.5 |
|---|---|---|
| Status | **Archived** 2026-08-27, final release | Maintained by the APIM product team (MIT) |
| Distribution | Self-contained binaries per OS (≈48–51 MB zip), SHA-256 pinned | npm package, Node ≥ 22, pinned via `package-lock.json` |
| Configuration | Environment variables (`API_MANAGEMENT_SERVICE_NAME`, …) | Command-line flags |
| Auth | `AZURE_BEARER_TOKEN` or `DefaultAzureCredential` | `DefaultAzureCredential` (Azure CLI / OIDC) |
| Dry run | `DRY_RUN=true` (undocumented in v7 docs; verified non-mutating) | `--dry-run`, JSON report with `--format json` |
| Incremental | `COMMIT_ID` (changes in the commit; deletes removed artifacts) | `--commit-id` (changes in the commit) + opt-in `--delete-unmatched` |
| Full-scope deletion | — | `--delete-unmatched` (dangerous with Terraform-owned resources; not used) |
| Filter | Name lists; non-existent name = none; no wildcards | `[]` = none, wildcards, `'!exclusions'`, API/workspace sub-filters, transitive dependencies |
| Overrides | `configuration.<env>.yaml`, `{#TOKEN#}`, `apimServiceName` key | Same layout, `{#[TOKEN]#}`; target from `--service-name` |
| Scaffolding | Sample workflows in the repo | `apiops init` (workflows, configs, Copilot prompt files) |
| API Center | — | `apiops apic extract/publish` (backup/restore) |

## 22.2 Artifacts for the same APIM DEV state
| Item | Toolkit (14 files) | CLI (25 files) |
|---|---|---|
| Folder naming | `version sets/`, `named values/`, `policy fragments/` (spaces) | `versionSets/`, `namedValues/`, `policyFragments/` |
| JSON shape | `{ "properties": … }` | `{ "id", "type", "name", "properties" }` — `id`/references are **absolute ARM IDs** (normalized in this lab) |
| API children | spec + policy | spec + policy + `operations/*`, `schemas/<id>`, `tagDescriptions/*` |
| Product links | `products/<p>/apis/<api>/productApiInformation.json` | `products/<p>/apis.json`, `groups.json` |
| Specification | identical OpenAPI 3.0.1 export (827 lines for v1) | identical — **unless an API sub-filter is used** (then reduced) |
| Policies | identical XML; mixed CRLF/LF | identical XML; CRLF |
| API properties | — | adds `a2aProperties`, `mcpProperties`, `jsonRpcProperties`, `agent`, `isAgent`, `backendId`, `effectivePath` |
| Secret named values | metadata only (`secret: true`) | `"value": "*** REDACTED ***"` — **must be filtered** |

## 22.3 Compatibility test
`apiops publish --source apiops/toolkit/artifacts --dry-run` (DEV) → `9 creates/updates`: the CLI **silently skipped** the version set
(`version sets/` folder) and both product–API links (Toolkit layout). The trees are **not interchangeable**; migration = re-extract
with the CLI (Phase 9) — not copy the Toolkit tree.

## 22.4 Migration path used in this lab
1. Toolkit tree stays in `apiops/toolkit/artifacts` (demo of the legacy flow); its publish workflow becomes manual-only.
2. CLI extract of DEV → `apim-artifacts/` (normalized), reviewed in a PR.
3. CLI publish becomes the merge-triggered pipeline (DEV → approved PROD).
4. Overrides file moves as-is; only the token syntax changes (`{#X#}` → `{#[X]#}`) and `apimServiceName` is dropped.
