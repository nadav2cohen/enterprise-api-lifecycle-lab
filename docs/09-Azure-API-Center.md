# 09 — Azure API Center

> Status: **Phase 10 implemented.** Service, environments and metadata schemas (Phase 4, Terraform); design-only Payments API
> registered from Git; APIM PROD integration applied and synchronized (J-10.1). Portal: doc 10.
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

## 9.0 What lands in the inventory, and from where (ADR-004, ADR-023)
| Inventory content | Source of truth | Mechanism | Lifecycle stage |
|---|---|---|---|
| Service, environments `dev`/`prod`, metadata schemas | `infrastructure/terraform/modules/api-center` | Terraform (AzAPI) | — |
| APIM PROD integration `apim-prod` (+ its RBAC) | same module, `api_sources` in `shared/main.tf` | Terraform (AzAPI, `2024-06-01-preview`) | — |
| Runtime APIs (Orders v1/v2) | APIM PROD (itself published from `apim-artifacts/` by APIOps) | API Center integration (one-way sync) | `production` |
| Design-stage APIs (Payments v1) | `api-center/metadata/design-apis.json` + `openapi/*.yaml` | `api-center/scripts/register-design-apis.sh` | `design` |

| Path | Purpose |
|---|---|
| `api-center/metadata/design-apis.json` | Catalog of design-stage APIs: title, summary, contacts, license, custom metadata, versions → spec file |
| `api-center/scripts/register-design-apis.sh` | Idempotent create-or-update of APIs, versions, definitions and spec import; `--dry-run` |
| `openapi/payments-v1.yaml` | Design-first contract (OpenAPI 3.0.3) of the proposed Payments API — no backend, no gateway |

Free plan limits that shape the design: **1 linked API source**, 200 APIs, 5 versions per API (ADR-004).
DEV is therefore not synchronized; it is a short-lived pre-production copy of what PROD will get through APIOps.

## Step 1 — Design-first contract: `openapi/payments-v1.yaml`
- **Why:** shows an API that exists only as a reviewed contract — discoverable before any code or gateway exists.
- Operations: authorize, capture, list, get, refund (`/payments`, `/payments/{paymentId}`, `…/capture`, `…/refunds`).
- **Validation (2026-12-08):** `npx spectral lint --ruleset <tmp>/.spectral.yaml openapi/payments-v1.yaml` with
  `extends: ["spectral:oas"]` → `No results with a severity of 'error' found!`, no warnings. The lab ruleset
  (`governance/spectral/.spectral.yaml`) is added in Phase 11 (doc 11); until then `npm run lint:openapi` fails with `ENOENT`.

## Step 2 — Register design-stage APIs from Git
- **Prerequisites:** `az extension add --name apic-extension`; **Azure API Center Service Contributor** (or Contributor) on the API center.
- **Directory:** repository root.
```bash
source scripts/setup/lab-shell.sh && ./scripts/setup/verify-context.sh
./api-center/scripts/register-design-apis.sh --dry-run   # prints the plan, changes nothing
./api-center/scripts/register-design-apis.sh
```
```powershell
# Windows: run the same script from Git Bash or WSL (it uses bash + python3).
```
- **What it does per API:** `az apic api create` (title, summary, description, contacts, license, `customProperties`) →
  `api version create` (lifecycle stage) → `api definition create` → `definition import-specification --format inline`.
  All calls are create-or-update, so re-running converges and re-imports the spec.
- **Custom metadata:** keys in `customProperties` must match the Terraform metadata schemas: `business-owner` (string),
  `data-classification` (`public|internal|confidential|restricted`), `api-audience` (`internal|partner|public`).
- **Expected:** `payments-api` with version `v1-0` in stage `design`, definition `openapi` containing the Git spec.
- **Actual (2026-12-08, run twice):** dry run → `Dry run complete; nothing changed.`; real run → `created/updated` for API, version
  and definition; catalog `payments-api  Payments API  design  rest`. Second run identical (idempotent).
- **Validation:**
```bash
az apic api show -g rg-<prefix>-shared -n apic-<prefix>-<suffix> --api-id payments-api --query "{stage:lifecycleStage,custom:customProperties}"
az apic api definition export-specification -g rg-<prefix>-shared -n apic-<prefix>-<suffix> \
  --api-id payments-api --version-id v1-0 --definition-id openapi --file-name /tmp/payments-export.yaml
diff <(cat /tmp/payments-export.yaml; echo) openapi/payments-v1.yaml
```
  Actual: stage `design`, the three custom properties present; exported spec identical to Git except the trailing newline.
