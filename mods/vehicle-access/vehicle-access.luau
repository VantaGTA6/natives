-- Vanta Vehicle Access - phase 1 of the survival stack.
--
-- Two jobs, deliberately separated:
--   1. World density: fully signed natives, safe, runs every frame while enabled.
--   2. Vehicle access: depends on PED::GET_VEHICLE_PED_IS_USING, which has no
--      signature in any source. It is probed, never assumed, and the result is logged.
--
-- F7 toggles the density system. F8 probes the vehicle handle and unlocks the car.
-- See README.md for the test protocol.

local KEY_TOGGLE = "F7"
local KEY_UNLOCK = "F8"

-- Density of 0 removes traffic entirely. Ped density stays low but non-zero so the
-- city does not look abandoned by accident.
local DEFAULT_DENSITY = 0.0
local DEFAULT_PED_DENSITY = 0.2

-- Argument for VEHICLE::SET_VEHICLE_DOORS_LOCKED. The enum is not documented for this
-- build, so it is configurable rather than hardcoded: change "lock" if doors stay shut.
local DEFAULT_LOCK = 1

local function log(msg: string)
    vise.log("[vehicle-access] " .. msg)
end

local function read_number(key: string, fallback: number): number
    local v = vise.storage.get(key)
    return if type(v) == "number" then v else fallback
end

local density = read_number("density", DEFAULT_DENSITY)
local ped_density = read_number("ped_density", DEFAULT_PED_DENSITY)
local lock_value = read_number("lock", DEFAULT_LOCK)

-- Some builds expect the hotwire flag inverted; keep it adjustable instead of guessing twice.
local hotwire_off = vise.storage.get("hotwire_off")
if type(hotwire_off) ~= "boolean" then
    hotwire_off = false
end

local enabled = vise.storage.get("enabled")
if type(enabled) ~= "boolean" then
    enabled = true
end

local function call(name: string, sig: string, ...): (boolean, any)
    return pcall(vise.native.call, name, sig, ...)
end

local function apply_density()
    -- The multipliers are per-frame, so this has to run on every tick.
    call("VEHICLE::SET_RANDOM_VEHICLE_DENSITY_MULTIPLIER_THIS_FRAME", "f32->", density)
    call("VEHICLE::SET_PARKED_VEHICLE_DENSITY_MULTIPLIER_THIS_FRAME", "f32->", density)
    call("PED::SET_PED_DENSITY_MULTIPLIER_THIS_FRAME", "f32->", ped_density)
end

local function probe_and_unlock()
    local ok_ped, ped = call("PLAYER::PLAYER_PED_ID", "->h")
    if not ok_ped then
        log("PLAYER_PED_ID failed: " .. tostring(ped))
        return
    end

    -- The unknown: does the VI handler take (ped) and return a vehicle handle?
    local ok_veh, veh = call("PED::GET_VEHICLE_PED_IS_USING", "h->h", ped)
    if not ok_veh then
        log("GET_VEHICLE_PED_IS_USING rejected: " .. tostring(veh))
        log("  -> the declared h->h shape is wrong; try i32->h or h,i32->h")
        return
    end
    if not vise.native.handle_valid(veh) then
        log("GET_VEHICLE_PED_IS_USING returned no valid handle (not in a vehicle?)")
        return
    end
    log("vehicle handle: " .. tostring(veh))

    local ok_lock, err = call("VEHICLE::SET_VEHICLE_DOORS_LOCKED", "h,i32->", veh, lock_value)
    log("doors locked with value " .. tostring(lock_value) .. ": " .. (if ok_lock then "ok" else tostring(err)))

    local ok_hw, err2 = call("VEHICLE::SET_VEHICLE_NEEDS_TO_BE_HOTWIRED", "h,b->", veh, not hotwire_off)
    log("hotwire flag " .. tostring(not hotwire_off) .. ": " .. (if ok_hw then "ok" else tostring(err2)))

    local ok_e, engine = call("VEHICLE::GET_VEHICLE_ENGINE_HEALTH", "h->f32", veh)
    local ok_b, body = call("VEHICLE::GET_VEHICLE_BODY_HEALTH", "h->f32", veh)
    local ok_p, parts = call("VEHICLE::GET_VEHICLE_NUM_OF_BROKEN_OFF_PARTS", "h->i32", veh)
    if ok_e and ok_b and ok_p then
        log("condition: engine " .. tostring(engine) .. " | body " .. tostring(body) ..
            " | broken parts " .. tostring(parts))
    else
        log("condition read failed")
    end
end

if not vise.native.available() then
    log("native runtime unavailable, nothing to do")
    return
end

vise.on_tick(function(_dt: number)
    if vise.input.just_pressed(KEY_TOGGLE) then
        enabled = not enabled
        vise.storage.set("enabled", enabled)
        log("density system " .. (if enabled then "on" else "off"))
    elseif vise.input.just_pressed(KEY_UNLOCK) then
        probe_and_unlock()
    end

    if enabled then
        apply_density()
    end
end)

log("ready: density " .. tostring(density) .. " (F7), vehicle probe (F8)")
