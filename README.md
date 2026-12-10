# Vanta Natives

GTA VI native catalog (Xbox Series build `1.0.2.1`) for mod development.

**6,829 natives** with a canonical name, a 64-bit hash and a binary-verified handler RVA.
**2,490 of them (36.5%) also carry a disassembly-derived signature** with argument types,
return type and a confidence rating.

**Browsable site:** https://vantagta6.github.io/natives/

> **Signature status:** 2,490 of 6,829 natives have a signature transcribed from VISE's
> handler analysis. The other 4,339 are callable by name and hash, but their arity and
> types are still unknown. The catalog never invents a signature: an entry is either
> backed by the source file in `data/` or shown as `not documented`.

## Contents

| Path | Description |
|---|---|
| `data/vise-1.0.2.1.json` | catalog vendored from VISE (MIT), verbatim |
| `data/vise-signatures-1.0.2.1.json` | signatures transcribed from VISE disassembly docs |
| `schema/catalog.schema.json` | JSON Schema for the catalog |
| `docs/` | static browsable site (search, namespace filter, signature view) |
| `tools/build.py` | validates the data, joins signatures by hash, generates `docs/data.js` |
| `tools/validate.py` | checks invariants, provenance and that no signature was invented |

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

## Known limits

- **Partial signatures.** 4,339 natives still have no documented signature.
- **Signatures are inferred.** They come from disassembly evidence; the confidence field
  says how strong that evidence is (`verified-high`, `corroborated`, `...-medium`, `...-low`).
- **Names are a community catalog**, not symbols shipped by Rockstar.
- **Build-specific.** Hashes and RVAs belong to build `1.0.2.1`; other builds need a resync.

## Provenance and license

The catalog and the signatures come from [VISE](https://github.com/letilav0/VISE) under the
MIT license (see `NOTICE.md`). No leaked build, proprietary dump or protection-circumvention
material was used to produce this repository.

The code in this repository is MIT (see `LICENSE`).
