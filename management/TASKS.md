# Tasks

The live copy of this file is the one in the **main worktree** (`AGENTS.md` §5); copies on other
branches are snapshots. Only the Manager edits it: ask for a claim (owner + branch + files +
`in-progress`) **before** editing, and touch only the authorized files. Two claimed tasks never list
the same file.
States: `todo` → `in-progress` → `review` (waiting for the Manager) → `done`; or `blocked` / `dropped`.
Handoffs: `management/handoffs/<TASK-ID>.md` on the task branch (`management/HANDOFF.md`).

## Phase 0 — Foundation

### T-001 Management structure and doc fixes
- **Owner:** Manager · **Branch:** `docs/phase0-foundation` (merged, `4fce3b2`) · **State:** done
- **Files:** `AGENTS.md`, `CLAUDE.md`, `management/**`, `docs/MOD-CONTRACT.md`, `docs/MODDING-NOTES.md`,
  `research/RUNTIME-LEDGER.md`, `research/survival-systems.md`, `probes/README.md`,
  `probes/vehicle-targeting-1.0.2.1.md`, `mods/vehicle-access/README.md`, `README.md`, `.gitignore`,
  `tools/runtime_check.py`, `tools/runtime-map.json`, `tools/runtime.local.example.json`,
  `.claude/agents/**`, `mods/vehicle-access/vehicle-access.luau`, `probes/vehicle-nearby.luau`,
  `probes/vehicle-traffic-sweep.luau` (comment-only privacy edits)
- **Acceptance:** `validate.py` ok; `runtime_check.py` reports the known console drift without
  writing anything; no private data in tracked files; a cold agent can answer "current task, runtime
  owner, how to reproduce the unlock test, next step" from these files alone.
- **Depends on:** —
- **Notes:** independent review (ChatGPT) requested six fixes, all applied; handoff in
  `management/handoffs/T-001.md`. Merged and pushed with the owner's authorization.

### T-002 CI: vendored catalog hash differs on Linux
- **Owner:** Manager · **Branch:** `fix/ci-line-endings` · **State:** review
- **Files:** `.gitattributes`, `data/vise-1.0.2.1.json` (line endings only), `management/**`
- **Acceptance:** the stored blob of every `data/*.json` matches the sha256 recorded in `NOTICE.md`;
  build, validate and the `docs/data.js` drift check pass in a clean clone without line-ending
  conversion; the GitHub `validate` workflow passes on `main`.
- **Notes:** CI had failed since at least `9b4ef45`: the catalog was stored with LF while its
  recorded hash is of the upstream CRLF file; Windows checkouts converted it back and hid the error.

## Phase 1 — Runtime baseline (VISE 0.4.0 migration)

### T-101 Offline impact analysis of VISE 0.4.0
- **Owner:** — · **Branch:** `feat/runtime-vise-040` · **State:** todo
- **Files:** `research/vise-0.4.0-impact.md` (new)
- **Acceptance:** for every VISE API, library (`menu_bridge`, `prompt_helpers`, `game_ui`, …) and
  native our scripts use, state whether 0.4.0 changes it, with a changelog/doc reference; list the
  profile renames that touch our catalog; list what 0.4.0 unlocks (`VISE::_CREATE_PED`,
  `_CREATE_VEHICLE`, `ui_kit`, 256 KiB limit) with their documented signatures; upgrade and rollback
  procedure. No game launched.
- **Depends on:** T-001

### T-102 Offline Luau toolchain
- **Owner:** — · **Branch:** `feat/luau-toolchain` · **State:** blocked (download needs owner authorization)
- **Files:** `tools/` (wrapper scripts), `docs/MODDING-NOTES.md` (one section)
- **Acceptance:** `luau-analyze` and `luau` run on `mods/**/*.luau` with a VISE type stub; the
  procedure is documented and reproducible on a clean machine.
- **Depends on:** owner approves downloading the official `luau-lang/luau` release

