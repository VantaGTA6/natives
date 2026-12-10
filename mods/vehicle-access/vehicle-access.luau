-- Vanta Vehicle Access - phase 1 of the survival stack.
--
-- NUMPAD7  toggle the traffic-density system
-- NUMPAD8  unlock the current vehicle and report its condition
-- NUMPAD9  damage it (engine, body, one tyre) to test the maintenance loop
-- NUMPAD6  repair it
--
-- Feedback uses the game's own hint box. The VISE overlay draw_text path renders
-- nothing on this install, so it is not used.
--
-- Measured on build 1.0.2.1: vehicle health is normalised 0..1, and a setter only
-- lands on the next tick. Reading back in the same tick returns the previous value,
-- which is why every write below is followed by a deferred read.

local VERSION = "0.10.0"

local DEFAULT_DENSITY = 0.0
local DEFAULT_PED_DENSITY = 0.2
local DEFAULT_LOCK = 1

local READ_DELAY = 0.25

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

-- true = the car must be hotwired before it starts. The mod wants the opposite: every car
-- is ready to drive. Kept configurable for anyone testing the original behaviour.
local needs_hotwire = vise.storage.get("needs_hotwire")
if type(needs_hotwire) ~= "boolean" then
    needs_hotwire = false
end

local enabled = vise.storage.get("enabled")
if type(enabled) ~= "boolean" then
    enabled = false
end

local GameUI = nil
do
    local ok, m = pcall(require, "game_ui")
    if ok and type(m) == "table" then
        GameUI = m
    end
end

-- A HUD notice, not GameUI.hint. The hint surface draws its own W/S/E/D navigation
-- footer and swallows the keyboard, which broke steering while driving. A notice
-- is a passive toast: it appears, expires, and never takes input.
local function notify(text: string): boolean
    if type(vise.gameui) == "table" then
        local ok, id = pcall(vise.gameui.notice, "tip", "", text, nil, 6)
        if ok and type(id) == "number" then
            log("notice: " .. text)
            return true
        end
    end
    log("no feedback channel: " .. text)
    return false
end

local MenuBridge = nil
do
    local ok, mb = pcall(require, "menu_bridge")
    if ok and type(mb) == "table" and type(mb.bind_key) == "function" then
        MenuBridge = mb
    end
end

local function bind(key: string)
    if MenuBridge ~= nil then
        return MenuBridge.bind_key(key, {})
    end
    return function(): boolean
        return vise.input.just_pressed(key)
    end
end

local key_toggle = bind("NUMPAD7")
local key_probe = bind("NUMPAD8")
local key_damage = bind("NUMPAD9")
local key_repair = bind("NUMPAD6")

local function call(name: string, sig: string, ...): (boolean, any)
    return pcall(vise.native.call, name, sig, ...)
end

-- Deferred work: setters land one tick later, so reads are queued instead of being
-- taken immediately and reported as stale numbers.
local clock = 0.0
local pending_at: number? = nil
local pending_fn: (() -> ())? = nil

local function defer(delay: number, fn: () -> ())
    pending_at = clock + delay
    pending_fn = fn
end

local function run_pending()
    if pending_at == nil or clock < pending_at then
        return
    end
    local fn = pending_fn
    pending_at = nil
    pending_fn = nil
    if fn ~= nil then
        fn()
    end
end

local function apply_density()
    call("VEHICLE::SET_RANDOM_VEHICLE_DENSITY_MULTIPLIER_THIS_FRAME", "f32->", density)
    call("VEHICLE::SET_PARKED_VEHICLE_DENSITY_MULTIPLIER_THIS_FRAME", "f32->", density)
    call("PED::SET_PED_DENSITY_MULTIPLIER_THIS_FRAME", "f32->", ped_density)
end

-- GET_VEHICLE_PED_IS_USING takes (ped, bool); the VISE vehicle_helpers module uses the
-- same h,b->h shape, so this is confirmed by two independent sources.
local function current_vehicle(): string?
    local ok_ped, ped = call("PLAYER::PLAYER_PED_ID", "->h")
    if not ok_ped or not vise.native.handle_valid(ped) then
        return nil
    end
    local ok_veh, veh = call("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", ped, false)
    if not ok_veh or not vise.native.handle_valid(veh) then
        return nil
    end
    local ok_ex, exists = call("ENTITY::DOES_ENTITY_EXIST", "h->b", veh)
    if not ok_ex or exists ~= true then
        return nil
    end
    return veh
end

