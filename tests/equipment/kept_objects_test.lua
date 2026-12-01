-- Kept objects (crash-220): equipment.game.keep/kept keep an object by its path and find it again, so an object the
-- game has freed (the simulator's menu after a given-up fight) is never read. A fake UE4SS: IsValid or any read of a
-- freed object counts (UE4SS's IsValid reads the object first, and that crashes the game).
local saved = { StaticFindObject = rawget(_G, "StaticFindObject") }
local world = { live = {}, freed_reads = 0, resolves = true, n = 0 }
local Fake = {}
Fake.__index = Fake
function Fake.IsValid(o) if o.freed then world.freed_reads = world.freed_reads + 1 end; return not o.freed end
function Fake.GetFullName(o) if o.freed then world.freed_reads = world.freed_reads + 1 end; return "Widget " .. o.path end
function Fake.GetAddress(o) return o.id end
local function new()
    world.n = world.n + 1
    local o = setmetatable({ id = world.n, path = "/Engine/Transient.W_" .. world.n }, Fake)
    world.live[o.path] = o
    return o
end
_G.StaticFindObject = function(path) if world.resolves then return world.live[path] end end
package.loaded["equipment.game"] = nil
local game = require("equipment.game")

local menu = new()
local ref = game.keep(menu)
assert(ref and ref.path and not ref.object, "kept by path, not as the wrapper")
assert(game.kept(ref) == menu, "found again while alive")
menu.freed, world.live[menu.path] = true, nil
assert(game.kept(ref) == nil, "gone once freed")
assert(world.freed_reads == 0, "the freed object was read " .. world.freed_reads .. " times")
-- A new object at the same path: kept answers what is there now, never the freed wrapper.
local again = new()
world.live[again.path] = nil
again.path = menu.path
world.live[menu.path] = again
assert(game.kept(ref) == again and world.freed_reads == 0, "the object now at the path")
-- Where paths don't lead back, the wrapper is kept as in 1.0.0.
world.resolves = false
local other = new()
local ref2 = game.keep(other)
assert(ref2.object == other and not ref2.path, "kept as a wrapper when its path can't be found")
assert(game.kept(ref2) == other, "the wrapper, checked as before")
assert(game.keep(nil) == nil, "nothing to keep")

for k, v in pairs(saved) do _G[k] = v end
package.loaded["equipment.game"] = nil
