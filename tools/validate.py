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
XCHK = ROOT / "data" / "xcheck-scripthook-1794606036.json"
DISC = ROOT / "data" / "vise-discovered-1.0.2.1.json"
RT_NAT = ROOT / "data" / "ragetools-natives-a8b3491.json"
RT_ENUM = ROOT / "data" / "ragetools-enums-b930-a8b3491.json"
RT_STRUCT = ROOT / "data" / "ragetools-structs-b930-a8b3491.json"
RT_EVENT = ROOT / "data" / "ragetools-game-events-b930-a8b3491.json"
GEN = ROOT / "docs" / "data.js"
GEN_ENUMS = ROOT / "docs" / "enums.js"
GEN_STRUCTS = ROOT / "docs" / "structs.js"
GEN_EVENTS = ROOT / "docs" / "events.js"

# sha256 of each vendored file, recorded in NOTICE.md
EXPECTED = "FD1DE2D9742E298B86AFF0492CAF8DBC6498168B0C29307A128148E36FB4FCEF"
EXPECTED_SIGS = "263020B97906E733B675C6542359EBE0FB027F3B9C5BD3E1BD3EEA7D95EDA137"
EXPECTED_XCHK = "E7A5073574DFEB85B26555964C3778434341F5243EE004AD0BDA0D35EC3911DB"
EXPECTED_DISC = "21D8A8ED60749828005AD0E831FC54E1313B4008137585B55E3A2599D2762BC0"
# ragetools/vi-natives: natives.json from its dist branch (built from main a8b3491), the rest from main a8b3491
EXPECTED_RT_NAT = "6D0B1096932329BE2586B8D1BB05D825447DF311EB22D8E2C83C60AF2D26A9F9"
EXPECTED_RT_ENUM = "DCF7C78B2455AB3C7FADE5CFA33514F56EDC6A8428CAF7BC0601CA089B5305F5"
EXPECTED_RT_STRUCT = "2A115F2F75E7B0FD64505EDE0295A8A8FF74C7BFA99E1E6E5490BC77BDF6FFD0"
EXPECTED_RT_EVENT = "6019EEA740BF6E50A9B442495891E4BA8481EC7C7266DFC5E27C128D881DBA64"


def fail(msg):
    print("FAIL: " + msg)
    sys.exit(1)


def check_digest(path, expected):
    digest = hashlib.sha256(path.read_bytes()).hexdigest().upper()
    if digest != expected:
        fail("%s sha256 differs from the recorded value: %s" % (path.name, digest))
    return digest


def load_js(path, var):
    if not path.exists():
        fail("docs/%s missing, run tools/build.py" % path.name)
    txt = path.read_text(encoding="utf-8")
    prefix = "window.%s = " % var
    if not txt.startswith(prefix):
        fail("docs/%s has an unexpected format" % path.name)
    return json.loads(txt[len(prefix):].rstrip().rstrip(";"))


