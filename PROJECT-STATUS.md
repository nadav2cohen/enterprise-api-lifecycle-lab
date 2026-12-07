# PROJECT-STATUS

**Last updated:** 2026-12-07 · **Current phase:** 3 complete locally · **State:** ⏸ Awaiting owner approval for remote/billable steps

## Approved context (verified 2026-12-07)
| Item | Value |
|---|---|
| Azure user | admin@<tenant>.onmicrosoft.com (see `config/lab.env`) — verified |
| Azure tenant / subscription | verified; single eligible subscription |
| GitHub account | `nadav2cohen` (verified primary email), plan **Free** — repo will be **public** (ADR-010) |
| CLI profiles | `AZURE_CONFIG_DIR=~/.azure-apilab`, `GH_CONFIG_DIR=~/.config/gh-apilab` |
| Region (proposed) | West Europe |
| Naming suffix (proposed) | `nc01` (all global names available) |

## Phase tracker
| Phase | Status |
|---|---|
| 0 Discovery & planning | ✅ Complete — awaiting approval |
| 1 Local tool installation | ⏳ Pending (Terraform, Pandoc, Spectral/oasdiff via npm/binary) |
| 2 Git & GitHub setup | 🟡 Local repo initialized; remote repo **not created** (approval) |
| 3 Sample application | ✅ Local: 60/60 tests, 19/19 smoke checks |
| 4 Terraform development | ⏳ |
| 5 Azure deployment | ⛔ Blocked on approval (billable) |
| 6–15 | ⏳ |

## Azure resources created
None.

## GitHub resources created
None.

## Pending decisions (owner)
1. Approve region, SKUs and cost (≈ $110–115/month, Option 1).
2. ~~GitHub plan option~~ → decided: public repo (ADR-010).
3. Approve creating the remote (public) repository and pushing.
4. Approve registering `Microsoft.ApiCenter` resource provider.
5. Approve installing Terraform 1.17.3 and Pandoc via Homebrew.
6. ADR-013: commit e-mail (personal gmail vs GitHub no-reply) for the public history.

## Resume instructions
```bash
cd ~/Development/enterprise-api-lifecycle-lab
export AZURE_CONFIG_DIR=~/.azure-apilab GH_CONFIG_DIR=~/.config/gh-apilab
./scripts/setup/verify-context.sh
```
Then continue with the first unchecked item in `TASKS.md`.
