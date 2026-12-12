# AGENTS.md — instructions for any AI agent working on this repository

This file is the permanent, tool-agnostic contract for every agent (Claude, ChatGPT/Codex, DeepSeek
or a human contributor). Current state lives in `management/STATUS.md`; work items in
`management/TASKS.md`. Do not copy state into this file. Claude Code agents also read
`CLAUDE.md` (sessions, subagents, shell specifics); other agents can ignore it.

## 1. What this repository is

Vanta Natives: a GTA VI native catalog for build `1.0.2.1` **and** the workspace where the Vanta team
researches, builds and validates original, modular mods that run as Luau scripts on the VISE script
extender (loaded by the larp runner).

Goal: functional, verifiable survival/sandbox systems (vehicles, population and traffic, fuel,
maintenance and parts, inventory, loot, crafting, supply drops, building, world interaction, menus)
designed so the state logic can later be reused by a server-authoritative platform.

A prototype is not a finished system. A native that returned without error has not been shown to
work.

## 2. Start here, in this order

1. `management/STATUS.md` — versions, roles, who owns the runtime, what works and at which
   evidence level. Read the live copy in the main worktree (§5).
2. `management/TASKS.md` — pick or continue a task; never start unclaimed work (live copy, §5).
3. `management/handoffs/` on the branches of tasks in progress — their last handoff; and
   `management/HANDOFF.md` for how to hand off or take over a role.
4. `management/DECISIONS.md` — decisions you must not silently reverse.
5. `docs/MODDING-NOTES.md` — how the stack works and the rules learned the hard way.
6. `research/RUNTIME-LEDGER.md` — every native/behaviour already tested in game. **Read it before
   proposing an experiment**; do not repeat a failed hypothesis without a new reason.
7. The README of the mod or the experiment log you are about to touch.

## 3. Map of knowledge

| Need | File |
|---|---|
| Stack, paths, debugging, hard rules | `docs/MODDING-NOTES.md` |
| Minimum contract for a mod | `docs/MOD-CONTRACT.md` |
| Runtime evidence, one row per tested behaviour | `research/RUNTIME-LEDGER.md` |
| Survival coverage and build order | `research/survival-systems.md` |
| Vehicle targeting experiment log | `probes/vehicle-targeting-1.0.2.1.md` |
| Probe protocol (crash attribution) | `probes/README.md` |
| Vehicle Access mod | `mods/vehicle-access/README.md` |
| Catalog format and provenance | `README.md`, `NOTICE.md`, `schema/catalog.schema.json` |
| Phases and milestones | `management/ROADMAP.md` |

The team also keeps a private knowledge base outside this repository. It is not required to work
here; if you need something from it, ask the Manager.

## 4. Integrity rules (non-negotiable)

- **Never invent** natives, hashes, RVAs, signatures, parameters, enums, units, model names, test
  results, coverage numbers or completion percentages. Unknown stays unknown.
- A native that is not in the installed native profile does not exist for us. Check the installed
  VISE version: upstream docs can describe natives the installed binary does not have.
- Label every claim with its evidence level:

| Level | Meaning |
|---|---|
| `catalogued` | a name/hash in the catalog, nothing more |
| `static` | signature or behaviour inferred from disassembly/docs |
| `hypothesis` | an experiment is designed but has not run |
| `runtime-confirmed` | observed in game, with a log excerpt; scope = the tested scenario only |
| `failure-reproduced` | a failure or crash observed and recorded |
| `done` | meets the acceptance criteria of its task, including regression checks |

- A documented signature does not guarantee correct behaviour or the absence of crashes.
- Compiling, loading or logging is not validation.
- Preserve provenance and licences. No leaked builds, proprietary dumps, credentials or
  protection-circumvention material. Do not copy code from projects without a compatible licence;
  GPL code cannot be pasted into this MIT repository. Code from private team repositories is not
  reused here unless its owner licenses it.
- This repository is **public**. Never commit private links (chat servers, private repositories'
  internals), personal data, saves or machine-specific paths. Write `<LarpRoot>` and `<GameRoot>`;
  real paths go in the git-ignored `tools/runtime.local.json`.

## 5. Coordination: one live copy

Git worktrees do not see each other's uncommitted files, and a branch's copy of `management/` is a
snapshot that may be stale. Therefore:

- The **live coordination files** are `management/STATUS.md` (roles, runtime owner) and
  `management/TASKS.md` (claims, file ownership) **in the working tree of the main worktree** — the
  first entry of `git worktree list`. Whatever branch that checkout has, its working copy wins.
- Only the Manager (or the acting Manager, §5b) edits them. Everyone else **reads** them from the
  main worktree before starting and before any runtime action, and asks the Manager for a claim,
  a scope change or a release.
