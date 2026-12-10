# Vanta Natives

GTA VI native catalog (Xbox Series build `1.0.2.1`) for mod development.

**6,829 natives** with a canonical name, a 64-bit hash and a binary-verified handler RVA.

**Browsable site:** https://vantagta6.github.io/natives/

> **Parameter status:** no parameter signatures are documented yet — there is no public
> source of signatures for this build. Every native is callable by name, but arity and
> types still have to be discovered and verified. The catalog records this explicitly
> as `null` instead of guessing.

## Contents

| Path | Description |
|---|---|
| `data/vise-1.0.2.1.json` | data vendored from VISE (MIT), verbatim |
| `schema/catalog.schema.json` | JSON Schema for the catalog |
| `docs/` | static browsable site (search, namespace filter) |
| `tools/build.py` | validates the data and generates `docs/data.js` |
| `tools/validate.py` | checks invariants and provenance |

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

No signature documentation exists for these functions yet. Start with the
self-explanatory names and validate behaviour in game before relying on a call.

## Known limits

- **No signatures.** Argument count and types are unknown for all 6,829 entries.
- **Names are a community catalog**, not symbols shipped by Rockstar.
- **Build-specific.** Hashes and RVAs belong to build `1.0.2.1`; other builds need a resync.

## Provenance and license

The data comes from [VISE](https://github.com/letilav0/VISE) under the MIT license
(see `NOTICE.md`). No leaked build, proprietary dump or protection-circumvention
material was used to produce this catalog.

The code in this repository is MIT (see `LICENSE`).
