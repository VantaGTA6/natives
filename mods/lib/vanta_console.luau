-- Vanta Console - an in-game log page inside vise-menu (F4).
--
-- Copy to <Larp>\bin\scripts\lib\vanta_console.luau, then from any mod:
--
--   local Console = require("vanta_console")
--   Console.log("something happened")
--   -- from the mod's tick handler:
--   Console.tick(dt)
--
-- Every line is mirrored to vise.log as well, so a line is never lost when the menu is
-- closed. The page is rebuilt only when the text changes, at most every SYNC_INTERVAL
-- seconds: the menu is redrawn from a JSON file, and rewriting it every tick would be a
-- disk write at 60 Hz for no benefit.
--
-- Keep one owner per install. Two scripts each creating a bridge would both write the
-- menu JSON and the last one would win.

local SYNC_INTERVAL = 0.5
local MAX_LINES = 12
local MAX_CHARS = 78
local PLACEHOLDER = "·"

local MenuBridge = nil
do
    local ok, m = pcall(require, "menu_bridge")
    if ok and type(m) == "table" and type(m.new) == "function" then
        MenuBridge = m
    end
end

local Console = {}

local buffer: { string } = {}
local bridge = nil
local page = nil
local accumulated = 0.0
local dirty = true
local ready = false

local function trim(text: string): string
    local cut = string.sub(text, 1, MAX_CHARS)
    return (string.gsub(cut, "[\r\n\t]", " "))
end

function Console.clear()
    table.clear(buffer)
    dirty = true
end

function Console.log(text: string)
    local line = trim(tostring(text))
    table.insert(buffer, line)
    while #buffer > MAX_LINES do
        table.remove(buffer, 1)
    end
    dirty = true
    -- The file log stays the source of truth: the menu page is a view of it, not a
    -- replacement, and it survives closing the menu.
    pcall(vise.log, "[console] " .. line)
end

local function ensure_page()
    if ready or MenuBridge == nil then
        return
    end
    ready = true
    local ok, err = pcall(function()
        bridge = MenuBridge.new()
        page = bridge:add_menu("vanta_console", "Vanta Console", "Live output from the Vanta mods")
        for i = 1, MAX_LINES do
            page:add_action(string.format("l%02d", i), PLACEHOLDER, "")
        end
        page:add_action("clear", "-- clear --", "Empty the console", function()
            Console.clear()
        end)
    end)
    if not ok then
        bridge = nil
        page = nil
    end
end

function Console.available(): boolean
    return page ~= nil and vise ~= nil and type(vise.menu) == "table"
end

function Console.tick(dt: number)
    ensure_page()
    if bridge == nil or page == nil then
        return
    end
    -- Actions arrive as commands; polling has to happen every tick or the buttons feel
    -- dead, while the text only needs to be pushed when it changed.
    pcall(bridge.poll, bridge)
    accumulated += dt
    if not dirty or accumulated < SYNC_INTERVAL then
        return
    end
    accumulated = 0.0
    for i = 1, MAX_LINES do
        local text = buffer[i]
        if text == nil or text == "" then
            text = PLACEHOLDER
        end
        page:set_label(string.format("l%02d", i), text)
    end
    pcall(bridge.sync, bridge, false)
    dirty = false
end

return Console
