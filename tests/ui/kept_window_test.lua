-- Kept objects (crash-220): ui_menu keeps the game's choice window between ticks; ui_window finds it again by its path
-- before reading it, so a window the game closed and freed is "closed", never read. A fake UE4SS: IsValid or any read
-- of a freed object counts (UE4SS's IsValid reads the object first, and that crashes the game).
local saved = { StaticFindObject = rawget(_G, "StaticFindObject") }
local world = { live = {}, freed_reads = 0, n = 0 }
local Fake = {}
Fake.__index = Fake
function Fake.IsValid(o) if o.freed then world.freed_reads = world.freed_reads + 1 end; return not o.freed end
function Fake.GetFullName(o) if o.freed then world.freed_reads = world.freed_reads + 1 end; return "Com_Window_01_C " .. o.path end
function Fake.GetAddress(o) return o.id end
local function new(path)
    world.n = world.n + 1
    local o = setmetatable({ id = world.n, path = path or ("/Engine/Transient.Obj_" .. world.n) }, Fake)
    world.live[o.path] = o
    return o
end
local function touch(w) if w.freed then world.freed_reads = world.freed_reads + 1 end end
local menu_api = new("/Script/EndGame.Default__EndMenuAPI")
function menu_api.ShowMessageWindow() return new() end
function menu_api.IsMessageWindowClosed(_, w) touch(w); return false end
function menu_api.GetMessageWindowSelectedIndex(_, w) touch(w); return 0 end
function menu_api.HideMessageWindow(_, w) touch(w) end
local battle = new("/Script/EndGame.Default__EndBattleAPI")
function battle.GetPartyLeader() return new() end
_G.StaticFindObject = function(path) return world.live[path] end
package.loaded.ui_window = nil
local game = require("ui_window")

local w = assert(game.show("body", { "A", "B" }), "a window")
assert(game.closed(w) == false and game.selected(w) == 0, "open, row 0")
-- The game closes the window and the garbage collector frees it before the menu's next tick.
w.freed, world.live[w.path] = true, nil
assert(game.closed(w) == true, "a freed window is closed")
assert(game.selected(w) == nil, "and has no selection")
game.hide(w)
local rows = game.rows(w, "body")
assert(#rows == 0, "no rows of a freed window")
assert(world.freed_reads == 0, "the freed window was read " .. world.freed_reads .. " times")

for k, v in pairs(saved) do _G[k] = v end
package.loaded.ui_window = nil
