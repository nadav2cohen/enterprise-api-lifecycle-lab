# 13 — GitHub Actions Pipelines

> Status: **Skeleton** — content is written during Phase 12 as steps are implemented and validated.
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

## 13.1 `app-deploy` — Orders API to App Service (Phase 6)
Build once → `deploy (dev)` → `deploy (prod)` (required reviewer). OIDC with `id-gh-app-<env>-<suffix>`; environment variables
`AZURE_CLIENT_ID_APP_DEPLOY`, `AZURE_TENANT_ID`, `AZURE_SUBSCRIPTION_ID`, `WEB_APP_NAME`, `WEB_APP_RESOURCE_GROUP`.
Full steps, expected/actual results and troubleshooting: doc 05 §5.11.2.
