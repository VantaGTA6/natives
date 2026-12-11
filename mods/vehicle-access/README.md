# Vanta Vehicle Access

Phase 1 of the survival stack: empty the streets, then make every car enterable and serviceable.

| Key | Action |
|---|---|
| NUMPAD7 | toggle the traffic-density system (streets and parked cars) |
| NUMPAD8 | unlock the car you are in, or the nearest one if you are on foot, and report its condition |
| NUMPAD9 | damage that car on purpose: engine, body, one burst tyre |
| NUMPAD6 | repair it |
| NUMPAD4 | unlock every car on the block |

The target is resolved the same way for every key: the car the player is sitting in wins,
otherwise `VEHICLE::GET_CLOSEST_VEHICLE` answers for a 10 m radius around the player. Being on
foot is the normal case for wanting a car, so requiring the player to already be inside one was
a pointless restriction.

Feedback is a `vise.gameui.notice` toast. The VISE overlay `draw_text` path renders nothing on
this install, and `GameUI.hint` draws its own W/S/E/D navigation footer that captures the
keyboard, which broke steering mid-drive. A notice is passive: it appears, expires, never takes
input.

Bare function keys (F7/F8) were the first binding and were abandoned: `vise.input` only observes
keys, it cannot swallow them, so every press also reached the game (F8 moved the clock from
08:43 to 10:49). `MenuBridge.bind_key` chords do not block it either. Numpad keys are used
because nothing in the game listens to them.

## What is signed, what is measured

**Density is signed.** All three multipliers have a compact ABI string and apply per frame, so
they are called on every tick:

```lua
VEHICLE::SET_RANDOM_VEHICLE_DENSITY_MULTIPLIER_THIS_FRAME  f32->
VEHICLE::SET_PARKED_VEHICLE_DENSITY_MULTIPLIER_THIS_FRAME  f32->
PED::SET_PED_DENSITY_MULTIPLIER_THIS_FRAME                 f32->
```

**Vehicle access** needs a handle. `PED::GET_VEHICLE_PED_IS_USING` has no signature in any
source, so it was verified in game: `h,b->h` (ped, at-get-in, out handle) is correct, confirmed
independently by the `vehicle_helpers` module shipped with VISE. It only returns a valid handle
while the player is actually inside the car.

**Health is 0..1 on this build, in both directions.** This cost two wrong runs:

- `SET_VEHICLE_ENGINE_HEALTH(h, 600)` clamps to `1.0`: the car is pristine, not wounded.
- `SET_VEHICLE_ENGINE_HEALTH(h, 0.6)` is already fatal: the engine dies, then catches fire.
  GTA V's 0..1000 scale does not apply here, and 60% is past the wreck threshold.
- A wounded-but-drivable car lives at **0.9 engine / 0.85 body**.

**Setters land one tick late.** Reading back in the same tick returns the previous value, so
every write is followed by a deferred read (`READ_DELAY = 0.25`) before anything is reported.
Without it the toast announced 100% after writing 25%.

**Broken-off parts have no reset native.** `SET_VEHICLE_FIXED` is the only path that reattaches
them; the per-part numeric setters do not. A parts system that repairs one piece at a time
therefore cannot use `SET_VEHICLE_FIXED` without also resetting everything else.

**Hotwire is inverted from the name.** `SET_VEHICLE_NEEDS_TO_BE_HOTWIRED(h, true)` makes the car
require a hotwire, and in doing so it disables the throttle until the minigame is done: the car
starts and then does not move. Pass `false` for "get in and drive".

## Test protocol

1. Get in a car and press **NUMPAD8**. A toast reports engine %, body %, broken parts and tyre
   state; the same line goes to `vise.log`.
2. Press **NUMPAD9**. Engine drops to 0.9, body to 0.85, front tyre bursts. The car should still
   drive: 0.9 is above the fire threshold.
3. Press **NUMPAD6**. Everything returns to 100%, the tyre is refitted and broken parts are
   reattached.
4. **NUMPAD7** clears traffic; press again to restore it. The state persists across sessions in
   `scripts/.data/vehicle-access.json`.

## Known unknowns

- The `SET_VEHICLE_DOORS_LOCKED` enum for this build. `1` is used (GTA V's "unlocked") and the
  door does open, but the other values were never swept.
- Which tyre index `SET_VEHICLE_TYRE_BURST` maps to which corner. `0` bursts a tyre; the corner
  is unverified.
- Whether the density multipliers also need `VEHICLE::_SET_PARKED_VEHICLE_DENSITY_MULTIPLIER_CAP`
  to reach exactly zero, or whether the multiplier alone is enough.
- `GET_CLOSEST_VEHICLE`'s last argument is a filter flag word. `70` ("all vehicle classes" in
  GTA V) is tried first and `0` is tried as a fallback; whichever one answers is stored in
  `search_flags` so the probe is paid once. Neither value is confirmed by a signature.

## Watching it happen

`vise.log` is written but buffered, so it looks frozen until enough lines accumulate. Two
better channels:

- **In game:** press **F4** and open **Vanta Console**. Lines from `vanta_console.luau` are
  pushed there every half second, and `-- clear --` empties it.
- **From a shell:** `Get-Content <Larp>\bin\vise.log -Wait -Tail 20`.

Note that `scripts\reminder.luau` (a bundled example) logs a line per second and drowns
everything else. It belongs in `scripts\.disabled\`.

## Density turns off its own targets

`GET_CLOSEST_VEHICLE` searches the ambient vehicle pool. With the density system on (the
default) that pool is empty, so the only vehicle a player could unlock is a mission or
scripted one - which this native does not return. Measured with the player standing at a
mission truck: 5/10/20/40 m returned a null handle, 80 m and above returned an ordinary car
64.8 m away. The native was right every time; the streets were empty.

## Block sweep

`VEHICLE::GET_CLOSEST_VEHICLE` (`v3,f32,u64,i32->h`) has no "skip this handle" argument: it always
returns the single closest vehicle, so asking it repeatedly from the same point returns the same
car forever. The sweep therefore queries a grid of points around the player (3x3 at 18 m spacing,
each with a 22 m radius) and de-duplicates by handle. Nine calls cover roughly a 90 m square.

The next gap is not unlocking, it is **knowing what you unlocked**: there is no cheap
`get model name` path in the catalog, so the toast counts cars instead of naming them. Vehicle
condition per car - and therefore a real parts economy - needs the handle *and* the model, which
is the next thing to sign.
