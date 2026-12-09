# 11 — API Governance

> Status: **Phase 11 implemented** — 11a design-time governance (J-11.1); 11b policies: doc 12; 11c API Center inventory linting
> (J-11.3) — the managed analysis profile keeps Microsoft's default ruleset because custom ruleset import fails (service defect).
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

## 11.0 Governance layers in the lab
| Layer | When | Tool | Blocking? |
|---|---|---|---|
| Design rules (style, metadata, errors, security) | every pull request | Spectral 6.17.1 + `governance/spectral/.spectral.yaml` | yes — `error` severity |
| Backward compatibility of released contracts | every pull request | oasdiff 1.42.0 + `scripts/governance/check-breaking.sh` | yes — stages `preview`/`production`/`deprecated` |
| Inventory metadata, lifecycle stage | registration / sync | API Center (doc 09) | schema-enforced values |
| Runtime policies (keys, JWT, rate limits) | gateway | APIM policies + fragments (doc 12) | enforced at runtime |

| Path | Purpose |
|---|---|
| `governance/spectral/api-style.yaml` | Portable style guide: `spectral:oas` (all) + `spectral:asyncapi` + 8 `lab-*` rules valid for any OpenAPI document (also runtime specs) |
| `governance/spectral/.spectral.yaml` | Contract ruleset = `api-style.yaml` + 6 contract-only `lab-*` rules (metadata, `{apimHost}` server, `subscriptionKey`) |
| `scripts/governance/lint-apic-inventory.sh` | Lints every definition registered in API Center with `api-style.yaml` (11c) |
| `scripts/governance/deploy-apic-ruleset.sh` | Deploys `api-style.yaml` to the API Center analysis profile (blocked by a service defect, Step 4) |
| `governance/spectral/tests/*.yaml` | Negative fixtures; header `# expect:` lists the rule codes each must trigger |
| `scripts/governance/test-ruleset.sh` | Ruleset self-test: fixtures fail exactly as expected, `openapi/*.yaml` passes |
| `scripts/governance/check-breaking.sh` | oasdiff gate against a base revision (default `origin/main`) |
| `governance/oasdiff/err-ignore.txt` | Reviewed exceptions to the breaking-change gate (CODEOWNERS `/governance/`) |
| `.github/workflows/api-governance.yml` | CI: self-test → lint → breaking-change gate; annotations on the PR |

## Step 1 — Spectral ruleset
- **Base:** `extends: [[spectral:oas, all]]`; made blocking: `info-contact`, `info-description`, `info-license`, `contact-properties`,
  `operation-description`, `operation-operationId`, `operation-tags`, `operation-tag-defined`, `oas3-api-servers`.
  `oas3-server-not-example.com` is off (server URLs use an `{apimHost}` variable with an example default).
- **Lab rules (error unless noted):**

| Rule | Enforces | Why |
|---|---|---|
| `lab-info-metadata-present`, `lab-info-owning-team`, `lab-info-data-classification`, `lab-info-lifecycle-stage` | `info.x-owning-team` (kebab-case), `x-data-classification` (public/internal/confidential/restricted), `x-lifecycle-stage` (API Center stages) | same vocabulary as the API Center metadata schemas (ADR-023); the stage drives the breaking-change gate |
| `lab-server-apim-versioned` | `https://{apimHost}/<api-path>/v<major>` | consumers call APIM over HTTPS; segment versioning (ADR-021) |
| `lab-security-global-defined`, `lab-security-subscription-key` | global `security` incl. `subscriptionKey` | every API is a product API with a key |
| `lab-path-kebab-case`, `lab-operation-id-camel-case`, `lab-schema-properties-camel-case` (warn) | naming | consistent URLs, SDK and APIM operation names |
| `lab-error-problem-json` | 4xx/5xx use `application/problem+json` | RFC 9457, matches the backend and gateway error bodies |
| `lab-operation-gateway-errors`, `lab-429-retry-after` (warn) | `401` and `429` documented on every operation | produced by APIM even if the backend never returns them |
| `lab-operation-success-response` | at least one of 200/201/202/204 | |

