"""Valida o catalogo e gera site/data.js.

Uso: python -I tools/build.py
"""
import hashlib
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DATA = ROOT / "data" / "vise-1.0.2.1.json"
OUT = ROOT / "site" / "data.js"

NAME_RE = re.compile(r"^[A-Z][A-Z0-9_]*::[A-Z0-9_]+$")
HASH_RE = re.compile(r"^0x[0-9A-F]{16}$")
RVA_RE = re.compile(r"^0x[0-9A-F]{6,8}$")


def fail(msg):
    print("ERRO: " + msg)
    sys.exit(1)


def main():
    raw = DATA.read_bytes()
    doc = json.loads(raw.decode("utf-8-sig"))

    if doc.get("schema") != "vise.native_map.v1":
        fail("schema inesperado: " + str(doc.get("schema")))
    if not re.fullmatch(r"\d+\.\d+\.\d+\.\d+", doc.get("build", "")):
        fail("build invalido: " + str(doc.get("build")))

    natives = doc.get("natives") or []
    if not natives:
        fail("catalogo vazio")

    names, hashes = set(), set()
    for i, n in enumerate(natives):
        for k in ("hash", "name", "rva"):
            if k not in n:
                fail("entrada " + str(i) + " sem campo " + k)
        if set(n) != {"hash", "name", "rva"}:
            fail("entrada " + str(i) + " com campos extras: " + str(sorted(set(n) - {"hash", "name", "rva"})))
        if not NAME_RE.match(n["name"]):
            fail("nome invalido: " + n["name"])
        if not HASH_RE.match(n["hash"]):
            fail("hash invalido: " + n["hash"])
        if not RVA_RE.match(n["rva"]):
            fail("rva invalido: " + n["rva"])
        if n["name"] in names:
            fail("nome duplicado: " + n["name"])
        if n["hash"] in hashes:
            fail("hash duplicado: " + n["hash"])
        names.add(n["name"])
        hashes.add(n["hash"])

    if len(hashes) != len(natives) or len(names) != len(natives):
        fail("hash ou nome nao unico")

    payload = {
        "build": doc["build"],
        "source": doc.get("source", ""),
        "natives": sorted(
            ({"name": n["name"], "hash": n["hash"], "rva": n["rva"]} for n in natives),
            key=lambda n: n["name"],
        ),
    }
    body = "window.VANTA_DATA = " + json.dumps(payload, ensure_ascii=False, separators=(",", ":")) + ";\n"
    OUT.write_text(body, encoding="utf-8")

    ns = {n["name"].split("::")[0] for n in natives}
    print("build " + doc["build"] + " | " + str(len(natives)) + " natives | " + str(len(ns)) + " namespaces")
    print("data sha256: " + hashlib.sha256(raw).hexdigest().upper())
    print("gerado: site/data.js (" + str(round(OUT.stat().st_size / 1024, 1)) + " KB)")


if __name__ == "__main__":
    main()
