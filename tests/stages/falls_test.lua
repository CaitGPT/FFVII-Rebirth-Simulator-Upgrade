-- The safety net under a streamed stage: rules.rescue, and that the session asks for it only on a streamed stage.
local rules = require("stages.rules")
local function eq(a, b, what) if a ~= b then error(what .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2) end end
local function at(x, y, z) return { x = x, y = y, z = z } end

local k = {}
eq(rules.rescue(k, at(100, 200, 0), 1, true, 0), nil, "standing")
eq(rules.rescue(k, at(150, 200, 400), 3, true, 1), nil, "in the air")
eq(rules.rescue(k, at(150, 200, -100), 3, true, 2), nil, "just under the floor")
eq(rules.rescue(k, at(150, 200, -400), 3, true, 2), nil, "one look is not enough")
local spot = rules.rescue(k, at(150, 200, -700), 3, true, 3)
eq(spot.x .. "," .. spot.y .. "," .. spot.z, "100,200,30", "back where it last stood")
-- Straight through again: the centre.
rules.rescue(k, at(100, 200, -400), 3, true, 4)
spot = rules.rescue(k, at(100, 200, -700), 3, true, 4)
eq(spot.x .. "," .. spot.y .. "," .. spot.z, "0,0,100", "the centre the second time")
-- Landed at the bottom of the pit: the party is fetched, a digging enemy is not.
k = {}
rules.rescue(k, at(0, 600, -1480), 1, true, 0)
assert(rules.rescue(k, at(0, 600, -1480), 1, true, 0), "party fetched from the bottom")
k = {}
for i = 1, 5 do eq(rules.rescue(k, at(0, 600, -500), 5, false, i), nil, "an enemy under the floor that is not falling") end
rules.rescue(k, at(0, 600, -500), 3, false, 6)
assert(rules.rescue(k, at(0, 600, -900), 3, false, 6), "a falling enemy is put back")

-- A prop that is part of the floor is also shown, and game.lua makes it solid when it shows the stage and again later.
local solid = 0
for _, stage in ipairs(require("stages.data").stages) do
    for _, name in ipairs(stage.solid_classes or {}) do
        solid = solid + 1
        local shown = false
        for _, class in ipairs(stage.show_classes or {}) do shown = shown or class == name end
        assert(shown, stage.id .. ": " .. name .. " is solid but never shown")
    end
end
assert(solid >= 1, "the Shinra Manor's floor door is solid")
