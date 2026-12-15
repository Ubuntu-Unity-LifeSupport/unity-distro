#!/usr/bin/python3
# pool_check.py MANIFEST - UNITY-20261201-010 (copy of the UNITY-20261214-008 script): compare each manifest artifact's sha256 with the pool file of the same name.
# Read-only; the pool path is literal.
import glob, hashlib, json, os, sys

POOL = "/srv/aptly/pool"
m = json.load(open(sys.argv[1]))
print(f"{m['task_id']} {m['package']} {m['candidate_version']}: pool check against {sys.argv[1]} (pool names carry a hash prefix)")
bad = 0
for a in m["artifacts"]:
    name = a["file"]
    if name.endswith((".buildinfo", ".changes")):
        continue
    hits = glob.glob(os.path.join(POOL, "*", "*", "*_" + name))
    if len(hits) != 1:
        print(f"{name} pool files found: {len(hits)} MISSING/AMBIGUOUS"); bad += 1; continue
    h = hashlib.sha256(open(hits[0], "rb").read()).hexdigest()
    ok = h == a["sha256"]
    bad += not ok
    print(f"{name} pool={h[:20]} build={a['sha256'][:20]} {'ok' if ok else 'DIFFERENT'} ({os.path.relpath(hits[0], POOL)})")
print("result:", "PASS" if bad == 0 else f"FAIL ({bad})")
sys.exit(1 if bad else 0)
