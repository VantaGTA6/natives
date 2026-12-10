"""Validate the catalog and generate docs/data.js.

Usage: python -I tools/build.py
"""
import hashlib
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DATA = ROOT / "data" / "vise-1.0.2.1.json"
SIGS = ROOT / "data" / "vise-signatures-1.0.2.1.json"
OUT = ROOT / "docs" / "data.js"

NAME_RE = re.compile(r"^[A-Z][A-Z0-9_]*::[A-Z0-9_]+$")
HASH_RE = re.compile(r"^0x[0-9A-F]{16}$")
RVA_RE = re.compile(r"^0x[0-9A-F]{6,8}$")


def fail(msg):
    print("ERRO: " + msg)
    sys.exit(1)


def load_catalog():
    raw = DATA.read_bytes()
    doc = json.loads(raw.decode("utf-8-sig"))
    if doc.get("schema") != "vise.native_map.v1":
        fail("unexpected schema: " + str(doc.get("schema")))
    natives = doc.get("natives") or []
    if not natives:
        fail("empty catalog")
    names, hashes = set(), set()
    for i, n in enumerate(natives):
        if set(n) != {"hash", "name", "rva"}:
            fail("entry %d has unexpected fields" % i)
        if not NAME_RE.match(n["name"]):
            fail("invalid name: " + n["name"])
        if not HASH_RE.match(n["hash"]):
            fail("invalid hash: " + n["hash"])
        if not RVA_RE.match(n["rva"]):
            fail("invalid rva: " + n["rva"])
        if n["name"] in names or n["hash"] in hashes:
            fail("duplicate name or hash: " + n["name"])
        names.add(n["name"])
        hashes.add(n["hash"])
    return doc, natives


def load_signatures(catalog_hashes):
    if not SIGS.exists():
        return {}, "0.0000000000000000"
    raw = SIGS.read_bytes()
    doc = json.loads(raw.decode("utf-8-sig"))
    if doc.get("schema") != "vanta.native-signatures.v1":
        fail("unexpected signatures schema: " + str(doc.get("schema")))
    out = {}
    for s in doc.get("signatures") or []:
        h = s["hash"].upper()
        if h not in catalog_hashes:
            fail("signature for unknown hash: " + h)
        if not (s.get("sig") or s.get("compact")):
            fail("signature entry without sig or compact: " + h)
        out[h] = s
    return out, hashlib.sha256(raw).hexdigest().upper()


def main():
    doc, natives = load_catalog()
    hashes = {n["hash"].upper() for n in natives}
    sigs, sig_digest = load_signatures(hashes)

    payload = []
    for n in sorted(natives, key=lambda x: x["name"]):
        item = {"name": n["name"], "hash": n["hash"], "rva": n["rva"]}
        s = sigs.get(n["hash"].upper())
        if s:
            if s.get("sig"):
                item["sig"] = s["sig"]
            if s.get("compact"):
                item["sigc"] = s["compact"]
            item["sigsrc"] = s.get("source", "")
            if s.get("confidence"):
                item["sigconf"] = s["confidence"]
        payload.append(item)

    body = {
        "build": doc["build"],
        "source": doc.get("source", ""),
        "sigsha": sig_digest[:16],
        "natives": payload,
    }
    txt = "window.VANTA_DATA = " + json.dumps(body, ensure_ascii=False, separators=(",", ":")) + ";\n"
    OUT.write_text(txt, encoding="utf-8")

    ns = {n["name"].split("::")[0] for n in natives}
    with_sig = sum(1 for p in payload if "sig" in p or "sigc" in p)
    print("build %s | %d natives | %d namespaces" % (doc["build"], len(natives), len(ns)))
    print("catalog sha256: " + hashlib.sha256(DATA.read_bytes()).hexdigest().upper())
    print("signatures: %d (%d sha256)" % (len(sigs), len(sig_digest)))
    print("natives with signature: %d/%d (%.1f%%)" % (with_sig, len(natives), 100.0 * with_sig / len(natives)))
    print("generated: docs/data.js (%.1f KB)" % (OUT.stat().st_size / 1024))


if __name__ == "__main__":
    main()
