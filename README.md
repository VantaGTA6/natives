# Vanta Natives

GTA VI native catalog (Xbox Series build `1.0.2.1`) for mod development.

**6,829 natives** with a canonical name, a 64-bit hash and a handler RVA as published by VISE.
**2,490 (36.5%) carry a disassembly-derived signature**, and every entry is cross-checked
against an independent NativeDB for the same executable.

> On a VISE 0.3.2 install, VISE's live handler check verified 6,814 handlers and skipped 15 at
> boot (VISE 0.4.0 verified 6,828). A catalogued native is not proof that it works in game.

**Browsable site:** https://vantagta6.github.io/natives/

> **Signature status:** 2,490 of 6,829 natives have a signature transcribed from VISE's
> handler analysis. The other 4,339 are callable by name and hash, but their arity and
> types are still unknown. The catalog never invents a signature: an entry is either
> backed by a source file in `data/` or shown as `not documented`.

**Community:** join the Vanta Discord at https://discord.gg/kn4qXazS9N

## Contents

| Path | Description |
|---|---|
| `data/vise-1.0.2.1.json` | catalog vendored from VISE (MIT), verbatim |
| `data/vise-signatures-1.0.2.1.json` | signatures transcribed from VISE disassembly docs |
| `data/vise-discovered-1.0.2.1.json` | 538 deep-RE entries: extra arity evidence and proposed names |
| `data/xcheck-scripthook-1794606036.json` | independent NativeDB (ScriptHook VI, CC BY 4.0), same build |
| `data/ragetools-natives-a8b3491.json` | ragetools/vi-natives `natives.json`: names, aliases, parameter names and types, descriptions, research |
| `data/ragetools-{enums,structs,game-events}-b930-a8b3491.json` | ragetools/vi-natives parser enums, structs and game events, same build |
| `schema/catalog.schema.json` | JSON Schema for the catalog |
| `docs/` | static browsable site (natives, enums, structs, game events) |
| `tools/build.py` | validates the data, joins every source by hash, generates `docs/data.js` |
| `tools/validate.py` | checks invariants, provenance and that nothing was invented |

## Usage

```
python -I tools/build.py       # validate and regenerate docs/data.js
python -I tools/validate.py    # check invariants
```

Open `docs/index.html` in a browser. No server required.

## Calling a native

With the VISE runtime loaded, in Luau:

```lua
-- name -> hash -> handler, resolved at runtime
local ped = PLAYER.PLAYER_PED_ID()
local coords = ENTITY.GET_ENTITY_COORDS(ped, true)
```

When a signature is listed, it was derived from the handler disassembly, for example:

```
PAD::ENABLE_CONTROL_ACTION   (int p0, Hash p1, BOOL p2) -> void
```

These are inferred from instruction usage, not from an official header. Treat them as a
strong starting point and confirm behaviour in game. When no signature is listed, start
from the self-explanatory names and validate before relying on a call.

## Independent checks

Every entry carries a second opinion from [ScriptHook VI](https://github.com/modpapi/scripthook-vi),
an independent NativeDB for the same executable (PE timestamp `1794606036`). Its `args` value
counts argument **VM cells**, so a `Vector3` counts as three; the site converts the signature
to cells and reports whether the two agree.

Where both sources describe the same native, **68.5% agree on the cell count** (721 of 1,053).
Disagreements are shown on the site instead of being hidden.

## ragetools/vi-natives

[ragetools/vi-natives](https://github.com/ragetools/vi-natives) (commit `a8b3491`, build `xboxsx-930`)
is joined by hash and shown on the site as its own section, next to the VISE fields, never merged
into them. It adds:

- **Parameter names and types for all 6,829 natives**, including the 4,339 VISE has no signature
  for: 4,153 of those have at least one concrete type, 841 have named parameters. Its `confidence`
  is shown with each entry; many are estimates (`rage.tools estimate low`, `...-medium`).
- **Documentation:** 237 descriptions, 220 with parameter descriptions, 186 with examples, aliases
  for 2,659 natives, and research data (script call counts, argument and return cells, evidence).
- **3,759 enums** (856 named, 49,127 values), **19,656 structs** (5,026 named, 79,222 fields) and
  **710 game events** from the game's parser data. They load on demand in their own tabs.

Agreement with VISE, computed by `tools/build.py`:

| Check | Agree | Differ |
|---|---:|---:|
| Hash coverage | 6,829 of 6,829 | 0 |
| Handler RVA | 6,829 | 0 |
| Name | 6,822 | 7 |
| Arity, where VISE has a signature | 2,490 | 0 |
| Returns a value or void | 2,490 | 0 |
| Full types, where VISE has a full signature | 1,053 | 0 |

These are **not independent confirmations**. VISE declares ragetools/vi-natives as a source of its
catalog, so full agreement is expected: it shows the two stayed consistent, not that either is right.
The 7 different names are recent ragetools renames (for example `PED::SET_PED_ALERTNESS` is
`_SET_PED_ARMOUR_TYPE` there). The site shows both names and prefers neither.

## Known limits

- **Partial signatures.** 4,339 natives still have no VISE signature. ragetools lists types for them, often estimated, shown as its own reading.
- **Signatures are inferred.** They come from disassembly evidence; the confidence field
  says how strong that evidence is (`verified-high`, `corroborated`, `...-medium`, `...-low`).
- **Sources disagree sometimes.** When VISE and ScriptHook VI differ, both readings are shown
  and neither is silently preferred.
- **Names are a community catalog**, not symbols shipped by Rockstar.
- **Build-specific.** Hashes and RVAs belong to build `1.0.2.1`; other builds need a resync.

## Provenance and license

The catalog, the signatures and the deep-RE entries come from
[VISE](https://github.com/letilav0/VISE) (MIT). The cross-check data comes from
[ScriptHook VI](https://github.com/modpapi/scripthook-vi) (CC BY 4.0). Extra names, parameters,
enums, structs and game events come from [ragetools/vi-natives](https://github.com/ragetools/vi-natives),
reused with permission. See `NOTICE.md`.
No leaked build, proprietary dump or protection-circumvention material was used to produce
this repository.

The code in this repository is MIT (see `LICENSE`).