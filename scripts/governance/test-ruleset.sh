#!/usr/bin/env bash
# Self-test of the Spectral ruleset (Phase 11, doc 11): every fixture in governance/spectral/tests must fail with exactly the
# rule codes listed in its "# expect:" header (only lab-* rules and rules made blocking are compared), and openapi/*.yaml must pass.
# Usage (repo root, after npm ci): ./scripts/governance/test-ruleset.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
RULESET=governance/spectral/.spectral.yaml
SPECTRAL=node_modules/.bin/spectral
fail=0

for f in governance/spectral/tests/*.yaml; do
  expected="$(sed -n 's/^# expect: //p' "$f" | tr ' ' '\n' | sort -u | grep -v '^$')"
  actual="$("$SPECTRAL" lint --ruleset "$RULESET" -f json --quiet "$f" 2>/dev/null \
    | node -e 'const r=JSON.parse(require("fs").readFileSync(0,"utf8")||"[]");console.log([...new Set(r.filter(x=>x.code.startsWith("lab-")||x.severity===0).map(x=>x.code))].sort().join("\n"))' || true)"
  if [[ "$expected" == "$actual" ]]; then echo "PASS  $f"; else
    echo "FAIL  $f"; diff <(echo "$expected") <(echo "$actual") | sed 's/^</  missing:/;s/^>/  unexpected:/' | grep -E 'missing|unexpected'; fail=1; fi
done

if "$SPECTRAL" lint --ruleset "$RULESET" --fail-severity error --quiet openapi/*.yaml >/dev/null 2>&1; then
  echo "PASS  openapi/*.yaml (no errors)"; else echo "FAIL  openapi/*.yaml has errors"; fail=1; fi
exit $fail
