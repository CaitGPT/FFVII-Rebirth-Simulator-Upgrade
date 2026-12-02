-- game.lua cannot run offline (it calls the game), but its shape can be checked: every function that session.lua and
-- main.lua call on it must be defined there. A clean-up once cut four of them off the end of the file, and nothing
-- noticed until the game did (2026-11-17).
local function read(name)
    local file = assert(io.open(SCRIPTS .. "/" .. name, "rb"))
    local text = file:read("a")
    file:close()
    return text
end
local defined = {}
for name in read("stages/game.lua"):gmatch("function M%.([%w_]+)") do defined[name] = true end
local missing = {}
for _, script in ipairs({ "stages/session.lua", "main.lua" }) do
    for name in read(script):gmatch("game%.([%w_]+)") do
        if name ~= "lua" and not defined[name] then missing[#missing + 1] = script .. ": game." .. name end
    end
end
if #missing > 0 then error("not defined in game.lua: " .. table.concat(missing, ", ")) end
assert(defined.course_title and defined.open_picker and defined.stream_request and defined.settled, "expected functions")
-- The stage key offers the course the menu shows when the key is pressed, never the hooks' last title, which lags a
-- move behind and survives a fight (2026-12-01: F7 on Custom Training offered Titan's stages).
local key_block = read("main.lua"):match("if key_pressed then(.-)poll_picker%(%)")
assert(defined.shown_course_title, "game.shown_course_title")
assert(key_block, "main.lua's key block")
assert(key_block:find("game.shown_course_title(menu_name)", 1, true), "the key reads the shown course")
-- ...of the menu the list's hooks last named: a give-up builds a new menu and the old one lingers with its old title.
assert(defined.menu_name, "game.menu_name")
local hooks = select(2, read("main.lua"):gsub('hook_menu%("OnCourseMenu%w+", function%(context%)%s*\n[^\n]*\n%s*menu_name = game.menu_name%(context%)', ""))
assert(hooks == 3, "SetupItem, PressedItem and SelectedIndexChanged record the menu's name, got " .. hooks)
assert(not key_block:find("last_title", 1, true), "the key never offers the hooks' last title")
assert(key_block:find("stages.key_course(menu_state, game.shown_course_title(menu_name))", 1, true),
    "after a course the key offers the course just played")
local main_text = read("main.lua")
assert(main_text:find('stages.menu_event(menu_state, "chosen")', 1, true), "a pressed course row leaves the list")
for _, event in ipairs({ "OnCharaSelectMenuSelectedIndexChanged", "OnCharaSelectMenuPressedItem",
        "OnSummonLevelSelectMenuSelectedIndexChanged", "OnSummonLevelSelectMenuPressedItem", "OnNoButtonPressed" }) do
    assert(main_text:find('"' .. event .. '"', 1, true), event .. " hooked as a team screen")
end
local _, moved = main_text:gsub('stages%.menu_event%(menu_state, "moved"%)', "")
assert(moved == 2, "PressedItem and SelectedIndexChanged end the course-just-played rule, got " .. moved)
assert(main_text:find('stages.menu_event(menu_state, "confirmed", title)', 1, true), "confirm records the course")