- **Directory:** repository root. **Commands:**
```bash
npm ci
npm run lint:openapi                       # = spectral lint --ruleset governance/spectral/.spectral.yaml --fail-severity error openapi/*.yaml
./scripts/governance/test-ruleset.sh       # self-test
```
```powershell
npm ci; npm run lint:openapi
# test-ruleset.sh: run from Git Bash or WSL
```
- **Expected:** `openapi/*.yaml` → no errors; each fixture triggers exactly its `# expect:` codes.
- **Actual (2026-12-08):** `No results with a severity of 'error' found!` for orders-v1, orders-v2, payments-v1 (0 warnings);
  self-test `PASS` ×3. `noncompliant.yaml` → 20 findings: 14 blocking rules, 2 lab warnings, 4 built-in warnings, exit 1; `noncompliant-security.yaml` →
  `lab-info-owning-team`, `lab-security-subscription-key`. A wrong `# expect:` line makes the self-test fail (`missing:` / `unexpected:`).
- **Adding a rule:** add it to the ruleset, add a violation to a fixture and its code to `# expect:`, run the self-test.

## Step 2 — Breaking-change gate (oasdiff)
- **Policy:** a contract that consumers depend on is never broken in place. The **base** file's `info.x-lifecycle-stage` decides:

| Base stage | Breaking change | Removed file |
|---|---|---|
| `preview`, `production`, `deprecated` | **FAIL** | **FAIL** (retire it in API Center first) |
| `design`, `development`, `testing` | WARN (reported, allowed) | PASS |
| new file | skipped | — |

  A breaking redesign is a **new major version file** (`orders-v3.yaml`, new APIM API in the version set). Exceptions are lines in
  `governance/oasdiff/err-ignore.txt` (oasdiff `--err-ignore`), reviewed via CODEOWNERS.
```bash
./tools/bin/oasdiff --version || ./scripts/prerequisites/install-tools.sh --oasdiff-only
git fetch origin main && ./scripts/governance/check-breaking.sh            # base: origin/main
./scripts/governance/check-breaking.sh <commit>                              # any base
```
- **Actual (2026-12-08, local, temporary edits reverted):**

| Case | Result | Exit |
|---|---|---|
| no change | `PASS` ×3 | 0 |
| remove `DELETE /orders/{orderId}` (v1, production) | `FAIL … [api-removed-without-deprecation]` | 1 |
| remove `POST /payments/{paymentId}/capture` (design) | `WARN … breaking changes allowed` | (with the case above) 1 |
| delete `openapi/orders-v1.yaml` | `FAIL openapi/orders-v1.yaml removed while stage production` | 1 |
| v1 removal + `DELETE /orders/{orderId} API removed without deprecation` in `err-ignore.txt` | `PASS` | 0 |
| `OASDIFF_FORMAT=githubactions` | `::error title=api-removed-without-deprecation,file=openapi/orders-v1.yaml::…` | 1 |

- **v2 stage corrected:** `orders-v2.yaml` declared `x-lifecycle-stage: development` although v2 is published to APIM PROD (API Center:
  `production`), so the gate did not protect it. Owner approved `production` (2026-12-08); metadata only, nothing is deployed
  (APIM is published from `apim-artifacts/`, API Center gets Orders from the PROD sync).

## Step 3 — CI workflow `api-governance`
- Trigger: **every** pull request to `main` (no path filter, so the check can be required without blocking unrelated PRs), pushes to
  `main` that touch the governed paths, manual dispatch. No Azure login, `contents: read`, `persist-credentials: false`.
- Steps: `npm ci` (pinned Spectral) → `install-tools.sh --oasdiff-only` (SHA-256 verified) → self-test → lint with GitHub annotations →
  text report → breaking-change gate (PR: `origin/<base_ref>`; push: `github.event.before`).
