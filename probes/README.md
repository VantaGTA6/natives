# Native probes

Some natives in the catalog have a name and a hash, but **nobody has confirmed how they behave**:
no signature from VISE, no `verified-*` tier from ScriptHook VI, no deep-RE evidence. Calling one
of those blind is how a mod takes the game down.

This folder turns that into a controlled experiment.

## What is here

| File | Purpose |
|---|---|
| `probe_list.json` | 110 candidate natives nobody validated, split into tiers |
| `probe.luau` | VISE script that calls one probe per keypress and records the outcome |

Tier A (21 natives) declares zero argument cells in ScriptHook VI, so the call needs no argument
setup: it is the safest way to start. Tier B (89) needs a hand-written argument layout and is
deliberately **not** in the script yet.

## Why one call per run

A wrong native usually raises a catchable error, but a badly typed argument can take the whole
game down. So the script writes the native it is about to call to disk **before** the call, and
removes the record afterwards:

```
call starts  -> storage["inflight"] = { name, hash, sig }
call returns -> remove("inflight"), store the result
game dies    -> "inflight" is still there on the next launch
```

On the next launch the script finds the leftover record and marks that native as `crashed`. A
hard crash becomes a data point instead of an unexplained freeze.

## Running it

1. Copy `probe.luau` into the VISE `scripts/` folder.
2. Load a save in story mode and wait for the world to settle.
3. Press **F7** once. Watch what happens to the game.
4. Press **F7** again for the next native, or **F8** to dump everything collected so far.

Results land in `<scripts_dir>/.data/probe.json`. Progress survives hot reload.

## Reading the results

| Status | Meaning |
|---|---|
| `ok` | The call returned with the declared signature |
| `error` | VISE rejected the call: signature mismatch, unresolved native or fault containment |
| `crashed` | The game died during the call |

Both `error` and `crashed` are useful: they tell us the declared signature is wrong. The next step
is to narrow the arity by trying a neighbouring shape (`->`, `->i32`, `i32->`, `h->`) and seeing
which one stops erroring.

## Where this leads: a zombie mod that validates as it plays

The GTA V zombie mods (Zombie Apocalypse, Simple Zombies) are a good template because they lean
on exactly the systems we know least about in VI: ped relationships, combat behaviour, task
scheduling, death and ragdoll handling.

The idea is a **Zombie Lab** mod where every feature is built on one unvalidated native, behind a
toggle:

| Feature | Native it validates |
|---|---|
| Hostile crowd | the `PLAYER::_*RELATIONSHIP*` family (tier A, 21 natives) |
| Horde behaviour | `PED::_SET_PED_BRAWLING_STYLE` and the `TASK::*` wander/flee group |
| Melee-only attackers | weapon and combat natives still unsigned |
| Downed, then rising again | ragdoll, health and revive natives |

If a toggle kills the game, the probe log already says which native was in flight. That is the
difference between "the mod is unstable" and "this native is misdocumented".

## Rules

- Never call a native that is already `verified-*` here. It wastes a launch and proves nothing.
- Test in story mode, offline, on a throwaway save.
- One variable per launch: if you change two natives and the game dies, you learned nothing.
- Add what you find to `probe_list.json` so the next person starts further ahead.