- **Troubleshooting:** version ID `v1` → rejected: API Center resource names need **3–90 characters** `[a-zA-Z0-9-]` → use `v1-0` (J-10.1).
- **Rollback:** `az apic api delete -g … -n … --api-id payments-api --yes` (removes versions, definitions and specs). Removing an entry
  from `design-apis.json` does **not** delete it in Azure — the script only creates/updates.

## Step 3 — Synchronize APIM PROD (API Center integration)
- **Why:** the runtime inventory must reflect what is actually deployed in PROD, without a second registration pipeline.
- **Configuration (`infrastructure/terraform/shared/main.tf`):**
```hcl
api_sources = {
  apim-prod = { apim_id = local.apim_ids.prod, environment_key = "prod", lifecycle_stage = "production" }
}
```
  The module creates (1) **API Management Service Reader Role** on APIM PROD for the API center's system-assigned identity and
  (2) `Microsoft.ApiCenter/services/workspaces/apiSources@2024-06-01-preview` with `importSpecification = always`.
- **Approval:** PROD-related change → owner approval required (CLAUDE.md rule 2). Owner approved "APIM PROD sync" on 2026-12-08.
```bash
cd infrastructure/terraform/shared
terraform plan -target=module.api_center.azurerm_role_assignment.apim_reader -target=module.api_center.azapi_resource.api_source -out=tfplan-apic-sync
terraform apply tfplan-apic-sync
```
  Targeted, because the full shared plan also contains the unrelated App Service plan drift (PROJECT-STATUS, pending decision).
- **Expected:** `2 to add, 0 to change, 0 to destroy`; Orders API appears with both versions in stage `production`, deployed to `prod`.
- **Actual (2026-12-08):** role assignment created; first integration create failed validation (`targetEnvironmentId` must be
  service-relative, see Troubleshooting) → fixed → created 12:15 UTC. Inventory after sync:

| API (ID generated by the integration) | Versions | Stage | Deployments | Definition |
|---|---|---|---|---|
| Orders API | `v1`, `v2` | production | `prod` → `https://apim-<prefix>-prod-<suffix>.azure-api.net/orders/v1`, `/orders/v2` | OpenAPI 3.0.0, imported |

- **Validation:**
```bash
APIC_ID=$(az apic show -g rg-<prefix>-shared -n apic-<prefix>-<suffix> --query id -o tsv)
az rest --method get --url "https://management.azure.com$APIC_ID/workspaces/default/apiSources/apim-prod?api-version=2024-06-01-preview" --query properties.linkState
az apic api list -g rg-<prefix>-shared -n apic-<prefix>-<suffix> --query "[].{api:name,title:title,stage:lifecycleStage}" -o table
```
- **Observations:**
  - The API/version IDs are numeric and generated by the integration — do not reference them from scripts; query by title.
  - `linkState.state` still reported `syncing` more than an hour after the APIs and specs had been imported. Microsoft documents
    the initial sync as taking up to 24 h; judge success by the inventory, not by this field.
  - **APIM → API Center blade:** the APIM instance's *API Center* page keeps showing the onboarding card ("Synchronize APIs") for an
    integration created on the API Center side. It is not an indicator of the link. **Do not press "Synchronize APIs"** — it
    creates a second, unmanaged integration (Free plan allows one). Check *API Center → Platforms → Integrations* instead.
  - The integration rewrites its target environment's `server.type` to `azure-api-management`; Terraform uses that canonical
    value for both environments to avoid a permanent diff (J-10.1).
- **Troubleshooting:**
  - `targetEnvironmentId` as a full ARM ID → `correct format is /workspaces/{0}/environments/{1}` → use `/workspaces/default/environments/prod`.
  - Integration fails right after the role assignment → RBAC propagation; the module orders the link after the role assignment
    (`depends_on`); re-apply after a few minutes.
- **Security:** the API center identity has read-only access to APIM PROD; no keys or secrets are synchronized.
- **Rollback:** remove `api_sources` from `shared/main.tf` and apply (removes the link and the role). Synchronized APIs remain in the
  inventory and must be deleted explicitly (`az apic api delete`).

## Step 4 — Remove the sample API
API Center created a `swagger-petstore` sample (stage `testing`, 1 version, no deployments, not in Git) together with the service.
Owner approved removal on 2026-12-08:
```bash
az apic api delete -g rg-<prefix>-shared -n apic-<prefix>-<suffix> --api-id swagger-petstore --yes
```
- **Actual:** deleted; `GET …/apis/swagger-petstore` → `404`. Inventory: `payments-api` (design), Orders API (production).

## References
- Synchronize APIs from API Management: https://learn.microsoft.com/azure/api-center/synchronize-api-management-apis
- Register APIs with the Azure CLI: https://learn.microsoft.com/azure/api-center/manage-apis-azure-cli
- API Center limits (Free plan): https://learn.microsoft.com/azure/api-center/frequently-asked-questions
