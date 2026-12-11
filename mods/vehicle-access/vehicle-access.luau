-- Vanta Vehicle Access - phase 1 of the survival stack.
--
-- NUMPAD7  toggle the traffic-density system
-- NUMPAD8  unlock the car you are in, or the nearest one if you are on foot
-- NUMPAD9  damage that car (engine, body, one tyre) to test the maintenance loop
-- NUMPAD6  repair it
-- NUMPAD4  unlock every car on the block
-- NUMPAD5  diagnostic: player position and what vehicle lookup actually returns
--
-- Feedback is a game notice toast. The VISE overlay draw_text path renders
-- nothing on this install, so it is not used.
--
-- Measured on build 1.0.2.1: vehicle health is normalised 0..1, and a setter only
-- lands on the next tick. Reading back in the same tick returns the previous value,
-- which is why every write below is followed by a deferred read.

local VERSION = "0.12.0"

local DEFAULT_DENSITY = 0.0
local DEFAULT_PED_DENSITY = 0.2
local DEFAULT_LOCK = 1

local READ_DELAY = 0.25

-- How far away a car still counts as "the one I am standing next to". 20 m because
-- GET_CLOSEST_VEHICLE measures to the vehicle's origin, which for a long truck or a
-- trailer is metres behind the door you are standing at.
local SEARCH_RADIUS = 20.0
-- The block sweep: a grid of query points around the player, each covering
-- SWEEP_STEP metres. 3x3 points covers roughly a 90 m square for 9 native calls.
local SWEEP_RADIUS = 36.0
local SWEEP_STEP = 18.0

-- GET_CLOSEST_VEHICLE's last argument is a filter flag word. 70 means "every
-- vehicle class" in GTA V and is the value used here, but this build may read
-- it differently, so 0 ("no filter") is tried as a fallback and whichever one
-- answered is remembered.
local FLAG_CANDIDATES = { 70, 0 }

-- Optional: the shared in-game console page (F4). When it is missing the mod still works
-- and everything goes to vise.log alone.
local Console = nil
do
    local ok, m = pcall(require, "vanta_console")
    if ok and type(m) == "table" and type(m.log) == "function" then
        Console = m
    end
end

local function log(msg: string)
    if Console ~= nil then
        Console.log("[vehicle-access] " .. msg)
    else
        vise.log("[vehicle-access] " .. msg)
    end
end

local function read_number(key: string, fallback: number): number
    local v = vise.storage.get(key)
    return if type(v) == "number" then v else fallback
end

local density = read_number("density", DEFAULT_DENSITY)
local ped_density = read_number("ped_density", DEFAULT_PED_DENSITY)
local lock_value = read_number("lock", DEFAULT_LOCK)
local search_flags = read_number("search_flags", FLAG_CANDIDATES[1])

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
local key_sweep = bind("NUMPAD4")
local key_diag = bind("NUMPAD5")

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

local function player_ped(): (string?, number, number, number)
    local ok_ped, ped = call("PLAYER::PLAYER_PED_ID", "->h")
    if not ok_ped or not vise.native.handle_valid(ped) then
        return nil, 0.0, 0.0, 0.0
    end
    -- GET_ENTITY_COORDS is used by super_powers.luau on this same build with this
    -- exact shape, including the bool, so h,b->v3 is already proven here.
    local ok_pos, x, y, z = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", ped, true)
    if not ok_pos or type(x) ~= "number" or type(y) ~= "number" or type(z) ~= "number" then
        return ped, 0.0, 0.0, 0.0
    end
    return ped, x, y, z
end

local function valid_handle(h: any): boolean
    return type(h) == "string" and vise.native.handle_valid(h)
end