- **Validation:** `actionlint` 1.7.12 (checksum verified) → no findings (7 workflows).
- **Actual (CI, 2026-12-08):** PR #24 run `48070613775` ✓ (oasdiff Linux checksum OK, self-test, lint, gate vs `origin/main`).
  Demo draft PR #25 removing `DELETE /orders/{orderId}` from v1 → run `48070796602` ✗ at *Breaking-change gate* with the annotation
  `api-removed-without-deprecation` on `openapi/orders-v1.yaml`; closed without merging.
- **Blocking:** `api-governance` is a required status check of ruleset `protect-main` since 2026-12-08 (owner approved; doc 04 §4.8).

## Step 4 — API Center: analysis of the registered inventory (Phase 11c)
- **Why a second ruleset:** API Center analyses the *registered* definitions. For runtime APIs these are APIM exports, not the Git
  contracts: the integration imports specifications from APIM PROD, which have the real gateway host, `apiKeyHeader`/`apiKeyQuery`
  security schemes and no `x-` metadata (that metadata lives in API Center custom properties). The contract-only rules would always
  fail there, so the ruleset was split: `api-style.yaml` (portable) ⊂ `.spectral.yaml` (contracts). CI results are unchanged.
- **Managed analysis (Free plan: one profile `spectral-openapi`, default `extends: [[spectral:oas, all], spectral:asyncapi]`):**
  the custom ruleset could **not** be deployed (2026-12-09, J-11.3):

| Attempt (`POST …/analyzerConfigs/spectral-openapi/importRuleset`) | Result |
|---|---|
| `inline-yaml`, lab style guide or the unchanged default ruleset (`2024-06-01-preview`) | `202`, then `Terminated`: `Property '\ufeffextends' has not been defined` |
| `inline-json`, default ruleset | `202`, then `Unexpected character encountered while parsing value: \ufeff` |
| base64 value (yaml / json) | `202`, then parse errors |
| `inline-zip` (what the VS Code extension and `az apic api-analysis` send), `2024-06-01-preview` and `2024-03-15-preview` | `400 Only inline JSON and YAML rulesets are supported.` |

  The service prepends a byte-order mark to every inline ruleset and then rejects it — even its own default. The profile is unchanged.
  `scripts/governance/deploy-apic-ruleset.sh` performs the import, polls the operation and verifies the export; re-run it when the
  defect is fixed (raise a support case / check the API Center release notes). Portal: *API Center → Governance → API Analysis*.
- **Fallback (implemented):** `./scripts/governance/lint-apic-inventory.sh [--fail-on-error]` exports every OpenAPI/AsyncAPI definition
  from API Center and lints it with `api-style.yaml`.
- **Actual (2026-12-09):**

| API | Version | Stage | Errors | Findings |
|---|---|---|---|---|
| Payments API | v1 (design) | design | 0 | — |
| Orders API | v1 | production | 5 | `oas3-valid-media-example` ×5 |
| Orders API | v2 | production | 2 | `oas3-valid-media-example` ×2 |

- **Finding:** the Orders runtime specifications contain examples **generated by APIM** when the contract was imported (Phase 7):
  `"id": "string"` (schema: `uuid`), `quantity: 0` (minimum 1). The Git contracts have no examples, so CI could not see it;
  `apim-artifacts/apis/*/specification.yaml` (APIOps) carries the same examples to PROD, the APIM developer portal and API Center.
  Remediation (proposed): add valid examples to `openapi/orders-v{1,2}.yaml`, re-import them into APIM DEV, extract, publish.

## Troubleshooting
- `npm run lint:openapi` → `ENOENT … .spectral.yaml`: run from the repository root.
- `base origin/main not found`: `git fetch origin main` (CI uses `fetch-depth: 0`).
- A wrongly flagged change: prefer fixing the contract; otherwise add the exact oasdiff line to `err-ignore.txt` in a reviewed PR.

## References
- Spectral rulesets: https://docs.stoplight.io/docs/spectral/
- oasdiff breaking changes: https://github.com/oasdiff/oasdiff/blob/main/docs/BREAKING-CHANGES.md
