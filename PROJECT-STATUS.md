# PROJECT-STATUS

**Last updated:** 2026-12-08 09:00 · **Current phase:** 7 (APIM bootstrap) · **State:** ▶ APIM DEV configured and smoke-tested (16/16); PROD empty by design until APIOps

## Approved context (verified 2026-12-07)
| Item | Value |
|---|---|
| Azure user / tenant / subscription | see `config/lab.env` — verified by `verify-context.sh` |
| GitHub account | `nadav2cohen`, plan **Free**, public repo (ADR-010) |
| CLI profiles | `AZURE_CONFIG_DIR=~/.azure-apilab`, `GH_CONFIG_DIR=~/.config/gh-apilab` |
| Region / suffix | West Europe / `nc01` (approved 13:54); App Service plan + web apps in **Sweden Central** (owner request 15:01, ADR-019) |
| Approved cost | ≈ $110–115/month (2 × APIM Developer, Linux B1, API Center Free) |

## Phase tracker
| Phase | Status |
|---|---|
| 0 Discovery & planning | ✅ Complete, approved |
| 1 Local tools | ✅ Terraform, apic-extension, Spectral, oasdiff, APIOps CLI, Toolkit (PR #9; overrides PR #10); Pandoc PDF engine pending |
| 2 Git & GitHub | ✅ Public repo, ruleset, environments dev/prod, security settings |
| 3 Sample application | ✅ 60/60 tests, 19/19 smoke checks; CI green |
| 4 Terraform | ✅ Bootstrap + shared/dev/prod applied (8/13/13); drift `No changes` ×3 |
| 5 Azure deployment | ✅ APIM ×2 (Developer), API Center, LAW, App Insights ×2, web apps ×2; smoke 403 direct / 200 APIM (portal docs pending) |
| 6 App deployment | 🟡 `app-deploy` run `47907626305` green: DEV ✓, PROD ✓ after approval, `HealthCheckStatus` 100 both; OIDC immutable subjects (ADR-020). Known drift: workstation IP on web apps |
| 7 APIM bootstrap | ✅ DEV: backends, version set, APIs v1/v2, policies, product, test subscription; smoke 16/16 (portal screenshots pending) |
| 8–15 | ⏳ |

## Azure resources created
See `docs/Deployment-Inventory.md`: 4 RGs, state storage, 2 Terraform CI identities, 11 role assignments (bootstrap) + 34 Terraform resources.
`Microsoft.Quota` resource provider registered (side effect of the quota check, J-4.7).

## GitHub resources created
Public repo, ruleset `protect-main`, environments `dev`/`prod` (5 variables each), PRs #1–#14 (Dependabot #1–#3, #5, #6 open).

## Pending decisions (owner)
0. **Known drift (owner: keep for now, 2026-12-07 22:38):** both web apps have an extra workstation `/32` in their access
   restrictions, added in the Azure portal (J-6.2 #9). `/health` is reachable directly (bypasses APIM, ADR-006) and `terraform plan`
   shows `1 to change` (`ip_restriction`) in dev and prod. ⚠ Any dev/prod `terraform apply` removes it — confirm with the owner first.
   Revisit: remove via Terraform, or make it an explicit temporary input.
1. State-backend network access for GitHub-hosted runners (currently workstation IP only) — needed before Phase 12.
2. The temporary storage network exception will need to be re-opened in later sessions when the workstation IP changes.
   Disconnect the corporate VPN for Terraform runs (its egress IP is not allowed, doc 18 §18.1).

## Resume instructions
```bash
cd ~/Development/enterprise-api-lifecycle-lab
export AZURE_CONFIG_DIR=~/.azure-apilab GH_CONFIG_DIR=~/.config/gh-apilab
./scripts/setup/verify-context.sh
```
Then continue with the first unchecked item in `TASKS.md`.
