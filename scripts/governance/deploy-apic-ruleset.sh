#!/usr/bin/env bash
# Deploys the portable API style guide (governance/spectral/api-style.yaml) to the Azure API Center analysis profile
# (Phase 11c, doc 11, ADR-026). API Center then lints every OpenAPI/AsyncAPI definition it holds, including the specifications
# synchronized from APIM PROD. Uses the ARM operation behind `az apic api-analysis import-ruleset` (apic-extension >= 1.2.0b3,
# not installed in the lab, CLAUDE.md rule 9): POST .../analyzerConfigs/<profile>/importRuleset (2024-06-01-preview).
# Usage (repo root, lab shell): ./scripts/governance/deploy-apic-ruleset.sh [--dry-run]
# Targets: APIC_NAME / APIC_RESOURCE_GROUP / APIC_ANALYZER (default spectral-openapi), else derived from LAB_PREFIX/LAB_SUFFIX.
# Requires: Azure API Center Service Contributor (or Contributor) on the API center.
# STATUS (2026-12-09): blocked by a service defect — see doc 11 Step 4 / J-11.3. Until it is fixed, use
# scripts/governance/lint-apic-inventory.sh to apply the same style guide to the API Center inventory.
set -euo pipefail
DRY_RUN=false; [[ "${1:-}" == "--dry-run" ]] && DRY_RUN=true
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
RULESET="$ROOT/governance/spectral/api-style.yaml"
if [[ -z "${APIC_NAME:-}" ]]; then
  : "${LAB_PREFIX:?source scripts/setup/lab-shell.sh first (or set APIC_NAME/APIC_RESOURCE_GROUP)}" "${LAB_SUFFIX:?}"
  APIC_NAME="apic-$LAB_PREFIX-$LAB_SUFFIX"; APIC_RESOURCE_GROUP="rg-$LAB_PREFIX-shared"
fi
ANALYZER="${APIC_ANALYZER:-spectral-openapi}"
V="2024-06-01-preview"
ID="$(az apic show -g "${APIC_RESOURCE_GROUP:?}" -n "$APIC_NAME" --query id -o tsv)"
A="https://management.azure.com$ID/workspaces/default/analyzerConfigs/$ANALYZER"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT

az rest --method get --url "$A?api-version=$V" --query "{profile:name,analyzer:properties.analyzerType,state:properties.state}" -o tsv
current() { az rest --method post --url "$A/exportRuleset?api-version=$V" --query value -o tsv | tr -d '\r' | sed '1s/^\xEF\xBB\xBF//'; }
current > "$tmp/current.yaml"
if diff -q <(sed -e '$a\' "$tmp/current.yaml") "$RULESET" >/dev/null; then echo "Ruleset already deployed (identical)."; exit 0; fi
echo "==> differences (deployed -> Git):"; diff <(sed -e '$a\' "$tmp/current.yaml") "$RULESET" | head -40 || true
$DRY_RUN && { echo "Dry run — nothing deployed."; exit 0; }

python3 - "$RULESET" > "$tmp/body.json" <<'PY2'
import json, sys
print(json.dumps({"format": "inline-yaml", "value": open(sys.argv[1], encoding="utf-8").read()}))
PY2
TOKEN="$(az account get-access-token --query accessToken -o tsv)"
for attempt in $(seq 1 20); do   # 429 = another import still running
  code="$(curl -s -D "$tmp/h" -o "$tmp/r" -w "%{http_code}" -X POST -H "Authorization: Bearer $TOKEN" \
    -H "Content-Type: application/json" --data "@$tmp/body.json" "$A/importRuleset?api-version=$V")"
  [[ "$code" == "429" ]] && { sleep 20; continue; }; break
done
[[ "$code" == "202" ]] || { echo "importRuleset HTTP $code: $(head -c 300 "$tmp/r")" >&2; exit 1; }
op="$(tr -d '\r' < "$tmp/h" | awk 'tolower($1)=="location:"{print $2}')"
for i in $(seq 1 40); do
  sleep 15; res="$(curl -s -H "Authorization: Bearer $TOKEN" "$op")"
  [[ "$res" == *'"InProgress"'* ]] && continue
  if [[ "$res" == *'"Succeeded"'* ]]; then
    current > "$tmp/after.yaml"
    diff -q <(sed -e '$a\' "$tmp/after.yaml") "$RULESET" >/dev/null && { echo "==> deployed and verified (export identical to Git)"; exit 0; }
    echo "import succeeded but the exported ruleset differs from Git" >&2; exit 1
  fi
  # Known service defect (2026-12-09, J-11.3): inline-yaml/inline-json imports terminate with
  # "Property '\ufeffextends' has not been defined" even for the default ruleset; inline-zip is rejected.
  echo "importRuleset failed: $res" >&2; exit 1
done
echo "importRuleset still in progress after 10 min: $op" >&2; exit 1
