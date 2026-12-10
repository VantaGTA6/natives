"""Check catalog invariants and provenance.

Usage: python -I tools/validate.py
"""
import hashlib
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DATA = ROOT / "data" / "vise-1.0.2.1.json"
SIGS = ROOT / "data" / "vise-signatures-1.0.2.1.json"
GEN = ROOT / "docs" / "data.js"

# sha256 of the vendored VISE profile, recorded in NOTICE.md
EXPECTED = "FD1DE2D9742E298B86AFF0492CAF8DBC6498168B0C29307A128148E36FB4FCEF"
# sha256 of data/vise-signatures-1.0.2.1.json, recorded in NOTICE.md
EXPECTED_SIGS = "263020B97906E733B675C6542359EBE0FB027F3B9C5BD3E1BD3EEA7D95EDA137"


def fail(msg):
    print("FAIL: " + msg)
    sys.exit(1)


def main():
    raw = DATA.read_bytes()
    got = hashlib.sha256(raw).hexdigest().upper()
    if got != EXPECTED:
        fail("data file sha256 differs from the recorded value: " + got)

    doc = json.loads(raw.decode("utf-8-sig"))
    natives = doc["natives"]
    names = {n["name"] for n in natives}
    hashes = {n["hash"] for n in natives}

    if len(names) != len(natives):
        fail("duplicate names")
    if len(hashes) != len(natives):
        fail("duplicate hashes")
    if len({n["rva"] for n in natives}) != len(natives):
        fail("duplicate RVA (handlers must be unique)")

    # signatures: must be a subset of the catalog, never invent entries
    sig_raw = SIGS.read_bytes()
    sig_digest = hashlib.sha256(sig_raw).hexdigest().upper()
    if sig_digest != EXPECTED_SIGS:
        fail("signature file sha256 differs from the recorded value: " + sig_digest)
    sig_doc = json.loads(sig_raw.decode("utf-8-sig"))
    sigs = {}
    for s in sig_doc["signatures"]:
        if s["hash"] not in hashes:
            fail("signature for hash outside the catalog: " + s["hash"])
        if not (s.get("sig") or s.get("compact")):
            fail("signature entry with no sig/compact: " + s["hash"])
        if s["hash"] in sigs:
            fail("duplicate signature hash: " + s["hash"])
        sigs[s["hash"]] = s

    # generated file must match the sources exactly
    if not GEN.exists():
        fail("docs/data.js missing, run tools/build.py")
    gen = GEN.read_text(encoding="utf-8")
    if "window.VANTA_DATA" not in gen:
        fail("docs/data.js has an unexpected format")
    emb = json.loads(gen[len("window.VANTA_DATA = "):].rstrip().rstrip(";"))
    if len(emb["natives"]) != len(natives):
        fail("docs/data.js out of sync: run tools/build.py")
    if {n["name"] for n in emb["natives"]} != names:
        fail("docs/data.js out of sync: run tools/build.py")

    with_sig = 0
    for n in emb["natives"]:
        h = next(x["hash"] for x in natives if x["name"] == n["name"])
        if "sig" not in n and "sigc" not in n:
            if h in sigs:
                fail("signature dropped in docs/data.js for " + n["name"])
            continue
        with_sig += 1
        s = sigs.get(h)
        if s is None:
            fail("invented signature in docs/data.js for " + n["name"])
        if n.get("sig", "") != s.get("sig", ""):
            fail("signature mismatch in docs/data.js for " + n["name"])
        if n.get("sigc", "") != s.get("compact", ""):
            fail("compact signature mismatch in docs/data.js for " + n["name"])

    print("ok: %d natives, %d unique hashes" % (len(natives), len(hashes)))
    print("ok: %d signatures, all backed by the source file" % len(sigs))
    print("ok: docs/data.js in sync (%d natives with signature)" % with_sig)
    print("ok: provenance matches (" + got[:16] + "... / " + sig_digest[:16] + "...)")


if __name__ == "__main__":
    main()