local function report(veh: string, prefix: string, suffix: string)
    local ok_e, engine = call("VEHICLE::GET_VEHICLE_ENGINE_HEALTH", "h->f32", veh)
    local ok_b, body = call("VEHICLE::GET_VEHICLE_BODY_HEALTH", "h->f32", veh)
    local ok_p, parts = call("VEHICLE::GET_VEHICLE_NUM_OF_BROKEN_OFF_PARTS", "h->i32", veh)
    local ok_t, any_tyre = call("VEHICLE::_IS_VEHICLE_ANY_TYRE_BURST", "h->b", veh)
    if not (ok_e and ok_b and ok_p) then
        notify(prefix .. ": condition read failed.")
        return
    end
    local tyre = if ok_t and any_tyre == true then "a tyre is burst" else "tyres ok"
    log(string.format("%s | engine %.2f | body %.2f | parts %d | %s", prefix, engine, body, parts, tyre))
    notify(string.format("%s: engine %.0f%% | body %.0f%% | broken parts %d | %s%s",
        prefix, engine * 100.0, body * 100.0, parts, tyre, suffix))
end

local function probe_and_unlock()
    local veh = current_vehicle()
    if veh == nil then
        notify("No vehicle: get inside a car, then press NUMPAD8 again.")
        return
    end
    call("VEHICLE::SET_VEHICLE_DOORS_LOCKED", "h,i32->", veh, lock_value)
    call("VEHICLE::SET_VEHICLE_NEEDS_TO_BE_HOTWIRED", "h,b->", veh, needs_hotwire)
    defer(READ_DELAY, function()
        report(veh, "Unlocked", "")
    end)
end

-- A scrapped car: engine and body damaged, one tyre flat. Not low enough to catch fire,
-- because a burned wreck is not what the maintenance loop needs to demonstrate.
local function damage_vehicle()
    local veh = current_vehicle()
    if veh == nil then
        notify("No vehicle: get inside a car first.")
        return
    end
    -- Both units are normalised 0..1: passing 600 clamps to 1.0 (measured: no damage at
    -- all). But 0.6 is already fatal in this build - the engine dies, then burns. So a
    -- wounded-but-drivable car lives at 0.9, and the wreck threshold is far higher than
    -- in GTA V, where 0.6 was perfectly healthy.
    call("VEHICLE::SET_VEHICLE_ENGINE_HEALTH", "h,f32->", veh, 0.9)
    call("VEHICLE::SET_VEHICLE_BODY_HEALTH", "h,f32->", veh, 0.85)
    call("VEHICLE::SET_VEHICLE_TYRE_BURST", "h,i32,b,f32->", veh, 0, true, 1.0)
    defer(READ_DELAY, function()
        report(veh, "Damaged", " - NUMPAD6 to repair")
    end)
end

local function repair_vehicle()
    local veh = current_vehicle()
    if veh == nil then
        notify("No vehicle: get inside a car first.")
        return
    end
    -- Per-part setters rather than SET_VEHICLE_FIXED: the parts economy will repair one
    -- part at a time, and this keeps the same shape.
    call("VEHICLE::SET_VEHICLE_ENGINE_HEALTH", "h,f32->", veh, 1.0)
    call("VEHICLE::SET_VEHICLE_BODY_HEALTH", "h,f32->", veh, 1.0)
    for i = 0, 3 do
        call("VEHICLE::SET_VEHICLE_TYRE_FIXED", "h,i32->", veh, i)
    end
    -- Broken-off parts have no dedicated reset native: SET_VEHICLE_FIXED is the only
    -- path that reattaches them. Numeric health is still set per part above, so a
    -- real parts system can repair one piece without calling this.
    call("VEHICLE::SET_VEHICLE_FIXED", "h->", veh)
    defer(READ_DELAY, function()
        report(veh, "Repaired", "")
    end)
end

if not vise.native.available() then
    log("native runtime unavailable, nothing to do")
    return
end

vise.on_tick(function(dt: number)
    clock += dt

    if key_toggle() then
        enabled = not enabled
        vise.storage.set("enabled", enabled)
        if enabled then
            notify("Traffic density OFF: streets and parked cars cleared. NUMPAD7 to restore.")
        else
            notify("Traffic density normal again.")
        end
    elseif key_probe() then
        probe_and_unlock()
    elseif key_damage() then
        damage_vehicle()
    elseif key_repair() then
        repair_vehicle()
    end

    if enabled then
        apply_density()
    end

    run_pending()
end)

log("ready v" .. VERSION .. " | density " .. tostring(density) .. " | enabled " .. tostring(enabled))
