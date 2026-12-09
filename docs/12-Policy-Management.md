# 12 — APIM Policy Management

> Status: **Phase 11b implemented in DEV and PROD** (CI run `48259636950`: DEV 24/24, PROD 19/19; J-11.2). Every step follows the standard template below. *Expected* and *Actual* results are kept separate.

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

## 12.0 Policy layout (ADR-025)
| Scope | File | Contents |
|---|---|---|
| Global (all APIs) | `apim-artifacts/policy.xml` | `correlation-id-inbound`; outbound `correlation-id-outbound`; on-error `problem-json-error` + `correlation-id-outbound` |
| Product `orders` (security profile) | `apim-artifacts/products/orders/policy.xml` | subscription key (product setting) → `rate-limit-by-subscription` → `jwt-orders` |
| API `orders-v1`, `orders-v2` | `apim-artifacts/apis/<api>/policy.xml` | `set-backend-service` (backend entity per environment, ADR-021) |

Policy order per request: global inbound → product inbound → API inbound → backend. The subscription key is checked before any
policy runs; its 401 still passes through the global `on-error` section (problem+json + correlation id).

| Fragment | Used in | Behaviour |
|---|---|---|
| `correlation-id-inbound` | global inbound | reuse a safe caller `x-correlation-id` (`^[A-Za-z0-9._-]{1,64}$`) or the gateway request id; forward it |
| `correlation-id-outbound` | global outbound, on-error | return `x-correlation-id` on every response (falls back to the request id if inbound did not run) |
| `problem-json-error` | global on-error | RFC 9457 body (`type`, `title`, `status`, `detail` = `context.LastError.Message`, `instance`, `correlationId`), `Content-Type: application/problem+json`, status unchanged |
| `rate-limit-by-subscription` | product | `rate-limit-by-key` 60 calls / 60 s per subscription → `429` + `Retry-After`, `x-ratelimit-remaining` |
| `jwt-orders` | product | `validate-azure-ad-token`: tenant `{{entra-tenant-id}}`, audience `{{orders-api-client-id}}` / `api://…`, role `Orders.Read` or `Orders.Write`; non-GET/HEAD requires `Orders.Write` → `403` problem+json |

Named values (APIOps-owned, `per-environment` tag): `entra-tenant-id`, `orders-api-client-id`. Git holds `__SET_PER_ENVIRONMENT__`;
`apiops/cli/configuration.{dev,prod}.yaml` set the real values from `AZURE_TENANT_ID` / `ORDERS_API_CLIENT_ID` (GitHub Environment
variables in CI; looked up by `cli.sh` locally). `normalize-artifacts.py` resets the value on every extract, so environment identifiers
never reach the public repository (CLAUDE.md rule 8). A publish without overrides fails closed (every token is rejected).

## Step 1 — Entra app registrations (one-time, administrator)
- **Why:** the token audience must differ per environment (a DEV token must not work in PROD); no client secrets anywhere.
- **Prerequisites:** rights to create app registrations and assign app roles; approval (owner, 2026-12-09).
```bash
source scripts/setup/lab-shell.sh && ./scripts/setup/verify-context.sh
./scripts/setup/entra-orders-api.sh --dry-run
./scripts/setup/entra-orders-api.sh            # dev and prod; idempotent
gh variable set ORDERS_API_CLIENT_ID --env dev  --body "$(az ad app list --display-name orders-api-dev-<suffix>  --query '[0].appId' -o tsv)"
gh variable set ORDERS_API_CLIENT_ID --env prod --body "$(az ad app list --display-name orders-api-prod-<suffix> --query '[0].appId' -o tsv)"
```
- **Creates per environment:** `orders-api-<env>-<suffix>` (single tenant, `api://<appId>`, v2 tokens), app roles `Orders.Read`,
  `Orders.Write`, delegated scope `Orders.Access` pre-authorized for the Azure CLI, service principal with *assignment required*.
  Assignments: the administrator (Read + Write), `id-gh-apiops-dev-<suffix>` (Read + Write: DEV smoke round trip),
  `id-gh-apiops-prod-<suffix>` (**Read only**: PROD smoke proves writes are rejected).
- **Actual (2026-12-09):** 1st run stopped after the DEV app (script bug: `--query` passed as request body) → fixed; 2nd run created
  the rest; 3rd run only `ok` lines. Tokens (`az account get-access-token --scope api://<appId>/.default`): `ver 2.0`,
  `aud` = appId, `roles [Orders.Write, Orders.Read]`, `scp Orders.Access`.
