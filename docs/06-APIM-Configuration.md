# 06 — API Management Configuration (Bootstrap)

> Status: **Phase 7 implemented and validated in DEV (2026-12-08).** Portal path documented, not yet screenshot-verified.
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

## 6.0 What this phase builds and why only in DEV

APIOps needs an existing, working APIM configuration to extract. Phase 7 creates that "brownfield" state **once, by hand, in
APIM DEV only** — with the Azure CLI script below or, equivalently, in the Azure portal. **APIM PROD stays empty**: it receives
its configuration exclusively through APIOps publish (Toolkit in Phase 8, CLI in Phase 9), which is the promotion the lab
demonstrates (ADR-007, ADR-008, ADR-021). After Phase 8 the Git artifact tree, not the portal, is the source of truth.

| APIM entity | Name (ID) | Value in DEV | Differs per environment? |
|---|---|---|---|
| Backend | `orders-api-v1`, `orders-api-v2` | `https://app-orders-api-dev-<suffix>.azurewebsites.net/api/v1` (`/v2`), TLS chain + name validation | **Yes** — APIOps override |
| Version set | `orders` | Display "Orders API", scheme **Segment** → `/orders/{version}/…` | No |
| API | `orders-v1`, `orders-v2` | Imported from `openapi/orders-v1.yaml`, `orders-v2.yaml`; path `orders`; HTTPS only; subscription required | `serviceUrl` only (informational; routing uses the backend) |
| Global policy | `policy` | Correlation id (validate/reuse `x-correlation-id`, else gateway request id; returned on all responses incl. errors) | No |
| API policy | `orders-v1`, `orders-v2` | `<base/>` + `set-backend-service backend-id="orders-api-<v>"` | No |
| Product | `orders` | Published, subscription required, no approval, contains both APIs | No |
| Subscription | `orders-dev-smoke` | Scope product `orders`; used by the smoke test | Not promoted (APIOps does not manage subscriptions) |

Gateway → backend mapping: `GET https://<apim>.azure-api.net/orders/v1/orders` → backend `orders-api-v1` + operation
`/orders` → `https://<web-app>/api/v1/orders`. The web app accepts only the APIM DEV public IP (ADR-006).

Security profile (Entra token + app roles, rate limit) and policy fragments were added in Phase 11b through APIOps (doc 12); the
global correlation-id policy now uses fragments. CORS is not configured (no browser clients).

## Step 1 — Prerequisites
- **Objective:** confirm the right account and that APIM DEV is empty apart from Terraform-owned items.
- **Permissions:** API Management Service Contributor on APIM DEV (Owner/Contributor on `rg-<prefix>-dev` also works).
- **Directory:** repository root.
- **Commands (bash):**
  ```bash
  source scripts/setup/lab-shell.sh && ./scripts/setup/verify-context.sh
  az apim api list -g rg-<prefix>-dev -n apim-<prefix>-dev-<suffix> --query "[].name" -o tsv
  az apim product list -g rg-<prefix>-dev -n apim-<prefix>-dev-<suffix> --query "[].name" -o tsv
  ```
  PowerShell: same `az` commands; load `config/lab.env` values into `$env:` variables first.
