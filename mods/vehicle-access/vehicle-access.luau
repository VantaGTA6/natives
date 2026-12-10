-- Vanta Vehicle Access - phase 1 of the survival stack.
--
-- Two jobs, deliberately separated:
--   1. World density: fully signed natives, safe, runs every frame while enabled.
--   2. Vehicle access: depends on PED::GET_VEHICLE_PED_IS_USING, which has no
--      signature in any source. It is probed, never assumed, and the result is logged.
--
-- Hotkeys are keypad keys on purpose. F7/F8 are bound by the game (time of day,
-- camera) and VISE cannot swallow the key, only observe it, so a chord still
-- reaches the game. Numpad keys are free in this build.
--
-- NUMPAD7  toggle the density system
-- NUMPAD8  probe the current vehicle, unlock it, log its condition

local VERSION = "0.3.0"

local DEFAULT_DENSITY = 0.0
local DEFAULT_PED_DENSITY = 0.2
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

local hotwire_off = vise.storage.get("hotwire_off")
if type(hotwire_off) ~= "boolean" then
    hotwire_off = false
end

local enabled = vise.storage.get("enabled")
if type(enabled) ~= "boolean" then
    enabled = true
end

-- Chorded keybinds. MenuBridge gives conflict-free chords; if it is unavailable the
-- script falls back to bare keys and says so, because a silent fallback is a bug report
-- with no evidence.
local MenuBridge = nil
do
    local ok, mb = pcall(require, "menu_bridge")
    if ok and type(mb) == "table" and type(mb.bind_key) == "function" then
        MenuBridge = mb
    end
end

local function bind(key: string, mods: { [string]: boolean })
    if MenuBridge ~= nil then
        return MenuBridge.bind_key(key, mods)
    end
    return function(): boolean
        return vise.input.just_pressed(key)
    end
end

local key_toggle = bind("NUMPAD7", {})
local key_probe = bind("NUMPAD8", {})

if MenuBridge == nil then
    log("menu_bridge not found: falling back to bare NUMPAD7/NUMPAD8")
end

local status = "starting"
local draw_failed = false

local function call(name: string, sig: string, ...): (boolean, any)
    return pcall(vise.native.call, name, sig, ...)
end

local function apply_density()
    call("VEHICLE::SET_RANDOM_VEHICLE_DENSITY_MULTIPLIER_THIS_FRAME", "f32->", density)
    call("VEHICLE::SET_PARKED_VEHICLE_DENSITY_MULTIPLIER_THIS_FRAME", "f32->", density)
    call("PED::SET_PED_DENSITY_MULTIPLIER_THIS_FRAME", "f32->", ped_density)
end

local function probe_and_unlock()
    local ok_ped, ped = call("PLAYER::PLAYER_PED_ID", "->h")
    if not ok_ped then
        status = "PLAYER_PED_ID failed"
        log(status .. ": " .. tostring(ped))
        return
    end

    local ok_veh, veh = call("PED::GET_VEHICLE_PED_IS_USING", "h->h", ped)
    if not ok_veh then
        status = "handle probe rejected (h->h)"
        log("GET_VEHICLE_PED_IS_USING rejected: " .. tostring(veh))
        log("  -> the declared h->h shape is wrong; try i32->h or h,i32->h")
        return
    end
    if not vise.native.handle_valid(veh) then
        status = "no vehicle handle"
        log("GET_VEHICLE_PED_IS_USING returned no valid handle (in a car?)")
        return
    end

    local ok_lock, err = call("VEHICLE::SET_VEHICLE_DOORS_LOCKED", "h,i32->", veh, lock_value)
    local ok_hw, err2 = call("VEHICLE::SET_VEHICLE_NEEDS_TO_BE_HOTWIRED", "h,b->", veh, not hotwire_off)
    local ok_e, engine = call("VEHICLE::GET_VEHICLE_ENGINE_HEALTH", "h->f32", veh)
    local ok_b, body = call("VEHICLE::GET_VEHICLE_BODY_HEALTH", "h->f32", veh)
    local ok_p, parts = call("VEHICLE::GET_VEHICLE_NUM_OF_BROKEN_OFF_PARTS", "h->i32", veh)

    log("handle ok | lock(" .. tostring(lock_value) .. "): " .. (if ok_lock then "ok" else tostring(err)))
    log("hotwire(" .. tostring(not hotwire_off) .. "): " .. (if ok_hw then "ok" else tostring(err2)))
    if ok_e and ok_b and ok_p then
        log("condition: engine " .. tostring(engine) .. " | body " .. tostring(body) ..
            " | broken parts " .. tostring(parts))
        status = string.format("engine %.0f / body %.0f / parts %d", engine, body, parts)
    else
        status = "condition read failed"
        log(status)
    end
end

-- An on-screen line is the only way to tell "script not loaded" apart from
-- "key never reached the handler" without opening a log file.
vise.ui.on_hud(function()
    local text = string.format("vehicle-access %s | %s | density %.1f | lock %d",
        VERSION, (if enabled then "ON" else "OFF"), density, lock_value)
    local ok, err = pcall(vise.ui.draw_text, 24, 24, text, 1, 1, 1, 0.9)
    if not ok then
        -- Report once, not every frame: a silent HUD failure is worse than no HUD.
        if not draw_failed then
            draw_failed = true
            log("draw_text failed: " .. tostring(err))
        end
    end
    if status ~= "starting" and status ~= "" then
        pcall(vise.ui.draw_text, 24, 48, status, 1, 0.85, 0.3, 0.9)
    end
end)

if not vise.native.available() then
    log("native runtime unavailable, nothing to do")
    status = "native runtime unavailable"
    return
end

vise.on_tick(function(_dt: number)
    if key_toggle() then
        enabled = not enabled
        vise.storage.set("enabled", enabled)
        log("density system " .. (if enabled then "on" else "off"))
    elseif key_probe() then
        probe_and_unlock()
    end

    if enabled then
        apply_density()
    end
end)

log("ready v" .. VERSION .. ": density " .. tostring(density) .. " (NUMPAD7), vehicle probe (NUMPAD8)")
status = "loaded, press NUMPAD8 in a car"
