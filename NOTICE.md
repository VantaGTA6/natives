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

## Scope

This repository only **organizes and publishes** a catalog of names, hashes, RVAs and
disassembly-derived signatures. It contains no game code, assets, or
protection-circumvention tooling.
