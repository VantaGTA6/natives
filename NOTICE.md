# Attribution

## VISE

`data/vise-1.0.2.1.json` is a verbatim copy of the catalog published by the
[VISE](https://github.com/letilav0/VISE) project, distributed under the MIT license:

```
MIT License

Copyright (c) 2026 letilav0
```

The full license text is in `LICENSE-VISE.txt`.

Provenance as declared by VISE itself:

> ragetools/vi-natives (rage.tools/#/gta6/natives) + reditec/SparkIV & reditec/openrage
> + VISE 1.0.2.1 handlers.tsv RVA verification

SHA-256 of the file: `FD1DE2D9742E298B86AFF0492CAF8DBC6498168B0C29307A128148E36FB4FCEF`

## VISE signatures

`data/vise-signatures-1.0.2.1.json` transcribes the per-native signatures published in the
same VISE repository (MIT), at commit `ba663c0`:

- `docs/natives-verified-1.0.2.1.md` (inline verified catalog)
- `docs/re-shards/*-1.0.2.1.md` (per-subsystem disassembly reports)
- `site/data/natives-index.json` (`us` signature, `uc` confidence, `nt` notes)

The transcription keeps only natives that already exist in `data/vise-1.0.2.1.json`, joined
by 64-bit hash. No name, hash, RVA or signature was added, guessed or renamed by this
repository; `tools/validate.py` fails the build if a signature has no backing entry.

SHA-256 of the file: `263020B97906E733B675C6542359EBE0FB027F3B9C5BD3E1BD3EEA7D95EDA137`

## VISE deep-RE entries

`data/vise-discovered-1.0.2.1.json` condenses `docs/re-deep/discovered-unnamed-natives{,-pass2,-pass3}.json`
from the same VISE repository (MIT). All 538 hashes already exist in the catalog; the file adds
arity evidence (`arg_cells`, `abi_sig`, `confidence`) and a few proposed names. Proposed names
are **not** applied to the catalog and are shown as proposals only.

SHA-256 of the file: `21D8A8ED60749828005AD0E831FC54E1313B4008137585B55E3A2599D2762BC0`

## ScriptHook VI NativeDB

`data/xcheck-scripthook-1794606036.json` is adapted from the NativeDB published by
[ScriptHook VI](https://github.com/modpapi/scripthook-vi), specifically
`nativedb/db/1794606036/native_table_full.json`, licensed under
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/):

> GTA VI NativeDB from ScriptHook VI, licensed under CC BY 4.0.

**Changes made:** the table was reduced to the hashes present in our catalog, entries were
re-keyed by hash instead of by name, and the per-native `rva`, `params` and `received` fields
were dropped. Fields kept: `args` (argument cells), `ret`, `confidence`, and the native name
for the higher-confidence tiers. The full license text is in `LICENSE-SCRIPTHOOK-VI.txt`.

SHA-256 of the file: `E7A5073574DFEB85B26555964C3778434341F5243EE004AD0BDA0D35EC3911DB`

## ragetools/vi-natives

Four files come from [ragetools/vi-natives](https://github.com/ragetools/vi-natives) at commit
`a8b349159fd28da7a86da203204b39dc5d92173c` (main, 2026-12-07), copied byte for byte from the git
objects (their git blob ids match upstream):

| File | Upstream path | SHA-256 |
|---|---|---|
| `data/ragetools-natives-a8b3491.json` | `natives.json` on the `dist` branch, commit `e1fc1bdeb6a6`, "natives.json built from main a8b34915" | `6D0B1096932329BE2586B8D1BB05D825447DF311EB22D8E2C83C60AF2D26A9F9` |
| `data/ragetools-enums-b930-a8b3491.json` | `enums/b930.json` | `DCF7C78B2455AB3C7FADE5CFA33514F56EDC6A8428CAF7BC0601CA089B5305F5` |
| `data/ragetools-structs-b930-a8b3491.json` | `structs/b930.json` | `2A115F2F75E7B0FD64505EDE0295A8A8FF74C7BFA99E1E6E5490BC77BDF6FFD0` |
| `data/ragetools-game-events-b930-a8b3491.json` | `game-events/b930.json` | `6019EEA740BF6E50A9B442495891E4BA8481EC7C7266DFC5E27C128D881DBA64` |

All describe build `xboxsx-930` (Xbox Series `1.0.2.1`), the same build as the catalog.

**Licence state:** at that commit the repository declares no licence (no `LICENSE` file). The owner
of this repository obtained the authors' permission to reuse the data; credit goes to the
ragetools/vi-natives contributors. The `scripts/` folder (their build tooling) is not vendored.

**Third-party content inside it:** the ragetools README states that, where its list has no typed
signature of its own, parameter types are the binary typing of
[modpapi/scripthook-vi](https://github.com/modpapi/scripthook-vi)'s NativeDB, licensed under
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) (types only). See `LICENSE-SCRIPTHOOK-VI.txt`.

The data is joined to the catalog by 64-bit hash only and shown as a separate source. It never
replaces a VISE name, RVA or signature.

## Scope

This repository only **organizes and publishes** a catalog of names, hashes, RVAs and
disassembly-derived signatures. It contains no game code, assets, or
protection-circumvention tooling.
