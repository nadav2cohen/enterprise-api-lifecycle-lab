# References

Documentation review date: **2026-12-07**. Versions below were verified on that date.

## Tool and package versions (verified)

| Item | Version / status | Source |
|---|---|---|
| APIOps Toolkit (`Azure/apiops`) | **Archived** 2026-08-27; final release **v7.0.4** (2026-07-15); assets include `extractor-osx-arm64.zip`, `extractor-linux-x64.zip`, `publisher-*` | https://github.com/Azure/apiops · https://api.github.com/repos/Azure/apiops/releases/tags/v7.0.4 |
| APIOps CLI (`@azure-tools/apiops-cli`) | **1.0.5** (2026-10-10), MIT, Node ≥ 22, `bin: apiops` | https://github.com/Azure/apiops-cli · https://learn.microsoft.com/en-us/azure/api-management/how-to-manage-apiops-cli |
| Terraform CLI | 1.17.3 (2026-12-02) | https://api.github.com/repos/hashicorp/terraform/releases/latest |
| hashicorp/azurerm | 5.16.0 (2026-12-03); no API Center resources | https://registry.terraform.io/providers/hashicorp/azurerm/latest |
| Microsoft.ApiCenter stable api-version | 2024-03-01 | https://learn.microsoft.com/en-us/azure/templates/microsoft.apicenter/allversions |
| Azure CLI `apic-extension` | 1.2.0b3 (preview) | `az extension list-available` |
| @stoplight/spectral-cli | 6.17.1 | https://github.com/stoplightio/spectral/releases |
| oasdiff | 1.42.0 | https://github.com/oasdiff/oasdiff/releases |
| App Service Linux runtime | `DOTNETCORE|10.0` present | `az webapp list-runtimes --os linux` (2026-12-07) |

## Microsoft Learn
- APIOps CLI: https://learn.microsoft.com/en-us/azure/api-management/how-to-manage-apiops-cli
- APIOps architecture: https://learn.microsoft.com/en-us/azure/architecture/example-scenario/devops/automated-api-deployments-apiops
- APIM features by tier: https://learn.microsoft.com/en-us/azure/api-management/api-management-features
- APIM v2 tiers: https://learn.microsoft.com/en-us/azure/api-management/v2-service-tiers-overview
- Policy fragments: https://learn.microsoft.com/en-us/azure/api-management/policy-fragments
- rate-limit-by-key: https://learn.microsoft.com/en-us/azure/api-management/rate-limit-by-key-policy
- validate-jwt: https://learn.microsoft.com/en-us/azure/api-management/validate-jwt-policy
- Revisions / versions: https://learn.microsoft.com/en-us/azure/api-management/api-management-revisions · https://learn.microsoft.com/en-us/azure/api-management/api-management-versions
- API Center overview: https://learn.microsoft.com/en-us/azure/api-center/overview
- API Center limits: https://learn.microsoft.com/en-us/azure/azure-resource-manager/management/azure-subscription-service-limits#azure-api-center-limits
- Sync from APIM: https://learn.microsoft.com/en-us/azure/api-center/synchronize-api-management-apis
- API Center portal: https://learn.microsoft.com/en-us/azure/api-center/set-up-api-center-portal
- Register APIs via GitHub Actions: https://learn.microsoft.com/en-us/azure/api-center/register-apis-github-actions
- API Center managed linting: https://learn.microsoft.com/en-us/azure/api-center/enable-managed-api-analysis-linting
- API Center CLI: https://learn.microsoft.com/en-us/azure/api-center/manage-apis-azure-cli
- App Service .NET on Linux: https://learn.microsoft.com/en-us/azure/app-service/configure-language-dotnetcore?pivots=platform-linux
- Azure Monitor Logs cost: https://learn.microsoft.com/en-us/azure/azure-monitor/logs/cost-logs
- Platform engineering self-service: https://learn.microsoft.com/en-us/platform-engineering/developer-self-service

## GitHub
- Plans: https://docs.github.com/en/get-started/learning-about-github/githubs-plans
- Deployments & environments: https://docs.github.com/en/actions/reference/workflows-and-actions/deployments-and-environments
- Actions billing: https://docs.github.com/en/billing/concepts/product-billing/github-actions
- OIDC with Azure: https://docs.github.com/en/actions/security-for-github-actions/security-hardening-your-deployments/configuring-openid-connect-in-azure

## Pricing
- Azure Retail Prices API: https://prices.azure.com/api/retail/prices (queried 2026-12-07)

## Known documentation discrepancies (to be verified during implementation)
1. APIOps CLI migration guide states Toolkit artifacts are "backward compatible", but Toolkit folders are `named values/`, `policy fragments/`, `version sets/` while CLI uses `namedValues/`, `policyFragments/`, `versionSets/`.
2. APIOps CLI migration guide states the Toolkit lacks dry-run/incremental publish; Toolkit v7 has `DRY_RUN` and `COMMIT_ID`.
3. `az apic integration create apim` is listed GA in CLI reference but was introduced in extension beta 1.2.0b1.
4. Toolkit official workflow templates use a client secret, not OIDC.
