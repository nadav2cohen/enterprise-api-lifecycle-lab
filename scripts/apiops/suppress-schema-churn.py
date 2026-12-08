#!/usr/bin/env python3
"""Drop schema-ID churn from a fresh APIOps CLI extract (doc 08, ADR-022, J-9.2).

APIM regenerates an API's schema ID on every specification import, so after any publish the next extract renames
apis/<api>/schemas/<id>/ and rewrites "schemaId" in every operation file although nothing changed. Publishing that churn
incrementally to another instance PUTs operations that reference a schema ID the target does not have (no spec re-import),
which changes the target's contract (J-9.1 #11). For every API whose specification is unchanged against the Git revision,
this script restores operation files that differ only in schemaId/typeName, and the schema folder when its document is
unchanged. Real changes (specification, operation properties, operation policies) are kept.

Usage: suppress-schema-churn.py <artifacts-dir> [git-revision=HEAD]   (run from inside the repository)
"""
import json
import pathlib
import shutil
import subprocess
import sys

root = pathlib.Path(sys.argv[1]).resolve()
rev = sys.argv[2] if len(sys.argv) > 2 else "HEAD"
repo = pathlib.Path(subprocess.check_output(["git", "-C", str(root.parent), "rev-parse", "--show-toplevel"], text=True).strip())


def git_show(rel):
    r = subprocess.run(["git", "-C", str(repo), "show", f"{rev}:{rel}"], capture_output=True, text=True)
    return r.stdout if r.returncode == 0 else None


def git_ls(rel):
    out = subprocess.run(["git", "-C", str(repo), "ls-tree", "-r", "--name-only", rev, "--", rel], capture_output=True, text=True)
    return [line for line in out.stdout.splitlines() if line]


def without_schema_refs(node):
    if isinstance(node, dict):
        return {k: without_schema_refs(v) for k, v in node.items() if k not in ("schemaId", "typeName")}
    if isinstance(node, list):
        return [without_schema_refs(v) for v in node]
    return node


restored = 0
apis = root / "apis"
for api in sorted(p for p in apis.iterdir() if p.is_dir()) if apis.is_dir() else []:
    rel_api = api.relative_to(repo).as_posix()
    spec = next(iter(api.glob("specification.*")), None)
    if spec is None or git_show(spec.relative_to(repo).as_posix()) != spec.read_text(encoding="utf-8"):
        continue  # new API or changed specification: keep everything (publish re-imports the spec)

    for op in sorted(api.glob("operations/*/operationInformation.json")):
        old = git_show(op.relative_to(repo).as_posix())
        if old is not None and old != op.read_text(encoding="utf-8") and \
                without_schema_refs(json.loads(old)) == without_schema_refs(json.loads(op.read_text(encoding="utf-8"))):
            op.write_text(old, encoding="utf-8")
            restored += 1

    new_dirs = sorted(p for p in (api / "schemas").glob("*") if p.is_dir())
    old_files = git_ls(f"{rel_api}/schemas")
    old_dirs = sorted({pathlib.PurePosixPath(f).parent.as_posix() for f in old_files})
    if len(new_dirs) == 1 and len(old_dirs) == 1:
        new_doc = json.loads((new_dirs[0] / "schemaInformation.json").read_text(encoding="utf-8"))
        old_text = git_show(f"{old_dirs[0]}/schemaInformation.json")
        if old_text and new_doc.get("properties") == json.loads(old_text).get("properties"):
            shutil.rmtree(new_dirs[0])
            for f in old_files:
                target = repo / f
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_text(git_show(f), encoding="utf-8")
            restored += 1

print(f"schema-ID churn suppressed in {restored} item(s)")
