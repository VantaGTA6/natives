# Roadmap

Phases and exit criteria. A phase is finished when its exit criteria hold, not when its code exists.
Task-level detail lives in `management/TASKS.md`.

| Phase | Goal | Exit criteria | Tasks |
|---|---|---|---|
| **0 Foundation** | Any agent can resume the work from the repository alone | Management docs in place; known contradictions fixed; runtime ledger seeded; drift check tool working | T-001 |
| **1 Runtime baseline** | A known, reproducible runtime on the target VISE version | VISE target decided and installed (D-002); backup and rollback documented; Vehicle Access regression recorded; catalog matches the installed profile | T-101…T-105 |
| **2 Vehicle Access v0.15** | Vehicle access works without legacy paths | Proximity unlock confirmed in game; road-population experiment run once or retired; traffic removal off by default | T-201, T-202 |
| **3 Survival core (offline)** | Reusable state logic with no native dependency | Item registry, inventory, persistence and events with passing offline tests | T-301 |
| **4 First playable loop** | One survival loop end to end in game | Interaction point → loot container → inventory UI → use item, each step with runtime evidence | to be planned |
| **5 Expansions** | Systems built on the core | Fuel, maintenance and parts, crafting, supply drops, NPC dealer, building — each its own task with acceptance criteria | to be planned |
| Later | Server-authoritative reuse | Adapter contract for a multiplayer platform, design only, separate authorization | — |

Phases 2 and 3 can run in parallel: 2 needs the runtime, 3 never touches it.