### T-103 Backup, drift fix and VISE upgrade (runtime)
- **Owner:** — (must be the runtime owner) · **Branch:** `feat/runtime-vise-040` · **State:** todo
- **Files:** install only, plus `management/STATUS.md` (runtime section) and the ledger
- **Acceptance:** backup of `scripts/`, `scripts/.data/`, `vise.ini`, `plugins/*.ini|*.json`
  recorded; console drift resolved; upgrade done **only after the owner's go-ahead at the time**;
  `runtime_check.py` clean afterwards; rollback tested or documented.
- **Depends on:** T-101

### T-104 Vehicle Access regression on the new VISE
- **Owner:** — (runtime owner) · **Branch:** `feat/runtime-vise-040` · **State:** todo
- **Files:** `research/RUNTIME-LEDGER.md`, `mods/vehicle-access/README.md`
- **Acceptance:** keys 2, 4, 6, 7, 8, 9 and the console page exercised one by one, with godmode and
  automatic removal state recorded; a log excerpt per check in the ledger; any regression gets its
  own task.
- **Depends on:** T-103

### T-105 Catalog resync with the 0.4.0 native profile
- **Owner:** — · **Branch:** `feat/catalog-resync-040` · **State:** todo
- **Files:** `data/**`, `tools/build.py`, `tools/validate.py`, `docs/data.js`, `NOTICE.md`, `README.md`
- **Acceptance:** catalog matches the 0.4.0 profile with provenance hashes updated; renamed natives
  documented; `validate.py` and CI pass.
- **Depends on:** T-101 (can run before the in-game upgrade)

## Phase 2 — Vehicle Access v0.15

### T-201 Proximity unlock and legacy cleanup
- **Owner:** — · **Branch:** `feat/vehicle-access-015` · **State:** todo
- **Files:** `mods/vehicle-access/**`
- **Acceptance:** unlock the nearest vehicle on foot using `GET_PED_NEARBY_VEHICLES` (already
  runtime-confirmed); remove the `GET_CLOSEST_VEHICLE` search path and the unused NUMPAD5/NUMPAD8
  bindings; automatic traffic removal OFF by default; runtime evidence per scenario.
- **Depends on:** T-104

### T-202 Road-population disable: one controlled run or retire
- **Owner:** — (runtime owner) · **Branch:** `exp/road-population` · **State:** todo
- **Files:** `mods/vehicle-access/**`, `probes/vehicle-targeting-1.0.2.1.md`, ledger
- **Acceptance:** a single recorded run of key 1 (spawn observed over a fixed time window, then
  restoration), or a decision to retire the experiment, written in DECISIONS.
- **Depends on:** T-104

### T-203 Probe script hygiene
- **Owner:** — · **Branch:** `fix/probe-keys` · **State:** todo
- **Files:** `probes/probe.luau`, `probes/README.md`
- **Acceptance:** run/report keys moved off F7/F8 to free keys from the key map; the script refuses
  to probe a native that already has a ledger row; one dry run (load + report, no probe) recorded.
- **Depends on:** T-104

### T-204 Public-repo hygiene in code comments
- **Owner:** Manager · **Branch:** `docs/phase0-foundation` · **State:** done (folded into T-001)
- **Files:** `mods/vehicle-access/vehicle-access.luau`
- **Acceptance:** comments credit the zombie mod's author without pointing to private revision
  internals (D-005); no behaviour change.
- **Depends on:** —

## Phase 3 — Survival core (offline)

### T-301 `vanta_core` data layer
- **Owner:** — · **Branch:** `feat/survival-core` · **State:** todo
- **Files:** `mods/lib/vanta_core/**`, `tests/**`
- **Acceptance:** data-driven item registry, inventory (stacks, weight, limits), persistence behind
  an interface that wraps `vise.storage`, event bus and config; **no native calls**; offline tests
  pass; API documented in a README. Design reviewed by the Manager before coding.
- **Depends on:** T-101 (target VISE), T-102 (tests)

## Research

### R-001 Evaluate alternative runners (MiniXS, port tracker)
- **Owner:** — · **State:** todo · **Files:** `research/runners.md` (new)
- **Acceptance:** one paragraph per project: what it is, VISE/Luau compatibility, licence, verdict.
  Prior verdicts: VODKA rejected (no `vise_core`/Luau), Veyra-NRVideo rejected (unrelated).
