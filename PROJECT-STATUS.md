# PROJECT-STATUS

**Last updated:** 2026-12-08 15:50 · **Current phase:** 11 (Governance) · **State:** ▶ 11a design-time governance built and validated locally; PR + CI pending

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
| 8 APIOps Toolkit | ✅ Extract/publish workflows; PROD promotion with overrides (approved ×2); brownfield loop PR #16; open: Actions-create-PR setting |
| 9 APIOps CLI | ✅ Extract/dry run/publish/promote in CI; Reader on env RG; schema-ID churn suppression; brownfield loop PR #21 (approved PROD) |
| 10 API Center | ✅ Payments API (design) from Git; APIM PROD integration (Terraform) → Orders v1/v2 `production`; sample removed; portal Entra-only, signed-in view verified (J-10.1, ADR-023) |
| 11 Governance | 🟡 11a: Spectral ruleset + self-test, oasdiff stage-aware gate, `api-governance` workflow (J-11.1, ADR-024). 11b/11c open |
| 12–15 | ⏳ |

## Azure resources created
See `docs/Deployment-Inventory.md`: 4 RGs, state storage, 2 Terraform CI identities, 11 role assignments (bootstrap) + 34 Terraform resources.
`Microsoft.Quota` resource provider registered (side effect of the quota check, J-4.7).

## GitHub resources created
Public repo, ruleset `protect-main`, environments `dev`/`prod` (5 variables each), PRs #1–#22 (Dependabot #1–#3, #5, #6 open).

## Pending decisions (owner)
0. **App Service plan downgraded B1 → F1** by `MCAPSGovernance-AutomationApp` (2026-12-07 22:37 UTC, J-7.2, doc 18 §18.4).
   Terraform shared plan shows `F1 -> B1`. Options: re-apply B1 (may be downgraded again) or accept F1 for the lab.
   ⚠ Do not run `terraform apply` in shared without deciding.
0. **Known drift (owner: keep for now, 2026-12-07 22:38; updated 2026-12-08):** both web apps allow workstation IPs in their
   access restrictions: `<workstation-egress-1>/32` (owner, portal) and `<workstation-egress-2>/32` (`workstation-egress-2`, agent, J-7.2). `/health` is reachable directly (bypasses APIM, ADR-006) and `terraform plan`
   shows `1 to change` (`ip_restriction`) in dev and prod. ⚠ Any dev/prod `terraform apply` removes it — confirm with the owner first.
   Revisit: remove via Terraform, or make it an explicit temporary input.
1. State-backend network access for GitHub-hosted runners (currently workstation IP only) — needed before Phase 12.
2. The temporary storage network exception will need to be re-opened in later sessions when the workstation IP changes.
   Disconnect the corporate VPN for Terraform runs (its egress IP is not allowed, doc 18 §18.1).

3. **API Center:** do not press *Synchronize APIs* on the APIM PROD → API Center blade (doc 09 Step 3) — it would add an unmanaged second source.

4. **Phase 11a decisions (owner):** (a) make `api-governance` a required status check of `protect-main`; (b) `orders-v2.yaml`
   `x-lifecycle-stage` is `development` but v2 runs in PROD (`production` in API Center) — with `development` the breaking-change
   gate does not protect v2.

## Resume instructions
```bash
cd ~/Development/enterprise-api-lifecycle-lab
export AZURE_CONFIG_DIR=~/.azure-apilab GH_CONFIG_DIR=~/.config/gh-apilab
./scripts/setup/verify-context.sh
```
Then continue with the first unchecked item in `TASKS.md`.
