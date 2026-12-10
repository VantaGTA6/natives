# Vanta Vehicle Access

Phase 1 of the survival stack: empty the streets, then make every car enterable.

| Key | Action |
|---|---|
| F7 | toggle the traffic-density system |
| F8 | probe the current vehicle, unlock it, log its condition |

## What is safe and what is not

**Density is fully signed.** All three multipliers have a compact ABI string, so they are called
without guesswork. They apply per frame, which is why they run on every tick.

**Vehicle access is not signed.** To unlock a car you need its handle, and the two obvious
natives (`PED::GET_VEHICLE_PED_IS_USING`, `PED::GET_SEAT_PED_IS_TRYING_TO_ENTER`) have no
signature in any source. This script therefore *probes* `GET_VEHICLE_PED_IS_USING` as `h->h`
instead of trusting it, and says so in the log when the shape is rejected.

## Test protocol

1. Get in a car, then press **F8**. The log should show a vehicle handle and a condition line.
2. If it logs `rejected`, the `h->h` shape is wrong. Try `i32->h` (a 32-bit index instead of a
   128-bit handle) and then `h,i32->h`. One change per run.
3. If the handle works but the door stays locked, the lock enum is different: change the
   `lock` value in `<scripts_dir>/.data/vehicle-access.json` (try 0, 2, 3, 4) and press F8 again.
4. If the door opens but the car engine dies immediately, the hotwire flag is inverted: set
   `hotwire_off` to `true` in `<scripts_dir>/.data/vehicle-access.json` and press F8 again.

## Known unknowns

- The `SET_VEHICLE_DOORS_LOCKED` enum for this build. GTA V used `1` for unlocked; that is a
  starting guess here, not a fact.
- Whether `GET_VEHICLE_PED_IS_USING` returns a 128-bit handle or a 32-bit index in VI.
- Whether the density multipliers need the cap native as well
  (`VEHICLE::_SET_PARKED_VEHICLE_DENSITY_MULTIPLIER_CAP`) to actually reach zero.

## Next once the probe passes

Unlocking every car in the world rather than the one you are touching needs enumeration:
`VEHICLE::GET_CLOSEST_VEHICLE` is signed (`v3,f32,u64,i32->h`) and can be swept around the
player. That is the step that turns "unlock my car" into "every car is accessible".
