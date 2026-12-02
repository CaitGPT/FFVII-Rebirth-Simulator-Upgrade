-- The course text's object searches (perf, 2026-12-01): a scan of every text block (FindAllOf, ~200 ms on the game
-- thread) once per menu opening, not every third pass after every row move. The blocks it found are kept by path and
-- looked up again; a row set-up (the list scrolling) or a block that has gone asks for one more scan.
local saved = { StaticFindObject = rawget(_G, "StaticFindObject"), FindAllOf = rawget(_G, "FindAllOf") }
local world = { live = {}, scans = 0, lookups = 0, n = 0 }
local Fake = {}
Fake.__index = Fake
function Fake.IsValid(o) return not o.freed end
function Fake.GetFullName(o) return o.class .. " " .. o.path end
function Fake.GetFName(o) return { ToString = function() return o.path:match("([%w_]+)$") end } end
function Fake.GetAddress(o) return o.id end
function Fake.GetText(o) return { ToString = function() return o.text end } end
function Fake.SetText(o, t) o.text = t end
local function new(class, path, fields)
    world.n = world.n + 1
    local o = setmetatable(fields or {}, Fake)
    o.id, o.class, o.path = world.n, class, path
    world.live[path] = o
    return o
end
_G.StaticFindObject = function(path) world.lookups = world.lookups + 1; return world.live[path] end
_G.FindAllOf = function(class)
    assert(class == "EndTextBlock")
    world.scans = world.scans + 1
    local list = {}
    for _, o in pairs(world.live) do if o.class == "EndTextBlock" and not o.freed then list[#list + 1] = o end end
    return list
end
package.loaded.ct_course_text = nil
local text = require("ct_course_text")

local KEY_TITLE = "$menu_Colosseum_CourseTitle_COL99_SimOverhaul_CT_Custom"
local KEY_FLAVOR = "$menu_Colosseum_CourseFlavor_COL99_SimOverhaul_CT_Custom"
local MENU = "/Engine/Transient.GameEngine_0:VR_Top_C_1"
local menu = new("VR_Top_C", MENU)
local row = new("EndTextBlock", MENU .. ".WidgetTree.List.VR_ListItem_C_3.WidgetTree.Txt_Name", { text = KEY_TITLE })
local info = new("EndTextBlock", MENU .. ".WidgetTree.InfoWindow.WidgetTree.Txt_Info", { text = "Another course" })
new("EndTextBlock", "/Engine/Transient.GameEngine_0:Other_C_1.WidgetTree.Txt_Info", { text = "elsewhere" })
for i = 1, 40 do new("EndTextBlock", "/Engine/Transient.Other.Txt_" .. i, { text = "x" }) end

local function passes(n) for _ = 1, n do text.apply() end end

-- The menu opens: its rows are set up, then the game fills them.
text.remember(menu, "OnCourseMenuSetupItem")
passes(8)
assert(world.scans == 1, "one scan as the menu opens, got " .. world.scans)
assert(row.text == "Custom Training", "the row's name replaced")

-- Up and down the list: the game writes our keys again; no scan, the kept blocks are rewritten.
for move = 1, 10 do
    row.text = KEY_TITLE
    info.text = (move % 2 == 0) and KEY_FLAVOR or "Another course"
    text.remember(menu, "OnCourseMenuSelectedIndexChanged")
    passes(3)
    assert(row.text == "Custom Training", "move " .. move .. ": row")
    if move % 2 == 0 then assert(info.text:find("^Fight any opponent"), "move " .. move .. ": description") end
end
assert(world.scans == 1, "no scan on a row move, got " .. world.scans)
local lookups = world.lookups

-- The list scrolls: rows are set up again and the course lands in another row's block: one more scan.
local row2 = new("EndTextBlock", MENU .. ".WidgetTree.List.VR_ListItem_C_7.WidgetTree.Txt_Name", { text = KEY_TITLE })
row.text = "Another course"
text.remember(menu, "OnCourseMenuSetupItem")
passes(3)
assert(world.scans == 2, "a scan after the rows were set up again, got " .. world.scans)
assert(row2.text == "Custom Training", "the new row replaced")
assert(world.lookups > lookups, "kept blocks are looked up by path")

-- A kept block that has gone asks for a scan; nothing gone is read.
row2.freed = true
world.live[row2.path] = nil
text.remember(menu, "OnCourseMenuSelectedIndexChanged")
passes(6)
assert(world.scans == 3, "a scan after a kept block went, got " .. world.scans)

-- Review (2026-12-01): the first scan finds only the menu's description; our row is off the first page (the last row
-- of the list) or not yet filled. The description alone must not end the search: when the row is scrolled into view
-- with no row set-up event, the next move's passes still scan and find it.
text.stop()
local MENU2 = "/Engine/Transient.GameEngine_0:VR_Top_C_2"
local menu2 = new("VR_Top_C", MENU2)
local info2 = new("EndTextBlock", MENU2 .. ".WidgetTree.InfoWindow.WidgetTree.Txt_Info", { text = "Another course" })
local scans = world.scans
text.remember(menu2, "OnCourseMenuSetupItem")
passes(8)
assert(world.scans > scans, "the new menu is scanned")
-- Moves while none of our rows is on screen keep scanning, bounded as before: at most every third pass of the 8 that
-- an event gives.
for move = 1, 2 do
    scans = world.scans
    text.remember(menu2, "OnCourseMenuSelectedIndexChanged")
    passes(8)
    assert(world.scans > scans and world.scans - scans <= 3, "move " .. move .. ": searching, bounded: " .. world.scans - scans)
end
local row3 = new("EndTextBlock", MENU2 .. ".WidgetTree.List.VR_ListItem_C_2.WidgetTree.Txt_Name", { text = KEY_TITLE })
info2.text = KEY_FLAVOR
text.remember(menu2, "OnCourseMenuSelectedIndexChanged")
passes(3)
assert(row3.text == "Custom Training", "the row scrolled into view is found and replaced")
assert(info2.text:find("^Fight any opponent"), "the description replaced")
-- Found: from now on a move rewrites the kept blocks without a scan.
scans = world.scans
for move = 1, 4 do
    row3.text, info2.text = KEY_TITLE, KEY_FLAVOR
    text.remember(menu2, "OnCourseMenuSelectedIndexChanged")
    passes(3)
    assert(row3.text == "Custom Training" and info2.text:find("^Fight any opponent"), "found, move " .. move)
end
assert(world.scans == scans, "no scan per move once the row is found, got " .. world.scans - scans)

text.stop()
for k, v in pairs(saved) do _G[k] = v end
package.loaded.ct_course_text = nil
