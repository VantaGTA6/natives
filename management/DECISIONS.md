# Decisions

Append-only. To change a decision, add a new entry that supersedes it; do not edit the old one.

## D-001 VISE Luau scripts are the mod runtime (2026-12-12)
- **Context:** the team's existing mods, libraries and tooling run as Luau on VISE, loaded by the larp runner.
- **Decision:** mods are VISE Luau scripts. Other script hosts and runners are evaluated as research only (R-001).
- **Consequences:** native availability and UI depend on the installed VISE version; every claim names that version.

## D-002 Migrate to VISE 0.4.0 with a regression check (2026-12-12)
- **Context:** 0.4.0 (2026-12-11) adds `VISE::_CREATE_PED`, `VISE::_CREATE_VEHICLE`, `ui_kit`, a 256 KiB script limit and renames natives in the profile. Everything validated so far ran on 0.3.2.
- **Decision:** approved in principle by the project owner. Sequence: offline impact analysis (T-101) → backup → upgrade only with the owner's go-ahead at that moment (T-103) → Vehicle Access regression (T-104). New development targets 0.4.0.
- **Alternatives considered:** freeze on 0.3.2; a second, parallel test install.
- **Consequences:** results recorded on 0.3.2 must be re-confirmed on 0.4.0 before being relied on.

## D-003 Ownership state is not decided by the client script (2026-12-12)
- **Context:** a client script can be edited by the player.
- **Decision:** systems that decide who owns what (inventory, money, parts) keep that logic in a layer with no native calls (`vanta_core`), so it can later move behind a server. Natives only show and apply state.
- **Consequences:** inventory is designed as our own state, not the game's native inventory, unless a later decision says otherwise. Never mix both as sources of truth.

## D-004 No code reuse from the team's zombie mod (2026-12-12)
- **Context:** the zombie mod is a separate, private project by another team member, with no licence file at the audited revision, and it already contains a zombie test bench.
- **Decision:** do not copy its code and do not build a competing zombie mod. Facts about native ABIs observed there may be re-verified independently and credited.
- **Consequences:** our population/traffic controller and the zombie mod's controller must not run together.

## D-005 Public, sanitized docs in English (2026-12-12)
- **Context:** this repository is public; part of the team context is private.
- **Decision:** management and technical docs are versioned here in English, with no private links, private repository internals, personal data or machine paths. Private notes stay outside git. Real install paths go in the git-ignored `tools/runtime.local.json`.
- **Consequences:** paths in docs are written as `<LarpRoot>` / `<GameRoot>`.

## D-006 One runtime owner at a time (2026-12-12)
- **Context:** there is a single test install; concurrent deploys make test results meaningless.
- **Decision:** exactly one agent holds the runtime-owner role (`management/STATUS.md`); deploys are recorded with commit and file hashes, preceded by a backup and followed by `tools/runtime_check.py`.