-- GET_VEHICLE_PED_IS_USING takes (ped, bool); the VISE vehicle_helpers module uses the
-- same h,b->h shape, so this is confirmed by two independent sources. It only answers
-- while the player is inside a car.
local function vehicle_ped_is_using(ped: string): string?
    local ok_veh, veh = call("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", ped, false)
    if not ok_veh or not valid_handle(veh) then
        return nil
    end
    local ok_ex, exists = call("ENTITY::DOES_ENTITY_EXIST", "h->b", veh)
    if not ok_ex or exists ~= true then
        return nil
    end
    return veh
end

local function closest_vehicle_at(x: number, y: number, z: number, radius: number): string?
    local flags = search_flags
    local ok, veh = call("VEHICLE::GET_CLOSEST_VEHICLE", "v3,f32,u64,i32->h", x, y, z, radius, 0, flags)
    if (not ok or not valid_handle(veh)) then
        for _, alt in FLAG_CANDIDATES do
            if alt ~= flags then
                local ok_alt, veh_alt = call(
                    "VEHICLE::GET_CLOSEST_VEHICLE", "v3,f32,u64,i32->h", x, y, z, radius, 0, alt
                )
                if ok_alt and valid_handle(veh_alt) then
                    if alt ~= search_flags then
                        search_flags = alt
                        vise.storage.set("search_flags", alt)
                        log("closest-vehicle filter flag: " .. tostring(alt) .. " answered")
                    end
                    return veh_alt
                end
            end
        end
        return nil
    end
    return veh
end

-- The car the player is in wins; otherwise the closest one on the street. This is the
-- whole point of the rewrite: being on foot is the normal case when you want a car.
local function target_vehicle(): (string?, string)
    local ped, x, y, z = player_ped()
    if ped == nil then
        return nil, "No player ped yet."
    end
    local inside = vehicle_ped_is_using(ped)
    if inside ~= nil then
        return inside, "your car"
    end
    local near = closest_vehicle_at(x, y, z, SEARCH_RADIUS)
    if near ~= nil then
        return near, "the nearest car"
    end
    return nil, string.format("No car within %.0f m.", SEARCH_RADIUS)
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

local function unlock(veh: string)
    call("VEHICLE::SET_VEHICLE_DOORS_LOCKED", "h,i32->", veh, lock_value)
    call("VEHICLE::SET_VEHICLE_NEEDS_TO_BE_HOTWIRED", "h,b->", veh, needs_hotwire)
end

-- Diagnostic surface. vise.log is not being flushed on this build, so the toast is the
-- only channel that actually reaches the player: everything the probe learns has to fit
-- in a notice.
local function shorten(v: any): string
    local t = type(v)
    if t == "nil" then
        return "nil"
    elseif t == "string" then
        if #v <= 12 then
            return "s:" .. v
        end
        return "h#" .. string.sub(v, 1, 8)
    elseif t == "number" then
        return string.format("%.6g", v)
    end
    return t
end

