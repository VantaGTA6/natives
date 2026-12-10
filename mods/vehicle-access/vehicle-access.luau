-- Vanta Vehicle Access - phase 1 of the survival stack.
--
-- NUMPAD7  toggle the traffic-density system
-- NUMPAD8  probe the current vehicle, unlock it, report its condition
--
-- Feedback uses the game's own hint box (vise.gameui via game_ui). The VISE overlay
-- draw_text path renders nothing on this install, so it is not used.

local VERSION = "0.5.0"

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
    enabled = false
end

local GameUI = nil
do
    local ok, m = pcall(require, "game_ui")
    if ok and type(m) == "table" then
        GameUI = m
    end
end

-- Two feedback channels, native first. Returns false if neither works, so the log can
-- say so instead of leaving the player wondering whether anything happened.
local function notify(text: string): boolean
    if GameUI ~= nil and type(GameUI.hint) == "function" then
        local ok = pcall(GameUI.hint, "SURVIVAL", text)
        if ok then
            log("hint: " .. text)
            return true
        end
    end
    if type(vise.gameui) == "table" then
        local ok, id = pcall(vise.gameui.notice, "tip", "", text, nil, 5)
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

local function probe_and_unlock()
    local veh = current_vehicle()
    if veh == nil then
        notify("No vehicle: get inside a car, then press NUMPAD8 again.")
        return
    end

    local ok_lock = call("VEHICLE::SET_VEHICLE_DOORS_LOCKED", "h,i32->", veh, lock_value)
    local ok_hw = call("VEHICLE::SET_VEHICLE_NEEDS_TO_BE_HOTWIRED", "h,b->", veh, not hotwire_off)
    local ok_e, engine = call("VEHICLE::GET_VEHICLE_ENGINE_HEALTH", "h->f32", veh)
    local ok_b, body = call("VEHICLE::GET_VEHICLE_BODY_HEALTH", "h->f32", veh)
    local ok_p, parts = call("VEHICLE::GET_VEHICLE_NUM_OF_BROKEN_OFF_PARTS", "h->i32", veh)

    if not (ok_e and ok_b and ok_p) then
        notify("Vehicle found, but the condition read failed.")
        return
    end

    -- Health is normalised 0..1 in this build (a pristine car reads exactly 1.0), not 0..1000.
    local text = string.format("Doors unlocked (lock %d) | engine %.1f%% | body %.1f%% | broken parts %d",
        lock_value, engine * 100.0, body * 100.0, parts)
    log(string.format("vehicle ok | lock(%d): %s | hotwire: %s | engine %.1f | body %.1f | parts %d",
        lock_value, tostring(ok_lock), tostring(ok_hw), engine, body, parts))
    notify(text)
end

-- A scrapped-car state: what a vehicle looks like after a hard crash, to prove the
-- maintenance loop before any parts economy is built on top of it.
local function damage_vehicle()
    local veh = current_vehicle()
    if veh == nil then
        notify("No vehicle: get inside a car first.")
        return
    end
    call("VEHICLE::SET_VEHICLE_ENGINE_HEALTH", "h,f32->", veh, 0.25)
    call("VEHICLE::SET_VEHICLE_BODY_HEALTH", "h,f32->", veh, 0.45)
    call("VEHICLE::SET_VEHICLE_TYRE_BURST", "h,i32,b,f32->", veh, 0, true, 1.0)
    local ok, engine = call("VEHICLE::GET_VEHICLE_ENGINE_HEALTH", "h->f32", veh)
    local ok_b, body = call("VEHICLE::GET_VEHICLE_BODY_HEALTH", "h->f32", veh)
    if ok and ok_b then
        log(string.format("damaged: engine %.2f | body %.2f", engine, body))
        notify(string.format("Damaged: engine %.0f%% | body %.0f%% | one tyre burst. NUMPAD6 to repair.",
            engine * 100.0, body * 100.0))
    end
end

local function repair_vehicle()
    local veh = current_vehicle()
    if veh == nil then
        notify("No vehicle: get inside a car first.")
        return
    end
    -- Individual setters, not SET_VEHICLE_FIXED: a real repair will be per part, and this
    -- path keeps the same shape the parts system will use.
    call("VEHICLE::SET_VEHICLE_ENGINE_HEALTH", "h,f32->", veh, 1.0)
    call("VEHICLE::SET_VEHICLE_BODY_HEALTH", "h,f32->", veh, 1.0)
    local ok, engine = call("VEHICLE::GET_VEHICLE_ENGINE_HEALTH", "h->f32", veh)
    local ok_b, body = call("VEHICLE::GET_VEHICLE_BODY_HEALTH", "h->f32", veh)
    if ok and ok_b then
        log(string.format("repaired: engine %.2f | body %.2f", engine, body))
        notify(string.format("Repaired: engine %.0f%% | body %.0f%%", engine * 100.0, body * 100.0))
    end
end

if not vise.native.available() then
    log("native runtime unavailable, nothing to do")
    return
end

vise.on_tick(function(_dt: number)
    if GameUI ~= nil and type(GameUI.update) == "function" then
        pcall(GameUI.update)
    end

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
end)

log("ready v" .. VERSION .. " | density " .. tostring(density) .. " | enabled " .. tostring(enabled))
