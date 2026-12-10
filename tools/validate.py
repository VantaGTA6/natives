"""Confere invariantes e a procedencia do catalogo.

Uso: python -I tools/validate.py
"""
import hashlib
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DATA = ROOT / "data" / "vise-1.0.2.1.json"
GEN = ROOT / "site" / "data.js"

# sha256 do arquivo vendorizado do VISE, registrado em NOTICE.md
EXPECTED = "FD1DE2D9742E298B86AFF0492CAF8DBC6498168B0C29307A128148E36FB4FCEF"


def fail(msg):
    print("FALHA: " + msg)
    sys.exit(1)


def main():
    raw = DATA.read_bytes()
    got = hashlib.sha256(raw).hexdigest().upper()
    if got != EXPECTED:
        fail("sha256 do dado diverge do registrado: " + got)

    doc = json.loads(raw.decode("utf-8-sig"))
    natives = doc["natives"]
    names = {n["name"] for n in natives}
    hashes = {n["hash"] for n in natives}

    if len(names) != len(natives):
        fail("nomes duplicados")
    if len(hashes) != len(natives):
        fail("hashes duplicados")
    if len({n["rva"] for n in natives}) != len(natives):
        fail("RVA duplicada (handlers deveriam ser unicos)")

    if not GEN.exists():
        fail("site/data.js ausente, rode tools/build.py")
    gen = GEN.read_text(encoding="utf-8")
    if json.dumps(doc["natives"][0]["name"]) in ("",):
        fail("dado suspeito")
    if "window.VANTA_DATA" not in gen:
        fail("site/data.js em formato inesperado")

    emb = json.loads(gen[len("window.VANTA_DATA = "):].rstrip().rstrip(";"))
    if len(emb["natives"]) != len(natives):
        fail("site/data.js dessincronizado: rode tools/build.py")
    emb_names = {n["name"] for n in emb["natives"]}
    if emb_names != names:
        fail("site/data.js dessincronizado: rode tools/build.py")

    print("ok: " + str(len(natives)) + " natives, " + str(len(hashes)) + " hashes unicos")
    print("ok: procedencia confere (" + got[:16] + "...)")
    print("ok: site/data.js sincronizado")


if __name__ == "__main__":
    main()