- **Expected:** `Context verification passed.`; no APIs and no products. Named values: only `Logger-Credentials--*`
  (Terraform, ADR-016). If an older instance still has the sample *Echo API* or *Starter*/*Unlimited* products, delete them
  first or exclude them from APIOps extraction.
- **Actual (2026-12-08):** context passed; both APIM instances: 0 APIs, 0 products, 1 named value `Logger-Credentials--<id>`.

## Step 2 — Bootstrap APIM DEV with the Azure CLI (primary, scripted)
- **Objective:** create the entities in §6.0 reproducibly.
- **Directory:** repository root.
- **Files:** `scripts/apim/bootstrap-apim-dev.sh`, `scripts/apim/bootstrap/policies/{global,api-orders-v1,api-orders-v2}.xml`,
  `openapi/orders-v1.yaml`, `openapi/orders-v2.yaml`.
- **How it works:** one ARM `PUT` (api-version `2024-05-01`, via `az rest`) per entity with the full desired state, so a re-run
  converges instead of duplicating. `If-Match: *` is sent only when the entity already exists (APIM requires it for updates).
  The OpenAPI import is asynchronous (`202`); the script waits until the operations exist. `az apim` has no policy commands,
  which is why `az rest` is used for every entity (one pattern for all).
- **Commands:**
  ```bash
  ./scripts/apim/bootstrap-apim-dev.sh --dry-run   # lists created/updated per entity, changes nothing
  ./scripts/apim/bootstrap-apim-dev.sh
  ```
- **Expected:** every entity `created` (first run) or `updated` (re-run); product-API links `linked`; summary table with
  `orders-v1`/`orders-v2`, path `orders`, versions `v1`/`v2`, `SubscriptionRequired True`.
- **Actual (2026-12-08):** as expected; import produced 5 operations (v1) and 2 operations (v2). Re-run: all `updated`, exit 0.
  Evidence: `evidence/azure/phase-7/apim-dev-bootstrap.txt`.
- **Troubleshooting:**
  - `PreconditionFailed` / `412` on update → the `If-Match` header is missing (use the script, or add `--headers If-Match=*`).
  - A multi-line policy expression (`@{ … }`) is stored with `&#xA;` entities and appears that way in APIOps extracts; keep
    expressions single-line (`@( … )`) — the bootstrap policies do.
  - `az rest` prints `WARNING: Not a json response` for policy responses; harmless (the script discards the body).
- **Security / cost:** no new billable resources. Subscription keys are never printed; the smoke test reads them at run time
  with `listSecrets`.

## Step 3 — Same configuration in the Azure portal (alternative)
Use this path to show the "click-ops" brownfield that APIOps later captures. Result must match §6.0 exactly (names are IDs
that APIOps uses as folder names).

| # | Portal navigation (API Management service `apim-<prefix>-dev-<suffix>`) | Settings |
|---|---|---|
| 1 | **APIs → Backends → + Create new backend** | Name `orders-api-v1`; Type *Custom URL*; Runtime URL `https://<dev-web-app>/api/v1`; validate certificate chain + name ✔. Repeat for `orders-api-v2` (`/api/v2`) |
| 2 | **APIs → APIs → + Add API → OpenAPI** | *Full*; upload `openapi/orders-v1.yaml`; Display name `Orders API`; Name `orders-v1`; URL scheme HTTPS; API URL suffix `orders`; ✔ *Version this API?* → Version identifier `v1`, Versioning scheme *Path*, Version set name `orders`; Products `Orders` (after step 4) |
| 3 | **APIs → Orders API → … → Add version** | Name `orders-v2`, scheme *Path*, identifier `v2`; then **Design → … → Import** (*Update*) with `openapi/orders-v2.yaml` |
| 4 | **APIs → Products → + Add** | Display name `Orders`, Id `orders`, Published ✔, Requires subscription ✔, Requires approval ✘, APIs: both versions |
| 5 | **APIs → APIs → All APIs → Inbound processing → `</>`** | Paste `scripts/apim/bootstrap/policies/global.xml` |
| 6 | **APIs → Orders API v1 → All operations → Inbound processing → `</>`** | Paste `api-orders-v1.xml` (same for v2 with `api-orders-v2.xml`) |
| 7 | **APIs → Subscriptions → + Add subscription** | Name `orders-dev-smoke`, Scope *Product* → `Orders` |

- **Expected:** same result as Step 2; `./scripts/apim/bootstrap-apim-dev.sh --dry-run` then reports every entity as `updated`.
- **Actual:** not yet performed in the portal (the lab used Step 2). Screenshots pending (TASKS Phase 7).
- **Pitfall:** the portal may generate IDs (for example a GUID-style version set ID) where Step 2 uses `orders`. Both work for
  APIOps, but artifact folder names then differ from this guide — check the IDs in the resource JSON view.

## Step 4 — Validate through the gateway
- **Command:** `./scripts/validation/apim-smoke-test.sh dev`
- **Checks (16):** 401 without/with invalid key; 200 v1/v2 list; 404 unknown version; correlation id echoed, unsafe id replaced,
  present on gateway 401; create → get → delete → 404 round trip; backend 400 for an invalid body (sample
  `demo/samples/create-order.invalid.request.json`). Informational: direct web app call (403 expected, ADR-006).
- **Actual (2026-12-08):** `16 passed, 0 failed`; direct call `403`. Evidence: `evidence/azure/phase-7/apim-dev-smoke-test.txt`.
- **Portal check:** **APIs → Orders API → v1 → Test → listOrders → Send** → `200` (the portal test console adds a key).

## Rollback / cleanup
Delete in reverse dependency order (bash, repository root; `B` = APIM DEV ARM ID):
```bash
for p in subscriptions/orders-dev-smoke products/orders apis/orders-v1 apis/orders-v2 apiVersionSets/orders \
         backends/orders-api-v1 backends/orders-api-v2; do
  az rest --method delete --url "$B/$p?api-version=2024-05-01" --headers "If-Match=*"
done
# Global policy: re-apply the default (<inbound/>, <backend><forward-request/></backend>, <outbound/>) instead of deleting it.
```
After Phase 8 do **not** delete through the portal; change Git and let APIOps publish (or use `--delete-unmatched`, Phase 9).

## References
- APIM REST API 2024-05-01: https://learn.microsoft.com/en-us/rest/api/apimanagement/
- Import an OpenAPI specification: https://learn.microsoft.com/en-us/azure/api-management/import-api-from-oas
- Versions: https://learn.microsoft.com/en-us/azure/api-management/api-management-versions
- Backends: https://learn.microsoft.com/en-us/azure/api-management/backends
- `set-backend-service`: https://learn.microsoft.com/en-us/azure/api-management/set-backend-service-policy
