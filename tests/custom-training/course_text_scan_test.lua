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
assert(world.scans == 2, "not within RETRY_PASSES of the last scan, got " .. world.scans)
passes(6)
assert(world.scans == 3, "a scan after a kept block went, once that time is up, got " .. world.scans)

-- Review (2026-12-01): the first scan finds only the menu's description; our row is off the first page (the last row
-- of the list) or not yet filled. The description alone must not end the search: when the row is scrolled into view
-- and highlighted, it is found and replaced.
-- 1.0.4 (player report: the list still lagged on 1.0.3): while none of our rows is on screen, a plain move no longer
-- scans (1.0.3 scanned up to three times a move, on every tab but Combat Training).
text.stop()
local MENU2 = "/Engine/Transient.GameEngine_0:VR_Top_C_2"
local menu2 = new("VR_Top_C", MENU2)
local info2 = new("EndTextBlock", MENU2 .. ".WidgetTree.InfoWindow.WidgetTree.Txt_Info", { text = "Another course" })
local scans = world.scans
text.remember(menu2, "OnCourseMenuSetupItem")
passes(8)
assert(world.scans == scans + 1, "the new menu is scanned once, got " .. world.scans - scans)
-- Moves with none of our rows on screen and our course not highlighted: only the new menu's one retry (its rows may
-- not have been filled at the first scan), about 2 s on.
scans = world.scans
for _ = 1, 4 do
    text.remember(menu2, "OnCourseMenuSelectedIndexChanged")
    passes(8)
end
assert(world.scans - scans == 1, "four moves: the one retry only, got " .. world.scans - scans)
scans = world.scans
for _ = 1, 10 do
    text.remember(menu2, "OnCourseMenuSelectedIndexChanged")
    passes(3)
end
assert(world.scans == scans, "plain moves with none of our rows: no scan, got " .. world.scans - scans)
-- Rows set up again and again (scrolling another tab): at most one scan per RETRY_PASSES (10 passes), not one every
-- third pass.
scans = world.scans
for _ = 1, 20 do
    text.remember(menu2, "OnCourseMenuSetupItem")
    passes(2)
end
local n = world.scans - scans
assert(n >= 2 and n <= 4, "40 passes of row set-ups: 2 to 4 scans, got " .. n)
-- Our course highlighted (the description shows our key): its row is on screen, so a scan finds it at once.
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
-- Rows set up while our kept row still shows our course: nothing moved, no scan.
for _ = 1, 5 do
    text.remember(menu2, "OnCourseMenuSetupItem")
    passes(3)
end
assert(world.scans == scans, "rows set up, our row unchanged: no scan, got " .. world.scans - scans)
-- The list scrolls our row out of view (its block now shows another course): a scan, and one retry later; then nothing.
row3.text = "Another course"
text.remember(menu2, "OnCourseMenuSetupItem")
passes(3)
assert(world.scans == scans + 1, "a kept row that changed course asks for a scan, got " .. world.scans - scans)
passes(20)
assert(world.scans == scans + 2, "one retry, made even with no further event, got " .. world.scans - scans)
passes(20)
assert(world.scans == scans + 2, "then no more, got " .. world.scans - scans)
assert(not text.has_work(), "and the passes end")

-- The info panel's title showing our key (the course highlighted) also finds a row not yet kept.
text.stop()
local MENU3 = "/Engine/Transient.GameEngine_0:VR_Top_C_3"
local title3 = new("EndTextBlock", MENU3 .. ".WidgetTree.InfoWindow.WidgetTree.Txt_CourseTitle", { text = "Another course" })
local menu3 = new("VR_Top_C", MENU3, { InfoWindow = { Txt_CourseTitle = title3 } })
text.remember(menu3, "OnCourseMenuSetupItem")
passes(30) -- the opening scan and its retry
scans = world.scans
local row4 = new("EndTextBlock", MENU3 .. ".WidgetTree.List.VR_ListItem_C_9.WidgetTree.Txt_Name", { text = KEY_TITLE })
title3.text = KEY_TITLE
text.remember(menu3, "OnCourseMenuSelectedIndexChanged")
passes(3)
assert(title3.text == "Custom Training", "the info panel's title replaced")
assert(row4.text == "Custom Training", "the highlighted course's row found")
assert(world.scans == scans + 1, "with one scan, got " .. world.scans - scans)

-- Our course highlighted but its row not found (a row whose text never shows our key): one scan, no retry after it,
-- so the passes and the scans end.
text.stop()
local MENU5 = "/Engine/Transient.GameEngine_0:VR_Top_C_5"
local title5 = new("EndTextBlock", MENU5 .. ".WidgetTree.InfoWindow.WidgetTree.Txt_CourseTitle", { text = "Another course" })
local menu5 = new("VR_Top_C", MENU5, { InfoWindow = { Txt_CourseTitle = title5 } })
text.remember(menu5, "OnCourseMenuSetupItem")
passes(30) -- the opening scan and its retry
assert(not text.has_work(), "the opening's passes end")
scans = world.scans
title5.text = KEY_TITLE
text.remember(menu5, "OnCourseMenuSelectedIndexChanged")
passes(40)
assert(world.scans == scans + 1, "a fruitless highlight scan: once, no retry, got " .. world.scans - scans)
assert(not text.has_work(), "and the passes end")