- Feature branches never edit `STATUS.md`, `TASKS.md`, `ROADMAP.md` or `DECISIONS.md`. Their
  handoff goes in a new file `management/handoffs/<TASK-ID>.md` **on the task branch**, so it travels
  with the work; the Manager reads it from the branch and moves the task state.
- A claim exists only once it is written in the live `TASKS.md`. Two claimed tasks never list the
  same file. The live `STATUS.md` row "Runtime owner" is the only lock on the game install.
- The Manager commits coordination updates to `main` when the project owner authorizes; until then
  the live working copy is still the reference.

## 5b. Roles across models

Any model with repository access (Claude, ChatGPT, DeepSeek, …) may take a task, the runtime-owner
role, or temporarily the Manager role — **only when the project owner assigns it**, for example
when Claude is unavailable because of a usage limit. The assignment is recorded in the live
`STATUS.md` (holder, scope, date, until when). The takeover and handback checklists are in
`management/HANDOFF.md`. An acting Manager follows this file exactly: it integrates only what the
owner authorizes, and does not rewrite `AGENTS.md` or past decisions.

## 6. Workflow

1. **Claim.** Ask the Manager to record you as owner, with branch and files, in the live
   `management/TASKS.md` (§5) before editing anything. If no task covers the work, ask for one.
2. **Branch.** Work on `feat/…`, `fix/…`, `docs/…` or `exp/…` (experiments), never directly on
   `main`. Parallel work uses separate git worktrees. Touch only the files the task authorizes.
3. **Inspect first.** Record the starting state (versions, files, relevant ledger rows) and the
   acceptance criteria before changing code.
4. **Validate.** Run the checks in section 7. Runtime experiments follow section 6.
5. **Record.** Update the ledger, the mod README or experiment log, and the task entry.
6. **Hand off.** Write `management/handoffs/<TASK-ID>.md` on your branch per `management/HANDOFF.md`,
   even if the work is incomplete.
7. **Integrate.** Only the Manager merges into `main`. Nobody pushes or publishes without explicit
   authorization from the project owner. Never force-push, never discard someone else's changes.

## 7. The runtime (the game install)

- There is **one** test install. Exactly one agent at a time is the **runtime owner**
  (live `management/STATUS.md` in the main worktree, §5). Only the owner copies scripts into
  `<LarpRoot>\bin\scripts`, edits `vise.ini` or `.data/`, or runs experiments.
- Before deploying: back up `scripts/`, `scripts/.data/` and `vise.ini`. Deploy from a committed
  revision and record the commit and the sha256 of each deployed file.
- `python -I tools/runtime_check.py` compares the repository with the install (read-only) and
  prints the runtime owner from the live `STATUS.md`. Run it before and after every deploy.
- The install path is private. It lives only in `tools/runtime.local.json` of the **main worktree**
  (git-ignored, one key: `larp_root`); linked worktrees find it there automatically. Override with
  `--config PATH` or the `VANTA_RUNTIME_CONFIG` environment variable. What is compared is versioned
  in `tools/runtime-map.json`.
- One variable per launch. Offline story mode, disposable save. Use the in-flight protocol of
  `probes/probe.luau` for natives that may crash the game.
- `vise.log` is overwritten at every game launch: capture it right after each test session and
  paste the relevant excerpt into the ledger or the experiment log.
- Disable state that contaminates a test (godmode, automatic traffic removal) or record that it was
  active.
- Do not re-run an experiment marked `failure-reproduced` or HOLD without a documented new cause.

## 8. Commands

```
python -I tools/validate.py        # catalog invariants and provenance (read-only)
python -I tools/build.py           # regenerate docs/data.js (writes; catalog tasks only)
python -I tools/runtime_check.py   # repo vs install drift and versions (read-only)
```

Write Luau files as UTF-8 **without BOM**. In PowerShell the repository path contains `[Projetos]`:
use `-LiteralPath`, otherwise brackets are treated as wildcards.

## 9. Ownership

| Area | Owner role |
|---|---|
| `AGENTS.md`, `CLAUDE.md`, `management/**`, `docs/MODDING-NOTES.md`, `docs/MOD-CONTRACT.md` | Manager |
| Install, `mods/vehicle-access/**`, `probes/**`, ledger rows | Runtime & Vehicles |
| `mods/lib/vanta_core/**`, `tests/**` (offline, never touches the install) | Survival Core |
| `data/**`, `tools/build.py`, `docs/data.js`, `docs/*.js`/`*.html`/`*.css`, `NOTICE.md` | Catalog |

Who currently holds each role is in the live `management/STATUS.md` (§5).
