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
XCHK = ROOT / "data" / "xcheck-scripthook-1794606036.json"
DISC = ROOT / "data" / "vise-discovered-1.0.2.1.json"
RT_NAT = ROOT / "data" / "ragetools-natives-a8b3491.json"
RT_ENUM = ROOT / "data" / "ragetools-enums-b930-a8b3491.json"
RT_STRUCT = ROOT / "data" / "ragetools-structs-b930-a8b3491.json"
RT_EVENT = ROOT / "data" / "ragetools-game-events-b930-a8b3491.json"
OUT = ROOT / "docs" / "data.js"
OUT_ENUMS = ROOT / "docs" / "enums.js"
OUT_STRUCTS = ROOT / "docs" / "structs.js"
OUT_EVENTS = ROOT / "docs" / "events.js"
RT_BUILD = "xboxsx-930"
JOAAT_RE = re.compile(r"^0x[0-9A-F]{8}$")

NAME_RE = re.compile(r"^[A-Z][A-Z0-9_]*::[A-Z0-9_]+$")
HASH_RE = re.compile(r"^0x[0-9A-F]{16}$")
RVA_RE = re.compile(r"^0x[0-9A-F]{6,8}$")


def fail(msg):
    print("ERRO: " + msg)
    sys.exit(1)


def load_json(path):
    return json.loads(path.read_bytes().decode("utf-8-sig"))


def load_catalog():
    doc = load_json(DATA)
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
    return out, hashlib.sha256(raw).hexdigest().upper()[:16]


def load_xcheck(catalog_hashes):
    raw = XCHK.read_bytes()
    doc = json.loads(raw.decode("utf-8-sig"))
    if doc.get("schema") != "vanta.native-xcheck.v1":
        fail("unexpected xcheck schema: " + str(doc.get("schema")))
    out = {}
    for e in doc.get("entries") or []:
        h = e["hash"].upper()
        if h not in catalog_hashes:
            fail("xcheck for unknown hash: " + h)
        out[h] = e
    if len(out) != len(doc.get("entries") or []):
        fail("duplicate hashes in xcheck")
    return out, hashlib.sha256(raw).hexdigest().upper()[:16]


def load_discovered(catalog_hashes):
    raw = DISC.read_bytes()
    doc = json.loads(raw.decode("utf-8-sig"))
    if doc.get("schema") != "vanta.discovered-natives.v1":
        fail("unexpected discovered schema: " + str(doc.get("schema")))
    out = {}
    for d in doc.get("natives") or []:
        h = d["hash"].upper()
        if h not in catalog_hashes:
            fail("discovery outside the catalog: " + h)
        out[h] = d
    return out, hashlib.sha256(raw).hexdigest().upper()[:16]


def load_ragetools_natives(catalog):
    """ragetools/vi-natives natives.json: {NAMESPACE: {hash: native}}, joined by hash only."""
    raw = RT_NAT.read_bytes()
    doc = json.loads(raw.decode("utf-8"))
    out = {}
    for ns, group in doc.items():
        for h, t in group.items():
            if not HASH_RE.match(h):
                fail("ragetools: invalid hash " + h)
            if h.upper() not in catalog:
                fail("ragetools: native outside the catalog: " + h)
            if h.upper() in out:
                fail("ragetools: duplicate hash " + h)
            out[h.upper()] = (ns, t)
    return out, hashlib.sha256(raw).hexdigest().upper()[:16]


def load_ragetools_types():
    enums = json.loads(RT_ENUM.read_bytes().decode("utf-8"))
    structs = json.loads(RT_STRUCT.read_bytes().decode("utf-8"))
    events = json.loads(RT_EVENT.read_bytes().decode("utf-8"))
    for name, d in (("enums", enums), ("structs", structs), ("game-events", events)):
        if d.get("build") != RT_BUILD:
            fail("ragetools %s: unexpected build %s" % (name, d.get("build")))
    for h in list(enums["enums"]) + list(structs["structs"]):
        if not JOAAT_RE.match(h):
            fail("ragetools: invalid type hash " + h)
    return enums, structs, events