-- Each scan is one line for UE4SS.log, with why and how long it took.
local notes = {}
text.note = function(line) notes[#notes + 1] = line end
text.stop()
text.remember(menu5, "OnCourseMenuSetupItem")
passes(3)
assert(#notes == 1 and notes[1]:find("^text_scan\tasked\t%d+ text blocks\t%d+ rows of ours\t%d+ kept\t%d+ not findable by path\t%d+ ms$"),
    "a scan note: " .. tostring(notes[1]))
text.note = function() end

-- 1.0.4 game check (2026-12-06): blocks whose path never finds them again (StaticFindObject returns nothing). The
-- menu's description was kept, "gone" on the next pass, and asked for a scan every pass or so: 3 fps on the list. Now
-- such a block isn't kept, and no scan comes within RETRY_PASSES of the last one, whatever happens.
text.stop()
local MENU6 = "/Engine/Transient.GameEngine_0:VR_Top_C_6"
local menu6 = new("VR_Top_C", MENU6)
local lost_info = new("EndTextBlock", MENU6 .. ".WidgetTree.InfoWindow.WidgetTree.Txt_Info", { text = KEY_FLAVOR })
local lost_row = new("EndTextBlock", MENU6 .. ".WidgetTree.List.VR_ListItem_C_9.WidgetTree.Txt_Name", { text = KEY_TITLE })
local find = _G.StaticFindObject
_G.StaticFindObject = function(path)
    if path == lost_info.path or path == lost_row.path then world.lookups = world.lookups + 1; return nil end
    return find(path)
end
scans = world.scans
local notes6 = {}
text.note = function(line) notes6[#notes6 + 1] = line end
text.remember(menu6, "OnCourseMenuSetupItem")
local total = 0
for move = 1, 40 do -- 40 moves, 3 passes each (about 24 s of list moves)
    lost_row.text, lost_info.text = KEY_TITLE, KEY_FLAVOR -- the game writes our keys again
    text.remember(menu6, (move % 4 == 0) and "OnCourseMenuSetupItem" or "OnCourseMenuSelectedIndexChanged")
    passes(3)
    total = total + 3
end
local made = world.scans - scans
assert(made <= 1 + math.ceil(total / 10), "scans bounded by the floor, got " .. made .. " in " .. total .. " passes")
assert(notes6[1]:find("2 not findable by path"), "the note says why: " .. tostring(notes6[1]))
for _, line in ipairs(notes6) do assert(not line:find("block gone"), "a block that was never kept is never gone") end
text.note = function() end
_G.StaticFindObject = find

-- 1.0.4, third game check (2026-12-06): reading by path on every pass cost more than the scans it saved (a
-- StaticFindObject is tens of milliseconds in UE4SS 3.0.1). Rows and the info panel are now replaced in the menu's
-- post-hooks, on the widgets the hooks hand over, once a pre/post comparison proves the game fills them inside the hook.
-- After that a move makes no scan, no path lookup and no tick pass.
local SCRIPT = { EndTextBlock = "/Script/EndGame.EndTextBlock", UserWidget = "/Script/UMG.UserWidget",
    PanelWidget = "/Script/UMG.PanelWidget" }
for short, path in pairs(SCRIPT) do new("Class", path, { short = short }) end
local KIND = { EndTextBlock = "EndTextBlock", VR_ListItem_C = "UserWidget", VR_Top_C = "UserWidget",
    CanvasPanel = "PanelWidget" }
function Fake.IsA(o, class) return KIND[o.class] == class.short end
function Fake.GetChildrenCount(o) return #o.children end
function Fake.GetChildAt(o, i) return o.children[i + 1] end
function Fake.GetClass(o) return { GetFName = function() return { ToString = function() return o.class end } end } end
local function tree(root) return setmetatable({ RootWidget = root }, Fake) end

local function hook_world(n)
    local w = {}
    w.title = new("EndTextBlock", n .. ".WidgetTree.InfoWindow.WidgetTree.Txt_CourseTitle", { text = "" })
    w.desc = new("EndTextBlock", n .. ".WidgetTree.InfoWindow.WidgetTree.Txt_Info", { text = "" })
    w.menu = new("VR_Top_C", n, { InfoWindow = setmetatable({ Txt_CourseTitle = w.title, Txt_Info = w.desc }, Fake) })
    w.cells, w.names = {}, {}
    for i = 1, 6 do
        local p = n .. ".WidgetTree.List.VR_ListItem_C_" .. (70 + i)
        w.names[i] = new("EndTextBlock", p .. ".WidgetTree.Txt_Name", { text = "" })
        local rank = new("EndTextBlock", p .. ".WidgetTree.Txt_Rank", { text = "" })
        local canvas = new("CanvasPanel", p .. ".WidgetTree.Canvas", { children = { rank, w.names[i] } })
        w.cells[i] = new("VR_ListItem_C", p, { WidgetTree = tree(canvas) })
    end
    -- The game: pre-hook, the game's code (filled at once, or later when `late`), post-hook.
    function w.setup(i, name, late)
        text.remember(w.menu, "OnCourseMenuSetupItem", w.cells[i])
        if not late then w.names[i].text = name end
        text.after(w.menu, "OnCourseMenuSetupItem", w.cells[i])
        if late then w.names[i].text = name end
    end
    function w.highlight(title, desc, late)
        text.remember(w.menu, "OnCourseMenuSelectedIndexChanged")
        if not late then w.title.text, w.desc.text = title, desc end
        text.after(w.menu, "OnCourseMenuSelectedIndexChanged")
        if late then w.title.text, w.desc.text = title, desc end
    end
    return w
end

text.stop()
while text.has_work() do text.apply() end
local w7 = hook_world("/Engine/Transient.GameEngine_0:VR_Top_C_7")
local notes7 = {}
text.note = function(line) notes7[#notes7 + 1] = line end
for i = 1, 6 do w7.setup(i, "Course " .. i) end
w7.highlight("Course 1", "A course")
passes(10)
local seen = table.concat(notes7, "\n")
assert(seen:find("row_text\tfilled when the row's hook returns"), "rows proven: " .. seen)
assert(seen:find("info_text\tfilled when the highlight's hook returns"), "info proven: " .. seen)
assert(seen:find("row_hook\tVR_ListItem_C\t2 text blocks\tbefore |\tafter |Course 1"), "a row's first look: " .. seen)
scans, lookups = world.scans, world.lookups
-- 100 moves with rows set up again (scrolling): nothing on the tick, no scan, no lookup.
for move = 1, 100 do
    for i = 1, 6 do w7.setup(i, "Course " .. ((move + i) % 9)) end
    w7.highlight("Course " .. (move % 9), "A course")
    assert(not text.has_work(), "no tick passes once proven")
    passes(3)
end
assert(world.scans == scans, "no scan once proven, got " .. world.scans - scans)
assert(world.lookups == lookups, "no path lookup once proven, got " .. world.lookups - lookups)
assert(#notes7 <= 8 + 2, "the post-hooks' observations are logged a few times only, got " .. #notes7)
-- The list scrolls to our course: its row is replaced in its hook; highlighted, the info panel is too.
w7.setup(4, KEY_TITLE)
assert(w7.names[4].text == "Custom Training", "our row, in its hook")
w7.highlight(KEY_TITLE, KEY_FLAVOR)
assert(w7.title.text == "Custom Training", "the title, in the hook")
assert(w7.desc.text:find("^Fight any opponent"), "the description, in the hook")
-- A few passes follow in case the panel is filled again after the hook.
assert(text.has_work(), "a few passes while our course is highlighted")
w7.desc.text = KEY_FLAVOR
passes(3)
assert(w7.desc.text:find("^Fight any opponent"), "filled again: replaced on a pass")
assert(not text.has_work(), "and then the passes end")
assert(world.scans == scans, "still no scan, got " .. world.scans - scans)
-- A new menu (after a give-up) and a battle's stop(): no scan either, once proven.
text.stop()
local w8 = hook_world("/Engine/Transient.GameEngine_0:VR_Top_C_8")
for i = 1, 6 do w8.setup(i, "Course " .. i) end
w8.highlight("Course 2", "A course")
assert(not text.has_work(), "a new menu once proven: no passes")
passes(10)
assert(world.scans == scans, "a new menu once proven: no scan, got " .. world.scans - scans)
text.note = function() end

-- A game that fills the rows after the hook returns: never proven, and the scans remain (the second check's rules).
text.stop()
for path, o in pairs(world.live) do -- the earlier menus are gone
    if o.class ~= "Class" then o.freed, world.live[path] = true, nil end
end
package.loaded.ct_course_text = nil
text = require("ct_course_text")
local w9 = hook_world("/Engine/Transient.GameEngine_0:VR_Top_C_9")
local notes9 = {}
text.note = function(line) notes9[#notes9 + 1] = line end
for round = 1, 30 do
    for i = 1, 6 do w9.setup(i, "Course " .. ((round + i) % 9), true) end
    w9.highlight("Course " .. (round % 9), "A course", true)
    passes(3)
end
local seen9 = table.concat(notes9, "\n")
assert(not seen9:find("row_text\tfilled") and not seen9:find("info_text\tfilled"), "not proven: " .. seen9)
assert(seen9:find("text_scan\tmenu"), "the scans remain: " .. seen9)
w9.setup(5, KEY_TITLE, true)
passes(14) -- within the floor: RETRY_PASSES after the last scan
assert(w9.names[5].text == "Custom Training", "our row, found by a scan: " .. w9.names[5].text .. " / "
    .. table.concat(notes9, " / ", math.max(1, #notes9 - 6)))

text.stop()
for k, v in pairs(saved) do _G[k] = v end
package.loaded.ct_course_text = nil