def main():
    got = check_digest(DATA, EXPECTED)

    doc = json.loads(DATA.read_bytes().decode("utf-8-sig"))
    natives = doc["natives"]
    names = {n["name"] for n in natives}
    hashes = {n["hash"] for n in natives}
    if len(names) != len(natives):
        fail("duplicate names")
    if len(hashes) != len(natives):
        fail("duplicate hashes")
    if len({n["rva"] for n in natives}) != len(natives):
        fail("duplicate RVA (handlers must be unique)")

    # signatures: subset of the catalog, never invented
    sig_digest = check_digest(SIGS, EXPECTED_SIGS)
    sig_doc = json.loads(SIGS.read_bytes().decode("utf-8-sig"))
    sigs = {}
    for s in sig_doc["signatures"]:
        if s["hash"] not in hashes:
            fail("signature for hash outside the catalog: " + s["hash"])
        if not (s.get("sig") or s.get("compact")):
            fail("signature entry with no sig/compact: " + s["hash"])
        if s["hash"] in sigs:
            fail("duplicate signature hash: " + s["hash"])
        sigs[s["hash"]] = s

    # cross-check: same build, one entry per catalog hash
    xchk_digest = check_digest(XCHK, EXPECTED_XCHK)
    xchk_doc = json.loads(XCHK.read_bytes().decode("utf-8-sig"))
    xchk = {}
    for e in xchk_doc["entries"]:
        if e["hash"] not in hashes:
            fail("xcheck for hash outside the catalog: " + e["hash"])
        xchk[e["hash"]] = e
    if len(xchk) != len(xchk_doc["entries"]):
        fail("duplicate hashes in xcheck")

    # discoveries: catalog entries with extra evidence, not new natives
    disc_digest = check_digest(DISC, EXPECTED_DISC)
    disc_doc = json.loads(DISC.read_bytes().decode("utf-8-sig"))
    disc = {}
    for d in disc_doc["natives"]:
        if d["hash"] not in hashes:
            fail("discovery outside the catalog: " + d["hash"])
        disc[d["hash"]] = d

    # ragetools/vi-natives: same 64-bit hashes as the catalog, kept as a separate source
    rt_digest = check_digest(RT_NAT, EXPECTED_RT_NAT)
    rt_doc = json.loads(RT_NAT.read_bytes().decode("utf-8"))
    rt = {}
    for ns, group in rt_doc.items():
        for h, t in group.items():
            if h not in hashes:
                fail("ragetools native outside the catalog: " + h)
            if h in rt:
                fail("duplicate ragetools hash: " + h)
            rt[h] = (ns, t)
    rt_types = {}
    for path, expected, key in ((RT_ENUM, EXPECTED_RT_ENUM, "enums"), (RT_STRUCT, EXPECTED_RT_STRUCT, "structs"),
                                (RT_EVENT, EXPECTED_RT_EVENT, "events")):
        check_digest(path, expected)
        rt_types[key] = json.loads(path.read_bytes().decode("utf-8"))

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

    name_to_hash = {n["name"]: n["hash"] for n in natives}
    with_sig = 0
    for n in emb["natives"]:
        h = name_to_hash[n["name"]]
        if "sig" in n or "sigc" in n:
            with_sig += 1
            s = sigs.get(h)
            if s is None:
                fail("invented signature in docs/data.js for " + n["name"])
            if n.get("sig", "") != s.get("sig", ""):
                fail("signature mismatch in docs/data.js for " + n["name"])
            if n.get("sigc", "") != s.get("compact", ""):
                fail("compact signature mismatch in docs/data.js for " + n["name"])
        elif h in sigs:
            fail("signature dropped in docs/data.js for " + n["name"])
        if "x" in n and h not in xchk:
            fail("invented cross-check for " + n["name"])
        if "ev" in n and h not in disc:
            fail("invented discovery evidence for " + n["name"])
        if "rt" in n:
            if h not in rt:
                fail("invented ragetools entry for " + n["name"])
            ns, t = rt[h]
            r = n["rt"]
            if r.get("n", n["name"]) != ns + "::" + t["name"]:
                fail("ragetools name mismatch for " + n["name"])
            if r["r"] != t["return_type"] or r["c"] != t["confidence"]:
                fail("ragetools return type or confidence mismatch for " + n["name"])
            if [q[:2] for q in r["p"]] != [[q["type"], q["name"]] for q in t["params"]]:
                fail("ragetools parameters mismatch for " + n["name"])
            if [q[2] if len(q) > 2 else "" for q in r["p"]] != [q["description"] for q in t["params"]]:
                fail("ragetools parameter descriptions mismatch for " + n["name"])
            if r.get("al", []) != t["aliases"] or r.get("d", "") != t["description"]:
                fail("ragetools aliases or description mismatch for " + n["name"])
        elif h in rt:
            fail("ragetools entry dropped in docs/data.js for " + n["name"])

    # enums, structs and game events: each generated row is its source row, nothing added
    emb_enums = load_js(GEN_ENUMS, "VANTA_ENUMS")
    src_enums = rt_types["enums"]["enums"]
    if len(emb_enums["enums"]) != len(src_enums):
        fail("docs/enums.js out of sync: run tools/build.py")
    for h, name, values in emb_enums["enums"]:
        e = src_enums.get(h)
        if e is None or e["name"] != name or values != [[v["name"], v["hash"], v["value"]] for v in e["values"]]:
            fail("docs/enums.js differs from the source for " + h)
    emb_structs = load_js(GEN_STRUCTS, "VANTA_STRUCTS")
    src_structs = rt_types["structs"]["structs"]
    if len(emb_structs["structs"]) != len(src_structs):
        fail("docs/structs.js out of sync: run tools/build.py")
    for h, name, size, align, base, fields in emb_structs["structs"]:
        x = src_structs.get(h)
        if x is None or [x["name"], x["size"], x["align"], x["base"]] != [name, size, align, base]:
            fail("docs/structs.js differs from the source for " + h)
        if fields != [[f["name"], f["hash"], f["offset"], f["size"], f["align"], f["type"], f["kind"], f["subtype"]]
                      for f in x["fields"]]:
            fail("docs/structs.js fields differ from the source for " + h)
    emb_events = load_js(GEN_EVENTS, "VANTA_EVENTS")
    if emb_events["events"] != rt_types["events"]["events"]:
        fail("docs/events.js differs from the source")

    print("ok: %d natives, %d unique hashes" % (len(natives), len(hashes)))
    print("ok: %d signatures, %d cross-check entries, %d discoveries" % (len(sigs), len(xchk), len(disc)))
    print("ok: docs/data.js in sync (%d natives with signature)" % with_sig)
    print("ok: ragetools %d natives, %d enums, %d structs, %d game events" % (
        len(rt), len(src_enums), len(src_structs), len(emb_events["events"])))
    print("ok: provenance matches (" + got[:12] + ".. / " + sig_digest[:12] + ".. / " + xchk_digest[:12] + ".. / " + disc_digest[:12] + ".. / " + rt_digest[:12] + "..)")


if __name__ == "__main__":
    main()
