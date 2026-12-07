# GitHub account verification — 2026-12-07 (Phase 0)

Command context: `export GH_CONFIG_DIR=~/.config/gh-apilab` (isolated GitHub CLI profile)

| Check | Command | Actual result |
|---|---|---|
| CLI auth | `gh auth status` | Logged in to github.com account `nadav2cohen`; scopes: gist, read:org, read:user, repo, user:email, workflow |
| Login | `gh api user --jq .login` | `nadav2cohen` (type: User, 2FA: enabled) |
| Email ownership | `gh api user/emails` | `<owner-personal-email>` — primary: true, verified: true |
| Plan | `gh api user --jq .plan.name` | `free` |
| Target repo exists? | `gh repo view nadav2cohen/enterprise-api-lifecycle-lab` | Not found (no conflict) |

Status: **Passed** — authenticated account is verified as associated with the approved email.

Note: the default GitHub CLI profile on this workstation is logged in to a different account
(`<other-github-account>`). It was **not** used. All lab GitHub operations use the isolated profile.
