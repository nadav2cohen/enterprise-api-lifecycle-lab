#!/usr/bin/env bash
# Breaking-change gate for the design-first contracts (Phase 11, doc 11, ADR-024).
# Compares every openapi/*.yaml with the same file at BASE (default origin/main) using oasdiff.
#   - stage (base info.x-lifecycle-stage) preview | production | deprecated -> breaking changes FAIL
#   - stage design | development | testing                                -> breaking changes reported only
#   - new file -> skipped; removed file of a released stage -> FAIL (retire it in API Center first)
# Approved exceptions: governance/oasdiff/err-ignore.txt. A breaking redesign is a new major version file (orders-v3.yaml).
# Usage (repo root): ./scripts/governance/check-breaking.sh [BASE]    CI: OASDIFF_FORMAT=githubactions
set -euo pipefail
cd "$(dirname "$0")/../.."
BASE="${1:-origin/main}"
OASDIFF="${OASDIFF:-tools/bin/oasdiff}"
FORMAT="${OASDIFF_FORMAT:-text}"
IGNORE=governance/oasdiff/err-ignore.txt
RELEASED='^(preview|production|deprecated)$'
git rev-parse --verify --quiet "$BASE^{commit}" >/dev/null || { echo "base $BASE not found (git fetch origin main)" >&2; exit 2; }
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
# GitHub workflow commands (::error) must start at column 0; indent only human-readable output.
# oasdiff reports the base copy's temp path; map it back to the repository path.
show() { sed "s#$tmp/#openapi/#g" | if [[ "$FORMAT" == "text" ]]; then sed 's/^/      /'; else cat; fi; }
stage_of() { sed -n 's/^  x-lifecycle-stage:[[:space:]]*\([a-z]*\).*/\1/p' "$1" | head -1; }
fail=0

for rev in openapi/*.yaml; do
  base="$tmp/$(basename "$rev")"
  if ! git show "$BASE:$rev" > "$base" 2>/dev/null; then echo "SKIP  $rev (new in this change)"; continue; fi
  stage="$(stage_of "$base")"
  out="$("$OASDIFF" breaking "$base" "$rev" --format "$FORMAT" --err-ignore "$IGNORE" --fail-on ERR 2>&1)" && rc=0 || rc=$?
  if [[ $rc -eq 0 ]]; then
    echo "PASS  $rev (stage ${stage:-unknown})"; [[ -n "$out" && "$out" != *"No breaking changes"* && "$out" != *"No changes detected"* ]] && echo "$out" | show
  elif [[ "$stage" =~ $RELEASED ]]; then
    echo "FAIL  $rev (stage $stage): breaking changes"; echo "$out" | show; fail=1
  else
    echo "WARN  $rev (stage ${stage:-unknown}, not released): breaking changes allowed"; echo "$out" | show
  fi
done

while read -r removed; do
  [[ -z "$removed" ]] && continue
  git show "$BASE:$removed" > "$tmp/removed.yaml"; stage="$(stage_of "$tmp/removed.yaml")"
  if [[ "$stage" =~ $RELEASED ]]; then echo "FAIL  $removed removed while stage $stage"; fail=1; else echo "PASS  $removed removed (stage ${stage:-unknown})"; fi
done < <(comm -23 <(git ls-tree --name-only "$BASE" openapi/ | grep '\.yaml$' | sort) <(ls openapi/*.yaml | sort))
exit $fail
