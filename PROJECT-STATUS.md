# PROJECT-STATUS

**Last updated:** 2026-12-07 15:00 · **Current phase:** 4 (Terraform) — plans ready · **State:** ⏸ Awaiting owner review of Terraform plans before `apply`

## Approved context (verified 2026-12-07)
| Item | Value |
|---|---|
| Azure user / tenant / subscription | see `config/lab.env` — verified by `verify-context.sh` |
| GitHub account | `nadav2cohen`, plan **Free**, public repo (ADR-010) |
| CLI profiles | `AZURE_CONFIG_DIR=~/.azure-apilab`, `GH_CONFIG_DIR=~/.config/gh-apilab` |
| Region / suffix | West Europe / `nc01` (approved 13:54) |
| Approved cost | ≈ $110–115/month (2 × APIM Developer, Linux B1, API Center Free) |

## Phase tracker
| Phase | Status |
|---|---|
| 0 Discovery & planning | ✅ Complete, approved |
| 1 Local tools | 🟡 Terraform 1.17.3, Pandoc 3.14, apic-extension done; Spectral/oasdiff/APIOps CLI/Toolkit pending |
| 2 Git & GitHub | ✅ Public repo, ruleset, environments dev/prod, security settings |
| 3 Sample application | ✅ 60/60 tests, 19/19 smoke checks; CI green |
| 4 Terraform | 🟡 Bootstrap applied; modules + roots written; plans OK (8/13/13) — **apply awaits review** |
| 5 Azure deployment | ⏳ After plan approval |
| 6–15 | ⏳ |

## Azure resources created
See `docs/Deployment-Inventory.md`: 4 RGs, state storage `stapilitfstatenc01`, 2 Terraform CI identities, 11 role assignments.

## GitHub resources created
Public repo, ruleset `protect-main`, environments `dev`/`prod`, PRs #1–#4 (Dependabot #1–#3 open).

## Pending decisions (owner)
1. Review Terraform plans (doc 03 §3.3, `evidence/azure/terraform/`) → approve `apply` (APIM Developer ×2 billing starts, ~$3.2/day).
2. State-backend network access for GitHub-hosted runners (currently workstation IP only) — needed before Phase 12.
3. The temporary storage network exception will need to be re-opened in later sessions when the workstation IP changes.

## Resume instructions
```bash
cd ~/Development/enterprise-api-lifecycle-lab
export AZURE_CONFIG_DIR=~/.azure-apilab GH_CONFIG_DIR=~/.config/gh-apilab
./scripts/setup/verify-context.sh
```
Then continue with the first unchecked item in `TASKS.md`.