-- Hex, not raw: a handle is a binary string, and a null handle is sixteen zero bytes
-- that render as nothing at all. Printing the bytes is what separates "no vehicle" from
-- "the call itself failed".
local function hexhead(v: any): string
    if type(v) ~= "string" then
        return shorten(v)
    end
    local out = {}
    for i = 1, math.min(#v, 8) do
        out[#out + 1] = string.format("%02X", string.byte(v, i))
    end
    return table.concat(out, "")
end

local function probe_call(label: string, sig: string, ...): string
    local ok, a = pcall(vise.native.call, label, sig, ...)
    if not ok then
        return "ERR(" .. string.sub(tostring(a), 1, 40) .. ")"
    end
    local ok_ex, exists = call("ENTITY::DOES_ENTITY_EXIST", "h->b", a)
    local tail = if ok_ex then tostring(exists) else "?"
    return hexhead(a) .. "|ex=" .. tail
end

-- Measured 2026-12-10: a 300 m query returned a real, existing vehicle while 10 m and
-- 40 m returned a null handle, with the player standing beside a truck. So the native
-- works and something about the sphere does not. Sweeping radii and reporting the
-- returned vehicle's distance from the player says which: if the 300 m hit is the truck
-- two metres away, small radii are broken; if it is a car in the next district, the
-- search is not centred on the player at all.
local RADII = { 5.0, 10.0, 20.0, 40.0, 80.0, 150.0, 300.0 }

local function distance_to(veh: string, px: number, py: number, pz: number): number
    local ok, cx, cy, cz = call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", veh, true)
    if not ok or type(cx) ~= "number" then
        return -1.0
    end
    local dx, dy, dz = cx - px, cy - py, cz - pz
    return math.sqrt(dx * dx + dy * dy + dz * dz)
end

local function diagnose()
    local ped, px, py, pz = player_ped()
    if ped == nil then
        notify("diag: no ped")
        return
    end
    local parts = {}
    local best: string? = nil
    local best_d = 0.0
    for _, r in ipairs(RADII) do
        local ok, veh = call("VEHICLE::GET_CLOSEST_VEHICLE", "v3,f32,u64,i32->h", px, py, pz, r, 0, 70)
        local label = string.format("%.0f", r)
        if ok and valid_handle(veh) then
            local d = distance_to(veh, px, py, pz)
            parts[#parts + 1] = string.format("%s:%.0fm", label, d)
            if best == nil or (d >= 0.0 and d < best_d) then
                best = veh
                best_d = d
            end
        else
            parts[#parts + 1] = label .. ":null"
        end
    end
    notify("radius " .. table.concat(parts, " "))
    if best ~= nil then
        defer(READ_DELAY, function()
            report(best, string.format("Hit %.1f m away", best_d), "")
        end)
    end
end

local function probe_and_unlock()
    local veh, what = target_vehicle()
    if veh == nil then
        notify(what)
        return
    end
    unlock(veh)
    defer(READ_DELAY, function()
        report(veh, "Unlocked " .. what, "")
    end)
end

-- A scrapped car: engine and body damaged, one tyre flat. Not low enough to catch fire,
-- because a burned wreck is not what the maintenance loop needs to demonstrate.
local function damage_vehicle()
    local veh, what = target_vehicle()
    if veh == nil then
        notify(what)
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
        report(veh, "Damaged " .. what, " - NUMPAD6 to repair")
    end)
end

local function repair_vehicle()
    local veh, what = target_vehicle()
    if veh == nil then
        notify(what)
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
        report(veh, "Repaired " .. what, "")
    end)
end

-- Unlock every car on the block. GET_CLOSEST_VEHICLE always answers with the single
-- closest vehicle and has no "skip these handles" argument, so the sweep queries a
-- grid of points around the player and de-duplicates by handle instead.
local function sweep_block()
    local _, x, y, z = player_ped()
    if x == 0.0 and y == 0.0 and z == 0.0 then
        notify("No player position yet.")
        return
    end
    local seen: { [string]: boolean } = {}
    local count = 0
    local steps = math.floor(SWEEP_RADIUS / SWEEP_STEP)
    for ix = -steps, steps do
        for iy = -steps, steps do
            local veh = closest_vehicle_at(x + ix * SWEEP_STEP, y + iy * SWEEP_STEP, z, SWEEP_STEP + 4.0)
            if veh ~= nil then
                local key = tostring(veh)
                if not seen[key] then
                    seen[key] = true
                    unlock(veh)
                    count += 1
                end
            end
        end
    end
    if count == 0 then
        notify("No cars found on the block.")
    else
        notify(string.format("Unlocked %d car(s) around you.", count))
    end
    log(string.format("sweep: %d car(s), flags %d", count, search_flags))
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
    elseif key_sweep() then
        sweep_block()
    elseif key_diag() then
        diagnose()
    end

    if enabled then
        apply_density()
    end

    if Console ~= nil and type(Console.tick) == "function" then
        Console.tick(dt)
    end

    run_pending()
end)

log("ready v" .. VERSION .. " | density " .. tostring(density) .. " | enabled " .. tostring(enabled))
