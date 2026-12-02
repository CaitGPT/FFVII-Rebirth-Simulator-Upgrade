-- The stage key offers stages on the simulator's course list only, never from within a course (owner, 2026-11-29).
-- In Simulator Upgrade 1.0.0 F7, Custom Training's settings key, also opened "Choose a stage" over the fight: the key
-- handler offered the picker whenever a course title had been seen.
local stages = require("stages.rules")

local function eq(actual, expected, what)
    if actual ~= expected then
        error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
    end
end

local select_mode = stages.parse_settings("stages_picker = select\n")
local key_mode = stages.parse_settings("stages_picker = key\n")
local off = stages.parse_settings("stages_picker = off\n")

local state = stages.new_menu_state()
local ok, why = stages.key_allowed(state, nil, key_mode)
eq(ok, false, "before the simulator's menu was seen"); eq(why, "not on the course list", "why, at boot")

-- On the course list: the key offers the highlighted course's stages, in both picker modes.
stages.menu_event(state, "list")
eq(stages.key_allowed(state, { in_battle = false }, key_mode), true, "on the course list, key mode")
eq(stages.key_allowed(state, { in_battle = false }, select_mode), true, "on the course list, select mode")
ok, why = stages.key_allowed(state, { in_battle = false }, off)
eq(ok, false, "picker off"); eq(why, "picker off", "why, off")

-- A course row pressed: the team screen follows, and the key offers nothing there or on the summon level and
-- "Begin challenge?" screens (owner, 2026-12-01). Back on the list, it works again.
local team = stages.new_menu_state()
stages.menu_event(team, "list")
stages.menu_event(team, "chosen")
ok, why = stages.key_allowed(team, { in_battle = false }, key_mode)
eq(ok, false, "team screen"); eq(why, "not on the course list", "why, team screen")
stages.menu_event(team, "team")
eq(select(1, stages.key_allowed(team, { in_battle = false }, key_mode)), false, "team screen, a teammate picked")
stages.menu_event(team, "list")
eq(stages.key_allowed(team, { in_battle = false }, key_mode), true, "back on the course list")

-- "Begin challenge?" Yes: the course runs. F7 now opens Custom Training's settings, and no stage is offered.
stages.menu_event(state, "confirmed")
ok, why = stages.key_allowed(state, nil, select_mode)
eq(ok, false, "within a course"); eq(why, "a course is running", "why, within a course")
ok, why = stages.key_allowed(state, { in_battle = true }, key_mode)
eq(ok, false, "in the fight")

-- A give-up, or the course's end, shows the course list again: the key works there again.
stages.menu_event(state, "list")
eq(stages.key_allowed(state, { in_battle = false }, key_mode), true, "back on the course list after a give-up")

-- Back on the list after a course: the key offers the course just played, even while the menu still shows an earlier
-- course's title (the list is still loading), until the player moves the highlight.
local played = stages.new_menu_state()
stages.menu_event(played, "list")
eq(stages.key_course(played, "Barret"), "Barret", "no course played yet: the course shown")
stages.menu_event(played, "confirmed", "Custom Training")
stages.menu_event(played, "list")
eq(stages.key_course(played, "Titan"), "Custom Training", "after a give-up: the course just played")
stages.menu_event(played, "list")
eq(stages.key_course(played, nil), "Custom Training", "the menu's title not read yet")
stages.menu_event(played, "moved")
eq(stages.key_course(played, "Tifa"), "Tifa", "after a move: the course shown")

-- A fight the menu's events missed still counts as a course.
ok, why = stages.key_allowed(state, { in_battle = true }, key_mode)
eq(ok, false, "a fight on the list's state"); eq(why, "a course is running", "why, a fight")

-- Events the key doesn't track change nothing.
stages.menu_event(state, "tag")
eq(state.on_list, true, "an unknown event leaves the state")
