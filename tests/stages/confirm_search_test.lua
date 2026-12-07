-- Game-thread searches around "Begin challenge?" Yes (perf, 1.0.4). Each search for the simulator's volume is a
-- FindAllOf (about 0.2 s on the game thread, as the load begins). Yes used to make two: one to recompute the picker's
-- options only to name the course, and one in course_confirmed even when the course gets the simulator's own stage.
-- Now: none for the simulator's own stage, one for a chosen stage.
local stages = require("stages.rules")
local catalogue = require("stages.data")
local session_module = require("stages.session")

local function eq(actual, expected, what)
    if actual ~= expected then
        error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
    end
end
local function S(text)
    local prefixed = ("\n" .. (text or "")):gsub("\n(%s*)([%a][%w_]*)(%s*=)", "\n%1stages_%2%3")
    return (stages.parse_settings(prefixed))
end
local defaults = S("experimental = true")
local MU = "Grasslands Battle Intel: Natural Order"
local MU_KEY = "COL30_GRASA_03_Free_vr"

local function fake()
    local g = { searches = 0, requested = {}, inside = false }
    function g.vr_volumes()
        g.searches = g.searches + 1
        return { { name = "2000-StreamingVolume_VR_Battle",
                   target = { location = { X = -200000, Y = -100000, Z = 10000 }, yaw = 0 } } }
    end
    function g.flag() return true end
    function g.progress() return 15000 end
    function g.cleared() return true end
    function g.helper_usable() return true end
    function g.text() return nil end
    function g.get_target(volume) return volume.target end
    function g.stream_request(item) g.requested[#g.requested + 1] = item; return true end
    function g.stream_release() return true end
    function g.stream_state() return nil end
    function g.fast_streaming() return true end
    return g
end
local function new(game, choices, logged)
    return session_module.new({ stages = stages, catalogue = catalogue, game = game, choices = choices,
        log = function(m) if logged then logged[#logged + 1] = m end end })
end

-- The rule itself: what needs no game state.
local course = stages.course_by_title(stages.title_index(catalogue), MU)
eq(stages.vanilla_reason(catalogue, course, defaults, {}), "simulator stage chosen", "nothing remembered")
eq(stages.vanilla_reason(catalogue, course, defaults, { [MU_KEY] = stages.VANILLA }), "simulator stage chosen",
    "the simulator's own stage picked")
eq(stages.vanilla_reason(catalogue, nil, defaults, {}), "course not recognised", "unrecognised course")
eq(stages.vanilla_reason(catalogue, course, S("enabled = false"), { [MU_KEY] = "gi_nattak" }), "disabled", "off")
eq(stages.vanilla_reason(catalogue, course, defaults, { [MU_KEY] = "no_such_stage" }), "unknown stage 'no_such_stage'",
    "an unknown stage")
eq(stages.vanilla_reason(catalogue, course, defaults, { [MU_KEY] = "gi_nattak" }), nil, "a chosen stage needs the game")
eq(stages.vanilla_reason(catalogue, course, S("experimental = true\nforce_stage = gi_nattak"), {}), nil, "a forced stage too")
-- chosen() answers as before for every vanilla case.
eq(select(2, stages.chosen(catalogue, course, nil, defaults, {})), "simulator stage chosen", "chosen: nothing remembered")
eq(select(2, stages.chosen(catalogue, course, nil, defaults, { [MU_KEY] = "no_such_stage" })),
    "unknown stage 'no_such_stage'", "chosen: an unknown stage")

-- Yes on a course with the simulator's own stage: the course is named, no search, no visit.
local game, logged = fake(), {}
local session = new(game, {}, logged)
eq(session.course_named(MU).key, MU_KEY, "Yes names the course")
local stage, why = session.course_confirmed(0, defaults)
eq(stage, nil, "the simulator's own stage")
eq(why, "simulator stage chosen", "why")
eq(game.searches, 0, "no search for the simulator's volume on Yes")
eq(session.busy(), false, "no visit")
eq(logged[#logged], "confirm\t" .. MU_KEY .. "\tvanilla\tsimulator stage chosen", "the confirm line is still logged")

-- An unrecognised course: named as nothing, logged, no search.
game, logged = fake(), {}
session = new(game, {}, logged)
eq(session.course_named("Some other mod's course"), nil, "unrecognised")
eq(select(2, session.course_confirmed(0, defaults)), "course not recognised", "unrecognised reason")
eq(game.searches, 0, "no search for an unrecognised course")

-- Yes on a course with a chosen stage: one search (course_confirmed's), and the stage streams as before.
game = fake()
session = new(game, { [MU_KEY] = "gi_nattak" })
session.course_named(MU)
stage = session.course_confirmed(0, defaults)
eq(stage and stage.id, "gi_nattak", "the chosen stage")
eq(game.searches, 1, "one search on Yes for a chosen stage")
eq(#game.requested > 0, true, "its levels asked for")
-- While a visit runs, Yes names nothing new.
eq(session.course_named("Summon Entity: Odin").key, MU_KEY, "a visit keeps its course")

-- Pressing a course still offers its stages (the picker needs the volume: one search there).
game = fake()
session = new(game, {})
local _, options = session.course_selected(MU, defaults)
eq(#options > 1, true, "the picker's options")
eq(game.searches, 1, "one search on the press")

-- The floor's search is passed to the scenery look-up in the same call (one FindAllOf fewer behind the black screen).
local saved = { FindAllOf = rawget(_G, "FindAllOf") }
local found_classes = {}
local Actor = { IsValid = function() return true end, GetFullName = function() return "x /Game/x" end }
Actor.__index = Actor
_G.FindAllOf = function(class)
    found_classes[#found_classes + 1] = class
    return { setmetatable({}, Actor) }
end
package.loaded["stages.game"] = nil
local real_game = require("stages.game")
local floor = real_game.scenery_present(catalogue.vr_stage)
eq(type(floor), "table", "the floor's list is returned")
eq(#found_classes, 1, "one search for the floor")
real_game.prepare_dressing(catalogue.vr_stage, floor)
local floor_class = catalogue.vr_stage.dressing_classes[1]
local floor_searches = 0
for _, class in ipairs(found_classes) do if class == floor_class then floor_searches = floor_searches + 1 end end
eq(floor_searches, 1, "the floor's class is not searched again")
eq(#found_classes, 2 + #catalogue.vr_stage.dressing_classes, "collision, skyline and the other dressing classes")
-- Without the list (the slow path) every class is searched, as before.
found_classes = {}
real_game.prepare_dressing(catalogue.vr_stage)
eq(#found_classes, 2 + #catalogue.vr_stage.dressing_classes, "every class without a list")
real_game.forget_visit()
for k, v in pairs(saved) do _G[k] = v end
package.loaded["stages.game"] = nil