def rt_item(ns, t, catalog_name):
    """The ragetools reading of one native, kept apart from the VISE fields."""
    r = {"c": t.get("confidence") or "", "r": t.get("return_type") or "",
         "p": [[q["type"], q["name"]] + ([q["description"]] if q.get("description") else []) for q in t.get("params") or []]}
    full = ns + "::" + t["name"]
    if full != catalog_name:
        r["n"] = full
    if t.get("aliases"):
        r["al"] = t["aliases"]
    for key, short in (("description", "d"), ("return_description", "rd"), ("examples", "ex")):
        if t.get(key):
            r[short] = t[key]
    res = t.get("research") or {}
    for key, short in (("rva", "v"), ("calls", "k"), ("arg_cells", "ac"), ("return_cells", "rc"), ("evidence", "e"),
                       ("estimate", "es"), ("estimate_confidence", "esc"), ("estimate_evidence", "ese")):
        if res.get(key) not in (None, ""):
            r[short] = res[key]
    return r


def vise_shape(s):
    """(argument types or None, arity, returns a value) of a VISE signature entry."""
    sig = s.get("sig")
    if sig and "(" in sig:
        inside = sig[sig.find("(") + 1:sig.rfind(")")]
        ret = sig.split("->", 1)[1].strip() if "->" in sig else ""
        types = []
        for arg in [a.strip() for a in inside.split(",") if a.strip()]:
            m = re.fullmatch(r"(.*?)\s*([A-Za-z_]\w*)", arg)
            types.append((m.group(1) if m and m.group(1) else arg).replace(" ", ""))
        return types, len(types), ret.lower() not in ("", "void"), ret
    args, _, ret = (s.get("compact") or "").partition("->")
    return None, len([a for a in args.split(",") if a.strip()]), ret.strip() != "", None


def cells(sig):
    """Cell count a logical signature occupies, for cross-checking."""
    if not sig or "(" not in sig:
        return None
    inside = sig[sig.find("(") + 1:sig.rfind(")")]
    n = 0
    for arg in [a.strip() for a in inside.split(",") if a.strip()]:
        t = arg.replace("*", "").split()[0].lower()
        n += 3 if t in ("vector3", "v3", "float3") else 1
    return n


