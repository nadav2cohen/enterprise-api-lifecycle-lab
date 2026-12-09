#!/usr/bin/env python3
"""Rewrite absolute APIM ARM IDs in APIOps CLI artifacts to instance-relative paths (doc 08, ADR-022).

`apiops extract` (1.0.5) writes the full ARM ID of the source instance into every *.json artifact
("id", apiVersionSetId, tagId, scope, ...). They identify the source subscription/instance — which must not be
committed to a public repository — and they are environment-specific noise in PR diffs. APIM accepts the
relative form ("/apiVersionSets/orders"); the CLI strips/normalizes source IDs on publish anyway.

Phase 11b: named values tagged "per-environment" (tenant ID, Entra app IDs) are environment identifiers. Their value is
reset to the placeholder below; the real value is set per environment by apiops/cli/configuration.<env>.yaml (ADR-025).

Usage: normalize-artifacts.py <artifacts-dir>   (idempotent; prints the number of files changed)
"""
import json
import pathlib
import re
import sys

ABSOLUTE = re.compile(
    r"/subscriptions/[0-9A-Fa-f-]{36}/resourceGroups/[^/\"]+/providers/Microsoft\.ApiManagement/service/[^/\"]+",
    re.IGNORECASE,
)
PLACEHOLDER = "__SET_PER_ENVIRONMENT__"
root = pathlib.Path(sys.argv[1])
changed = 0
for path in sorted(root.glob("namedValues/*/namedValueInformation.json")):
    data = json.loads(path.read_text(encoding="utf-8"))
    props = data.get("properties", {})
    if "per-environment" in (props.get("tags") or []) and not props.get("secret") and props.get("value") != PLACEHOLDER:
        props["value"] = PLACEHOLDER
        path.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
        changed += 1
for path in sorted(root.rglob("*.json")):
    text = path.read_text(encoding="utf-8")
    new = ABSOLUTE.sub("", text)
    if new != text:
        path.write_text(new, encoding="utf-8")
        changed += 1
leftover = [str(p) for p in root.rglob("*") if p.is_file() and re.search(r"/subscriptions/[0-9A-Fa-f-]{36}", p.read_text(encoding="utf-8", errors="ignore"))]
print(f"normalized {changed} file(s)")
if leftover:
    sys.exit("absolute subscription IDs remain in: " + ", ".join(leftover))
