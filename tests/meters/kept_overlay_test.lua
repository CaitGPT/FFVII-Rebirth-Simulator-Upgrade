-- Kept objects (crash-220): the meters panel is kept by its path and found again, so a panel a level change freed is
-- never read (on 1.0.0 the next course's IsValid on the kept wrapper read the freed widget, which crashes UE4SS's own
-- IsValid on an install without the harness's fix). A fake UE4SS: any call on a freed object counts as a crash.
local saved = { StaticFindObject = rawget(_G, "StaticFindObject"), StaticConstructObject = rawget(_G, "StaticConstructObject"),
    FName = rawget(_G, "FName"), FText = rawget(_G, "FText") }
local world = { next_id = 0, live = {}, freed_reads = 0, resolves = true, created = 0 }
local Fake = {}
local function new(class, path)
    world.next_id = world.next_id + 1
    local o = setmetatable({ id = world.next_id, class = class, path = path or ("/Engine/Transient.Obj_" .. world.next_id),
        fields = { Brush = {}, Font = {} } }, Fake)
    world.live[o.path] = o
    return o
end
Fake.__index = function(o, key)
    local raw = rawget(Fake, key)
    if raw then return raw end
    if rawget(o, "freed") then world.freed_reads = world.freed_reads + 1 end
    local field = rawget(o, "fields")[key]
    if field ~= nil then return field end
    -- Any other member is a method that answers a new child object (slots, fonts, brushes...).
    return function(self, ...)
        if rawget(self, "freed") then world.freed_reads = world.freed_reads + 1 end
        if key == "IsInViewport" then return not world.viewport_cleared end
        if key == "AddChildToCanvas" then return new("CanvasPanelSlot") end
        if key == "Create" then world.created = world.created + 1; return new("UserWidget") end
        return nil
    end
end
Fake.__newindex = function(o, key, value)
    if rawget(o, "freed") then world.freed_reads = world.freed_reads + 1 end
    rawget(o, "fields")[key] = value
end
function Fake.IsValid(o)
    if rawget(o, "freed") then world.freed_reads = world.freed_reads + 1 end -- UE4SS reads the object: a crash
    return not rawget(o, "freed")
end
function Fake.GetFullName(o)
    if rawget(o, "freed") then world.freed_reads = world.freed_reads + 1 end
    return o.class .. " " .. o.path
end
function Fake.GetAddress(o) return o.id end -- the wrapper's own pointer: no read
function Fake.GetPlayerController() return new("PlayerController") end

_G.StaticFindObject = function(path)
    if path:match("^/Script/") or path:match("^/Game/") then return new("Class", path .. "#" .. world.next_id) end
    if not world.resolves then return nil end
    return world.live[path]
end
_G.StaticConstructObject = function(class) return new("Widget") end
_G.FName = function(s) return s end
_G.FText = function(s) return s end
local function level_change()
    for path, o in pairs(world.live) do
        if path:match("^/Engine/Transient") then rawset(o, "freed", true); world.live[path] = nil end
    end
end

local overlay = require("meters_overlay")
local view = { tabs = { { text = "Damage", current = true }, { text = "Tanking" }, { text = "Healing" } },
    timer = "0:01", subtitle = "Zu", unit = "Total", value = "0", stats = {}, rows = {}, hint = "F9", pad_hint = "pad" }
local settings = { x = 48, y = 48 }

-- Course 1: the panel is made once and drawn again without a new one.
assert(overlay.show(view, settings, new("Pawn")) == true, "shown")
assert(overlay.show(view, settings, new("Pawn")) == true, "shown again")
assert(world.created == 1, "one panel: " .. world.created)
overlay.hide()
-- A level change: off the screen, then freed by the garbage collector.
level_change()
world.viewport_cleared = true
-- Course 2: the old panel is not read; a new one is made.
world.viewport_cleared = false
assert(overlay.show(view, settings, new("Pawn")) == true, "shown on the next course")
assert(world.freed_reads == 0, "the freed panel was read " .. world.freed_reads .. " times")
assert(world.created == 2, "a new panel: " .. world.created)
overlay.hide()
level_change()
overlay.hide() -- hiding a panel that has gone reads nothing
assert(world.freed_reads == 0, "hide read the freed panel")

-- Where paths don't lead back (StaticFindObject finds no transient object), the wrapper is kept as in 1.0.0: still one
-- panel, not a new one every call.
world.resolves, world.created = false, 0
assert(overlay.show(view, settings, new("Pawn")) == true and overlay.show(view, settings, new("Pawn")) == true, "shown")
assert(world.created == 1, "kept as a wrapper, one panel: " .. world.created)

for k, v in pairs(saved) do _G[k] = v end
package.loaded.meters_overlay = nil
