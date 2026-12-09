#!/usr/bin/env bash
# Lints every API definition registered in Azure API Center with the portable style guide (Phase 11c, doc 11, ADR-026):
# exports each definition (design-stage APIs from Git and the specifications synchronized from APIM PROD) and runs Spectral
# with governance/spectral/api-style.yaml — the same rules CI applies to the Git contracts, minus the contract-only rules.
# Complements the managed API analysis, whose custom ruleset cannot be deployed yet (service defect, J-11.3).
# Usage (repo root, lab shell, after npm ci): ./scripts/governance/lint-apic-inventory.sh [--fail-on-error]
# Targets: APIC_NAME / APIC_RESOURCE_GROUP, else derived from LAB_PREFIX / LAB_SUFFIX. Requires: Reader on the API center.
set -euo pipefail
FAIL=false; [[ "${1:-}" == "--fail-on-error" ]] && FAIL=true
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
RULESET="$ROOT/governance/spectral/api-style.yaml"
SPECTRAL="$ROOT/node_modules/.bin/spectral"
[[ -x "$SPECTRAL" ]] || { echo "Spectral not installed; run: npm ci" >&2; exit 1; }
if [[ -z "${APIC_NAME:-}" ]]; then
  : "${LAB_PREFIX:?source scripts/setup/lab-shell.sh first (or set APIC_NAME/APIC_RESOURCE_GROUP)}" "${LAB_SUFFIX:?}"
  APIC_NAME="apic-$LAB_PREFIX-$LAB_SUFFIX"; APIC_RESOURCE_GROUP="rg-$LAB_PREFIX-shared"
fi
S=(-g "${APIC_RESOURCE_GROUP:?}" -n "$APIC_NAME")
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
total_errors=0
printf "%-14s %-10s %-12s %-10s %6s %6s  %s\n" API VERSION STAGE DEFINITION ERRORS WARN "TOP FINDINGS"
while IFS=$'\t' read -r api title; do
  while IFS=$'\t' read -r ver vtitle stage; do
    while IFS=$'\t' read -r def spec; do
      [[ "$spec" =~ ^(openapi|asyncapi)$ ]] || continue
      f="$tmp/$api-$ver-$def.spec"
      az apic api definition export-specification "${S[@]}" --api-id "$api" --version-id "$ver" --definition-id "$def" \
        --file-name "$f" -o none 2>/dev/null || { echo "  export failed: $title $vtitle $def" >&2; continue; }
      "$SPECTRAL" lint --ruleset "$RULESET" -f json --quiet "$f" > "$tmp/r.json" 2>/dev/null || true
      read -r e w top < <(node -e '
        const r=JSON.parse(require("fs").readFileSync(process.argv[1],"utf8")||"[]");const c={};
        for(const x of r) if(x.severity<=1) c[x.code]=(c[x.code]||0)+1;
        const top=Object.entries(c).sort((a,b)=>b[1]-a[1]).slice(0,3).map(([k,v])=>k+"×"+v).join(", ")||"-";
        console.log(r.filter(x=>x.severity===0).length, r.filter(x=>x.severity===1).length, top)' "$tmp/r.json")
      total_errors=$((total_errors+e))
      printf "%-14.14s %-10.10s %-12s %-10.10s %6s %6s  %s\n" "$title" "$vtitle" "$stage" "$def" "$e" "$w" "$top"
    done < <(az apic api definition list "${S[@]}" --api-id "$api" --version-id "$ver" --query "[].[name, specification.name]" -o tsv)
  done < <(az apic api version list "${S[@]}" --api-id "$api" --query "[].[name, title, lifecycleStage]" -o tsv)
done < <(az apic api list "${S[@]}" --query "[].[name, title]" -o tsv)
echo "==> $total_errors error(s) with $(basename "$RULESET")"
$FAIL && [[ $total_errors -gt 0 ]] && exit 1
exit 0