- **Note:** role changes reach new tokens only after a few minutes, and the Azure CLI caches tokens per scope (J-11.2 #9–11).

## Step 2 — Publish (DEV) and validate
```bash
./scripts/apiops/cli.sh publish dev --dry-run
./scripts/apiops/cli.sh publish dev
./scripts/validation/apim-smoke-test.sh dev
./scripts/apiops/cli.sh extract && git status -- apim-artifacts       # round trip: no changes expected
```
- **Expected:** dry run shows named values and fragments before the policies that reference them, `0 deletes`; smoke all pass.
- **Actual (2026-12-09):** dry run and publish `23 creates/updates, 7 patches, 0 deletes`; smoke **24 passed, 0 failed**:

| Check | Result |
|---|---|
| no key / invalid key | 401, problem+json, correlation id |
| key, no token / invalid token (v1, v2) | 401, problem+json (`detail`: `Azure AD JWT not present`) |
| key + token (`Orders.Read`+`Write`) | v1/v2 200; create 201 → get 200 → delete 204 → 404; invalid body 400 (backend) |
| rate limit (subscription `orders-dev-ratelimit`) | first 429 at call 62; problem+json; `Retry-After: 36` |
| token with `Orders.Read` only (administrator Write role removed temporarily) | GET 200; POST **403** problem+json `The access token has no Orders.Write role.` |

  Round trip: extract → only missing final newlines in the 5 fragment files (CLI output format; adopted); second extract identical.

## Step 3 — Promote to PROD
Merge → `apiops-cli-publish`: DEV (dry run, publish, smoke) → owner approves `prod` → PROD publish + read-only smoke, in which the
read-only CI identity must receive `403` for a create.
- **Actual (2026-12-09):** run `48258684586` (merge of PR #27): DEV ✓ 24/24; PROD published, smoke 19/20 — the backend-validation
  write also got 403 with the read-only token (test bug, fixed in PR #28). Run `48259636950` (manual, after the fix): **DEV 24/24,
  PROD 19/19** (`roles Orders.Read`, create → 403 problem+json). A DEV token against PROD → `401 Audience is not valid`.

## Calling the API (consumers)
```bash
TOKEN=$(az account get-access-token --scope "api://<orders-api-app-id>/.default" --query accessToken -o tsv)
curl -H "Ocp-Apim-Subscription-Key: <key>" -H "Authorization: Bearer $TOKEN" https://<apim>.azure-api.net/orders/v1/orders
```
Applications: assign `Orders.Read`/`Orders.Write` to the app's service principal (or managed identity) and request the token with
client credentials for `api://<appId>/.default`. Users: assign the role, call through a client app that is pre-authorized for `Orders.Access`.

## Decisions and limits
- **CORS: not configured** — no browser client calls the API; the APIM developer portal test console would need a global `cors`
  policy (add a fragment when a browser client exists).
- **Toolkit tree frozen at Phase 8:** `apiops/toolkit/artifacts` has no fragments/named values/product policy. A manual Toolkit publish
  replaces the global policy with the Phase 8 inline version (correlation id kept, problem+json lost); the product profile stays.
- Rate-limit counters are per gateway unit; the Developer tier has one unit. Use `quota-by-key` for long-term quotas.
- Fragment XML is stored as a JSON string with CRLF (`policyFragmentInformation.json`, CLI 1.0.5) — review the rendered XML in the PR.

## Troubleshooting
- `401 Azure AD JWT not present` → missing `Authorization: Bearer`. `401` with valid token → wrong audience (token for the other
  environment) or the caller has no app role (assignment required).
- Smoke test `no Orders API app id` → set `ORDERS_API_CLIENT_ID` (CI variable) or run in a lab shell (lookup by name).
- `403 … no Orders.Write role` for a writer → token issued before the role assignment; request a new token after a few minutes.

## Rollback
Revert the PR (removes fragments, named values, product policy through incremental publish with deletions). Entra apps:
`az ad app delete --id <appId>` per environment, then `gh variable delete ORDERS_API_CLIENT_ID --env <env>`.

## References
- validate-azure-ad-token: https://learn.microsoft.com/azure/api-management/validate-azure-ad-token-policy
- Policy fragments: https://learn.microsoft.com/azure/api-management/policy-fragments
- Error handling (`context.LastError`): https://learn.microsoft.com/azure/api-management/api-management-error-handling-policies
