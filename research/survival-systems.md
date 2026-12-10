# Survival systems: what the catalog already supports

Measured against build `1.0.2.1` and the 6,829-native catalog in this repository.
"Callable today" means the native has a compact ABI string (the same token format
`vise.native.call` consumes), so it can be used without further reverse engineering.
"Unvalidated" means no signature from VISE, no `verified-*` tier from ScriptHook VI and no
deep-RE confirmation: it needs a probe before it can carry a system.

## Coverage

| System | Natives | Callable today | Unvalidated |
|---|---|---|---|
| Vehicle access | 5 | 5 | 0 |
| World density | 6 | 6 | 0 |
| Vehicle health | 11 | 11 | 0 |
| Vehicle parts | 3 | 3 | 0 |
| Props / building | 3 | 3 | 0 |
| Game inventory (`INVENTORY::`) | 97 | 29 | 55 |
| Item database (`ITEMDATABASE::`) | 85 | 15 | 31 |
| World pickups | 18 | 5 | 9 |
| Dealers / prices | 2 | 1 | 1 |

The whole DayZ-style vehicle loop (traffic off, every car enterable, engine and body health,
tyres, parts) is already callable. The gap is the economy around it: items, pickups and shops.

## Ready today

```lua
-- 1. clear the world (multipliers apply to the current frame, so call them on tick)
vise.native.call("VEHICLE::SET_RANDOM_VEHICLE_DENSITY_MULTIPLIER_THIS_FRAME", "f32->", 0.0)
vise.native.call("VEHICLE::SET_PARKED_VEHICLE_DENSITY_MULTIPLIER_THIS_FRAME", "f32->", 0.0)
vise.native.call("PED::SET_PED_DENSITY_MULTIPLIER_THIS_FRAME", "f32->", 0.2)

-- 2. unlock a vehicle (the lock-state argument is an integer enum: confirm its value in game)
vise.native.call("VEHICLE::SET_VEHICLE_DOORS_LOCKED", "h,i32->", veh, 1)
vise.native.call("VEHICLE::SET_VEHICLE_NEEDS_TO_BE_HOTWIRED", "h,b->", veh, false)

-- 3. condition
local engine = vise.native.call("VEHICLE::GET_VEHICLE_ENGINE_HEALTH", "h->f32", veh)
local body = vise.native.call("VEHICLE::GET_VEHICLE_BODY_HEALTH", "h->f32", veh)
local lost = vise.native.call("VEHICLE::GET_VEHICLE_NUM_OF_BROKEN_OFF_PARTS", "h->i32", veh)
vise.native.call("VEHICLE::SET_VEHICLE_ENGINE_HEALTH", "h,f32->", veh, 250.0)
vise.native.call("VEHICLE::SET_VEHICLE_TYRE_BURST", "h,i32,b,f32->", veh, 0, false, 0.0)

-- 4. repair
vise.native.call("VEHICLE::SET_VEHICLE_FIXED", "h->", veh)

-- 5. spawn the supply drop itself
local obj = vise.native.call("OBJECT::CREATE_OBJECT", "u64,v3,b,b,i32,b,i32,u64,i32->u64",
    model, x, y, z, true, true, false, 0, true, 0, 0)
```

`SET_VEHICLE_FIXED` repairs everything at once. A maintenance system that needs parts instead
should drive `SET_VEHICLE_ENGINE_HEALTH` / `SET_VEHICLE_BODY_HEALTH` / `SET_VEHICLE_TYRE_BURST`
piecewise, which is also the only way to make a repair feel gradual.

## Blocked on unknown signatures

96 natives that a survival server needs are not validated by any source
(`probes/probe_list_survival.json`). The important ones:

- **Inventory internals** (55): adding, moving and querying items. The game has a real item
  system, so this is where the inventory UI would live.
- **Item database** (31): item metadata, buyable awards, instance GUIDs.
- **Pickups** (9): placing loot in the world.
- **Dealers / prices** (1): the shop-cost path.

Only 3 of the 96 declare zero argument cells, so most need a hand-built argument layout before
they can be probed. That is the real cost of the inventory system, not the calling itself.

## Build order

1. **Vehicle access + world density.** Zero unknowns, immediately visible, and it is the
   foundation every other vehicle system assumes.
2. **Vehicle condition.** Engine/body/petrol health plus broken-off parts read-outs. Still zero
   unknowns; this is the state that the parts economy will act on.
3. **Parts as server state.** Keep the part requirement in the server (SixM), not in the client
   script: a client that decides whether you own a part is a client that can be edited.
4. **Inventory.** Decide first whether to use the game's native inventory or a server-side one.
   Mixing both is how duplication bugs are born.
5. **Supply drops and events.** Blocked until the pickup natives are probed.

## Rule of thumb

Anything that decides **who owns what** belongs on the server. The natives above are for making
the client *show* and *feel* the state; using them as the source of truth gives a game that can
be cheated with a script editor.
