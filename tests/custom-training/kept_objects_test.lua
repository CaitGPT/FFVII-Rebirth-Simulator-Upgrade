-- Kept objects (crash-220): Custom Training's course text keeps the simulator's menu by its path and finds it again on
-- each pass, so a menu that a given-up fight tore down and freed is never read. A fake UE4SS: IsValid or any read of a
-- freed object counts (UE4SS's IsValid reads the object first, and that crashes the game).
local saved = { StaticFindObject = rawget(_G, "StaticFindObject"), FindAllOf = rawget(_G, "FindAllOf") }
local world = { live = {}, freed_reads = 0, resolves = true, n = 0 }
local Fake = {}
Fake.__index = function(o, key)
    if rawget(o, "freed") then world.freed_reads = world.freed_reads + 1 end
    return rawget(Fake, key)
end
function Fake.IsValid(o) if rawget(o, "freed") then world.freed_reads = world.freed_reads + 1 end; return not rawget(o, "freed") end
function Fake.GetFullName(o) if rawget(o, "freed") then world.freed_reads = world.freed_reads + 1 end; return "VR_Top_C " .. rawget(o, "path") end
function Fake.GetAddress(o) return rawget(o, "id") end
local function new_menu()
    world.n = world.n + 1
    local o = setmetatable({ id = world.n, path = "/Engine/Transient.VR_Top_C_" .. world.n }, Fake)
    world.live[rawget(o, "path")] = o
    return o
end
_G.StaticFindObject = function(path) if world.resolves then return world.live[path] end end
_G.FindAllOf = function() return {} end
package.loaded.ct_course_text = nil
local text = require("ct_course_text")

for _, resolves in ipairs({ true, false }) do
    world.resolves = resolves
    local menu = new_menu()
    text.remember(menu)
    assert(text.has_work(), "work while the menu reports")
    text.apply()
    if resolves then
        -- Given up: the simulator's widgets are torn down and freed before the passes run out.
        rawset(menu, "freed", true)
        world.live[rawget(menu, "path")] = nil
        text.apply()
        assert(world.freed_reads == 0, "the freed menu was read " .. world.freed_reads .. " times")
        assert(not text.has_work(), "a menu that has gone ends the work")
    else
        -- Where paths don't lead back, the wrapper is kept and checked as in 1.0.0 (the menu is still alive here).
        text.apply()
        assert(text.has_work(), "still working on a live menu kept as a wrapper")
        text.stop()
    end
end

for k, v in pairs(saved) do _G[k] = v end
package.loaded.ct_course_text = nil
