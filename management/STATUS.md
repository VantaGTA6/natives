# Status

Snapshot of the project. Overwrite it when something changes; history lives in git.
Last verified: **2026-12-12** by the Manager against `main` @ `2adb4c4` plus branch
`docs/phase0-foundation` (read-only inspection, no game launched). Run
`python -I tools/runtime_check.py` to refresh the install section.

## Environment

| Component | Version | Evidence |
|---|---|---|
| Game | `1.0.2.1` (Xbox Series build, `game_scarlett_master.exe`) | `vise.log` profile match |
| Runner | larp `1.3.1` stable, commit `01a5913403c77f5f86823079791e963f92998daf` | `<LarpRoot>\BUILD.txt` |
| Script extender | VISE `0.3.2`, ABI `1.1`, installed 2026-12-09 | `bin\vise-bundle.json`, install manifest |
| VISE upstream | `0.4.0` released 2026-12-11 — **not installed** | upstream `CHANGELOG.md` |
| Native profile | installed `natives.1.0.2.1.json` is byte-identical to `data/vise-1.0.2.1.json` | sha256 `FD1DE2D9…` |
| Runtime registration | 6,819 registered; handler check verified 6,814, skipped 15 | `vise.log` |

## Roles

This file is live only in the **main worktree** (`AGENTS.md` §5). Roles are assigned by the project
owner; any model may hold one (`AGENTS.md` §5b). An expired or ended assignment reverts to the
previous holder or to "nobody".

| Role | Holder (model / tool) | Assigned by owner on | Until | Branch / worktree |
|---|---|---|---|---|
| Manager | Claude Code | 2026-12-12 | revoked or handed back | main worktree |
| Acting Manager | nobody | - | - | - |
| **Runtime owner** | nobody (install frozen until Phase 1 starts) | - | - | - |
| Runtime & Vehicles | not started | - | - | - |
| Survival Core | not started | - | - | - |
| Catalog | not started | - | - | - |

## What is deployed

| File in `<LarpRoot>\bin\scripts` | Repo source | State |
|---|---|---|
| `vehicle-access.luau` v0.14.9 | `mods/vehicle-access/vehicle-access.luau` | repo newer by comment-only privacy edits (no behaviour change) |
| `lib/vanta_console.luau` | `mods/lib/vanta_console.luau` | **drift**: install predates commit `d9923f2` |
| `.disabled/vehicle-nearby.luau`, `.disabled/vehicle-traffic-sweep.luau` | `probes/` | parked; repo newer by comment-only privacy edits |
| `.disabled/vehicle-raycast.luau` | `probes/vehicle-raycast.luau.disabled` | parked; repo copy adds an archive header |
| `super_powers.luau`, `vise_trainer.luau` | VISE showcase examples (MIT), not ours | active |

Persisted state that affects tests:

- `.data/vehicle-access.json` = `{"enabled":true}`: automatic NPC-vehicle removal starts every session.
- `.data/super_powers.json` has `god_protection: true`: player invincibility is on.

## What works (see `research/RUNTIME-LEDGER.md` for every row)

| Capability | Level |
|---|---|
| Catalog build/validation, provenance hashes | done (static tooling) |
| Unlock the vehicle being entered (one scenario) | runtime-confirmed |
| Nearby-vehicle enumeration | runtime-confirmed |
| Removal of occupied NPC vehicles (sweep) | runtime-confirmed — does not stop spawning |
| Vehicle health read/write, repair, damage | runtime-confirmed (small sample) |
| Stopping traffic from spawning | failure-reproduced with density multipliers and random cap; road-population disable not run |
| Fuel, inventory, loot, crafting, supply drops, building | not started |

## Blockers and open decisions

- Migration to VISE 0.4.0 is approved in principle (D-002); the actual upgrade waits for the
  owner's go-ahead at the time, after offline analysis and a backup (task T-101).
- No offline Luau test harness yet: the `luau` CLI is not installed (T-102, needs authorization to
  download).
