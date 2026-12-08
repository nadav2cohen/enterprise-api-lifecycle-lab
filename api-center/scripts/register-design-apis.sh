#!/usr/bin/env bash
# Registers design-stage APIs from Git in Azure API Center (Phase 10, doc 09, ADR-023).
# Source of truth: api-center/metadata/design-apis.json + the referenced OpenAPI files. Every call is a create-or-update,
# so re-running converges; the specification is re-imported each time.
# Usage (from repo root, after `source scripts/setup/lab-shell.sh`):
#   ./api-center/scripts/register-design-apis.sh [--dry-run]
# Targets: APIC_NAME / APIC_RESOURCE_GROUP (CI), otherwise derived from LAB_PREFIX / LAB_SUFFIX.
# Requires: az extension apic-extension; Azure API Center Service Contributor (or Contributor) on the API center.
set -euo pipefail
DRY_RUN=false; [[ "${1:-}" == "--dry-run" ]] && DRY_RUN=true
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
CATALOG="$ROOT/api-center/metadata/design-apis.json"
if [[ -z "${APIC_NAME:-}" ]]; then
  : "${LAB_PREFIX:?source scripts/setup/lab-shell.sh first (or set APIC_NAME/APIC_RESOURCE_GROUP)}" "${LAB_SUFFIX:?}"
  APIC_NAME="apic-$LAB_PREFIX-$LAB_SUFFIX"; APIC_RESOURCE_GROUP="rg-$LAB_PREFIX-shared"
fi
: "${APIC_RESOURCE_GROUP:?}"
S=(-g "$APIC_RESOURCE_GROUP" -n "$APIC_NAME")
az apic show "${S[@]}" --query "{name:name,sku:sku.name}" -o tsv

# Emit one tab-separated command spec per line from the catalog (keeps JSON handling out of bash).
plan="$(mktemp)"; trap 'rm -f "$plan"' EXIT
python3 - "$CATALOG" "$ROOT" > "$plan" <<'PY'
import json, sys, pathlib
cat = json.load(open(sys.argv[1])); root = pathlib.Path(sys.argv[2])
for api in cat["apis"]:
    print("\t".join(["api", api["apiId"], api["title"], api["type"], api["summary"], api["description"],
                     json.dumps(api.get("contacts", [])), json.dumps(api.get("license", {})), json.dumps(api.get("customProperties", {}))]))
    for v in api["versions"]:
        spec = root / v["file"]
        if not spec.is_file(): sys.exit(f"missing specification {spec}")
        print("\t".join(["version", api["apiId"], v["versionId"], v["title"], v["lifecycleStage"], v["definitionId"],
                         v["definitionTitle"], json.dumps(v["specification"]), str(spec)]))
PY

while IFS=$'\t' read -r kind a b c d e f g h; do
  if [[ "$kind" == "api" ]]; then
    echo "==> API $a ($b)"
    $DRY_RUN && { echo "  [dry-run] api create $a"; continue; }
    az apic api create "${S[@]}" --api-id "$a" --title "$b" --type "$c" --summary "$d" --description "$e" \
      --contacts "$f" --license "$g" --custom-properties "$h" -o none
    echo "  created/updated: api $a"
  else
    echo "==> version $a/$b ($d) <- ${h#$ROOT/}"
    $DRY_RUN && { echo "  [dry-run] version create $b, definition $e, import ${h#$ROOT/}"; continue; }
    az apic api version create "${S[@]}" --api-id "$a" --version-id "$b" --title "$c" --lifecycle-stage "$d" -o none
    az apic api definition create "${S[@]}" --api-id "$a" --version-id "$b" --definition-id "$e" --title "$f" -o none
    az apic api definition import-specification "${S[@]}" --api-id "$a" --version-id "$b" --definition-id "$e" \
      --format inline --specification "$g" --value "$(cat "$h")" -o none
    echo "  created/updated: version $b, definition $e (specification imported)"
  fi
done < "$plan"

$DRY_RUN && { echo "Dry run complete; nothing changed."; exit 0; }
echo "==> Catalog"
az apic api list "${S[@]}" --query "[].{api:name,title:title,stage:lifecycleStage,kind:kind}" -o table