def main():
    doc, natives = load_catalog()
    hashes = {n["hash"].upper() for n in natives}
    sigs, sig_digest = load_signatures(hashes)
    xc, xc_digest = load_xcheck(hashes)
    disc, disc_digest = load_discovered(hashes)
    rt, rt_digest = load_ragetools_natives(hashes)
    enums, structs, events = load_ragetools_types()
    st = {k: 0 for k in ("name_same", "name_diff", "rva_same", "rva_diff", "arity_agree", "arity_differ",
                         "ret_agree", "ret_differ", "types_agree", "types_differ")}

    payload = []
    agree = differ = 0
    for n in sorted(natives, key=lambda x: x["name"]):
        h = n["hash"].upper()
        item = {"name": n["name"], "hash": n["hash"], "rva": n["rva"]}

        s = sigs.get(h)
        if s:
            if s.get("sig"):
                item["sig"] = s["sig"]
            if s.get("compact"):
                item["sigc"] = s["compact"]
            if s.get("source"):
                item["sigsrc"] = s["source"]
            if s.get("confidence"):
                item["sigconf"] = s["confidence"]

        d = disc.get(h)
        if d:
            ev = {"c": d.get("confidence") or "", "a": d.get("arg_cells"), "r": d.get("return_cells")}
            if d.get("sig"):
                ev["s"] = d["sig"]
            alt = (d.get("name") or "").split("::")[-1]
            if alt and alt != n["name"].split("::")[-1]:
                ev["n"] = d["name"]
            item["ev"] = ev

        x = xc.get(h)
        if x:
            xr = {"a": x.get("args"), "c": x.get("conf") or ""}
            if x.get("alias"):
                xr["n"] = x["alias"]
            item["x"] = xr
            if "sig" in item:
                c = cells(item["sig"])
                if c is not None and x.get("args") is not None:
                    if c == x["args"]:
                        agree += 1
                    else:
                        differ += 1

        if h in rt:
            ns, t = rt[h]
            r = rt_item(ns, t, n["name"])
            item["rt"] = r
            st["name_diff" if "n" in r else "name_same"] += 1
            if "v" in r:
                st["rva_same" if r["v"].upper() == n["rva"].upper() else "rva_diff"] += 1
            if s:
                types, arity, has_ret, ret = vise_shape(s)
                st["arity_agree" if arity == len(r["p"]) else "arity_differ"] += 1
                st["ret_agree" if has_ret == (r["r"].lower() != "void") else "ret_differ"] += 1
                if types is not None and arity == len(r["p"]):
                    same = [x.lower() for x in types] == [q[0].replace(" ", "").lower() for q in r["p"]] \
                        and ret.lower() == r["r"].lower()
                    st["types_agree" if same else "types_differ"] += 1

        payload.append(item)

    body = {
        "build": doc["build"],
        "source": doc.get("source", ""),
        "sigsha": sig_digest,
        "xsha": xc_digest,
        "dsha": disc_digest,
        "rtsha": rt_digest,
        "rtbuild": RT_BUILD,
        "natives": payload,
    }
    txt = "window.VANTA_DATA = " + json.dumps(body, ensure_ascii=False, separators=(",", ":")) + ";\n"
    OUT.write_text(txt, encoding="utf-8", newline="\n")

    write_js(OUT_ENUMS, "VANTA_ENUMS", {"build": enums["build"], "enums": [
        [h, e["name"], [[v["name"], v["hash"], v["value"]] for v in e["values"]]]
        for h, e in sorted(enums["enums"].items())]})
    write_js(OUT_STRUCTS, "VANTA_STRUCTS", {"build": structs["build"], "structs": [
        [h, x["name"], x["size"], x["align"], x["base"],
         [[f["name"], f["hash"], f["offset"], f["size"], f["align"], f["type"], f["kind"], f["subtype"]] for f in x["fields"]]]
        for h, x in sorted(structs["structs"].items())]})
    write_js(OUT_EVENTS, "VANTA_EVENTS", {"build": events["build"], "notes": events.get("notes") or {}, "events": events["events"]})

    ns = {n["name"].split("::")[0] for n in natives}
    with_sig = sum(1 for p in payload if "sig" in p or "sigc" in p)
    print("build %s | %d natives | %d namespaces" % (doc["build"], len(natives), len(ns)))
    print("catalog sha256: " + hashlib.sha256(DATA.read_bytes()).hexdigest().upper())
    print("signatures: %d | xcheck: %d | discoveries: %d" % (len(sigs), len(xc), len(disc)))
    print("natives with signature: %d/%d (%.1f%%)" % (with_sig, len(natives), 100.0 * with_sig / len(natives)))
    if agree + differ:
        print("cross-check: %d agree / %d differ (%.1f%% cell agreement)" % (agree, differ, 100.0 * agree / (agree + differ)))
    print("ragetools: %d natives | names %d same / %d differ | rva %d same / %d differ" %
          (len(rt), st["name_same"], st["name_diff"], st["rva_same"], st["rva_diff"]))
    print("ragetools vs VISE signatures: arity %d agree / %d differ | returns value %d agree / %d differ | full types %d agree / %d differ" %
          (st["arity_agree"], st["arity_differ"], st["ret_agree"], st["ret_differ"], st["types_agree"], st["types_differ"]))
    print("ragetools types: %d enums | %d structs | %d game events" % (len(enums["enums"]), len(structs["structs"]), len(events["events"])))
    for f in (OUT, OUT_ENUMS, OUT_STRUCTS, OUT_EVENTS):
        print("generated: docs/%s (%.1f KB)" % (f.name, f.stat().st_size / 1024))


def write_js(path, var, body):
    txt = "window.%s = " % var + json.dumps(body, ensure_ascii=False, separators=(",", ":")) + ";\n"
    path.write_text(txt, encoding="utf-8", newline="\n")


if __name__ == "__main__":
    main()
