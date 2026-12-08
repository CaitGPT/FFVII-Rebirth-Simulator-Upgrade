-- A readable name and description for the Custom Training course in the simulator's menu (Training Dummy's
-- course_text.lua, adapted). The course uses its own text keys, which are not in the game's text table, so the menu
-- would show them blank; rather than replace the text table (other mods replace that whole file), the keys are
-- swapped for plain text in the menu's text blocks.
local M = {}

M.NAMES = {
    Custom = {
        title = "Custom Training",
        -- Kept within the old text's length (251), which fits the info panel.
        flavor = "Fight any opponent, up to three at once, or a round from any course, at any difficulty. "
            .. "Passive holds them and refills you; Aggressive is real practice, Auto-Life only; "
            .. "Healing holds your party at 1% HP. F7 or LB+RB changes it all; F4 fights again.",
    },
}

-- Set by main.lua to its debug trace (key, message).
M.trace = function() end

-- The words in the game's text language (1.0.6; ct_text.lua): the course's title and description as shown. English
-- is NAMES. Every title written is remembered, so mode_of knows it in any language.
local text_ok, words = pcall(require, "ct_text")
local WORD = { title = "title", flavor = "flavor" }
local written = {}
function M.text(mode, field)
    local english = M.NAMES[mode] and M.NAMES[mode][field]
    if not english then return nil end
    if mode ~= "Custom" or not text_ok or words.english() then return english end
    return words.t(WORD[field]) or english
end

local TITLE = "^%$menu_Colosseum_CourseTitle_COL99_SimOverhaul_CT_(%a+)$"
local FLAVOR = "^%$menu_Colosseum_CourseFlavor_COL99_SimOverhaul_CT_(%a+)$"

local function safe(f, ...)
    local ok, value = pcall(f, ...)
    if ok then return value end
    return nil
end
local function valid(object)
    return object ~= nil and safe(function() return object:IsValid() end) == true
end

-- The mode a title key or a replaced title names, for telling courses apart.
function M.mode_of(text)
    if type(text) ~= "string" then return nil end
    local mode = text:match(TITLE)
    if M.NAMES[mode] then return mode end
    for key, names in pairs(M.NAMES) do
        if text == names.title then return key end
    end
    return written[text]
end

-- Widgets the menu's hooks reported, kept only for the next few passes:
-- the hooks run before the game fills the text, and transient widgets can't
-- be found again by path.
local PASSES = 8 -- about 1.6 s at the default tick
local pending = {ref = nil, passes = 0}

-- Kept objects (crash-220). The menu is kept by its path and found again on each pass, never as the wrapper: giving up
-- a course tears the simulator's widgets down, and UE4SS's IsValid on a kept wrapper whose object was freed reads the
-- freed memory, which pcall can't catch. StaticFindObject finds only objects that still exist. Where the path doesn't
-- lead back to the menu (checked when it is kept), the wrapper is kept as in 1.0.0.
local function keep(object)
    local name = safe(function() return object:GetFullName() end)
    local path = type(name) == "string" and name:match("^%S+ (/.+)$") or nil
    local back = path and safe(StaticFindObject, path)
    local here = safe(function() return object:GetAddress() end)
    if here and valid(back) and safe(function() return back:GetAddress() end) == here then return { path = path } end
    return { object = object }
end
local function kept(ref)
    if not ref then return nil end
    if ref.path then
        local object = safe(StaticFindObject, ref.path)
        return valid(object) and object or nil
    end
    return valid(ref.object) and ref.object or nil
end
M.keep, M.kept = keep, kept

-- Called when a battle starts or ends: the menu's text is not ours to touch while the game is tearing its widgets
-- down, and nothing of ours is visible then anyway.
function M.stop()
    pending.ref, pending.passes = nil, 0
    M.search_again()
end

-- Returns 1 when the block showed one of our keys (now replaced), else 0; and whether the block shows our course
-- (our key, or the title we put there).
local function replace(block)
    if not valid(block) then return end
    local text = safe(function() return block:GetText():ToString() end)
    if type(text) ~= "string" then return end
    local mode, field = text:match(TITLE), "title"
    if not M.NAMES[mode] then mode, field = text:match(FLAVOR), "flavor" end
    if M.NAMES[mode] then
        local wanted = M.text(mode, field)
        if field == "title" then written[wanted] = mode end
        -- EndTextBlock:SetText takes a string; a plain TextBlock takes FText.
        local ok, err = pcall(function() block:SetText(wanted) end)
        if not ok then
            M.trace("text_set_string", tostring(err))
            ok, err = pcall(function() block:SetText(FText(wanted)) end)
            if not ok then M.trace("text_set_ftext", tostring(err)) end
        end
        return 1, true
    end
    return 0, M.mode_of(text) ~= nil
end

-- The list rows (VR_ListItem.Txt_Name) and the description
-- (InfoWindow.Txt_Info) are Blueprint widgets with no reflected path to them
-- (UUserWidget:GetWidgetFromName is not exposed in this game), so they are
-- found by scanning the text blocks. Only blocks showing one of our keys change.
-- A scan (FindAllOf) walks every object on the game thread, ~200 ms; it ran every third pass for 8 passes after every
-- row move, a hitch on each (perf survey, 2026-12-01). 1.0.2 made it one scan per menu opening, kept by path (never as
-- wrappers: crash-220): the blocks showing one of our keys and the menu's description (Txt_Info under the menu, which
-- shows our key only while the course is highlighted). Every SCAN_GAP passes the kept blocks are looked up by path and
-- replaced.
-- 1.0.4 (player report: the list still lagged on 1.0.3). While a scan had found none of our rows, which is the case on
-- every tab but Combat Training and on Combat Training until our row (the last) is on screen, every move still scanned
-- up to three times. Now a scan is made only when something says one of our rows may have appeared:
--   * a new menu, or a search asked for (a battle started or ended);
--   * a kept block has gone, or a kept row of ours now shows another course (the list scrolled);
--   * our course is highlighted (the info panel's title or description showed our key) and no row of ours is kept:
--     its row is on screen;
--   * rows were set up (OnCourseMenuSetupItem) and no row of ours is kept, at most once every RETRY_PASSES passes
--     after a scan that found none; one held back is made when that time is up, even once the events stop.
-- A new menu's, an asked-for or a moved row's scan that finds none of our rows gets one more RETRY_PASSES later.
-- A plain move with none of our rows on screen no longer scans.
local SCAN_GAP = 3
local RETRY_PASSES = 10 -- about 2 s at the default tick
local since_scan = SCAN_GAP
local passes_done = 0   -- passes made (apply with work), the clock for RETRY_PASSES
local blocks = {
    menu = nil, paths = {}, row_paths = {}, rows = 0, -- kept: every path, which are rows of ours, how many
    search = true,      -- a scan is wanted at the next scan pass
    setup = false,      -- rows were set up since the last scan pass
    highlight = false,  -- the menu's title showed our key since the last scan pass
    owed = false,       -- a scan held back by RETRY_PASSES, still to be made
    fruitless_at = nil, -- passes_done at the last scan that found none of our rows
}
local OWN_TITLES = { Txt_CourseTitle = true, Txt_TitleCourse = true } -- replaced through the menu on every pass
function M.search_again() blocks.search = true end
function M.rows_set_up() blocks.setup = true end

-- Set by main.lua: a line for UE4SS.log (and ct-log.txt on a development install) for each scan, with its time.
M.note = function() end

-- Returns the blocks replaced, the paths to keep, how many of them are rows of ours (not the description), those rows'
-- paths (a set) and how many text blocks were looked at.
-- 1.0.4 game check (2026-12-06): some blocks' paths never find them again (StaticFindObject returns nothing), so a
-- kept block was "gone" on the very next pass and asked for another scan: one about every 0.6 s while the list was
-- open, and the list ran at 3 fps. A path is kept only if it finds the same block again now.
local function resolves(path, block)
    local back = safe(StaticFindObject, path)
    local here = safe(function() return block:GetAddress() end)
    return here ~= nil and valid(back) and safe(function() return back:GetAddress() end) == here
end

-- 1.0.4, second and third game checks (2026-12-06): with the path check and the floor the list ran at 18 fps against
-- 27 without the mod, still one scan of ~0.4 s every 2.5 s while scrolling; reading the rows by path on every pass
-- instead was worse (13 fps): a StaticFindObject costs tens of milliseconds in UE4SS 3.0.1, and every pass made one for
-- the menu and one or more per row. So the work is now done inside the menu's own hooks, after the game's code has run
-- (post-hooks), on the objects the hooks hand over, with no lookup and no scan:
--   * OnCourseMenuSetupItem(ItemWidget, CellIndex): the row widget the game has just filled. Its text blocks are
--     found by walking its widget tree (WidgetTree.RootWidget, panels' children; the classes are checked with IsA
--     first, since naming a member an object lacks breaks the Lua state), and a block showing our key is replaced.
--   * OnCourseMenuSelectedIndexChanged / OnCourseMenuPressedItem: the menu itself; InfoWindow.Txt_CourseTitle,
--     InfoWindow.Txt_Info (UEndColosseumInfoWindow, in the header dump) and Txt_TitleCourse are replaced.
-- That works only if the game fills the text before its hook returns. It is proven by reading the text in the
-- pre-hook and again in the post-hook for the first few calls: a change means the post-hook sees the filled text.
-- Once proven, a hook sets no passes, so nothing runs on the tick (a few passes only while our own course is
-- highlighted, in case the panel is filled again); until then, or if it never is, the scans above remain.
local direct = { rows = false, info = false }
local info_readable = false -- InfoWindow.Txt_Info was found through the menu (a scan isn't needed for it)
local PROBES = 24       -- pre/post comparisons tried for each, before giving up on the proof
local probe = { rows = PROBES, info = PROBES, row_before = nil, title_before = nil }
local OURS_PASSES = 3   -- passes after a hook replaced our course's text in the info panel
local NOTES = 8         -- what the post-hooks saw, logged for the first few calls
local notes_left = NOTES

local function text_of(block)
    local text = safe(function() return block:GetText():ToString() end)
    return type(text) == "string" and text or nil
end

-- Classes for IsA, found once. Classes are never freed, so keeping them is safe (unlike widgets: crash-220).
local classes = {}
local function is_a(object, path)
    if classes[path] == nil then classes[path] = safe(StaticFindObject, path) or false end
    local class = classes[path]
    return class and safe(function() return object:IsA(class) end) == true or false
end
local TEXT, USER, PANEL = "/Script/EndGame.EndTextBlock", "/Script/UMG.UserWidget", "/Script/UMG.PanelWidget"
local MAX_WIDGETS = 64

-- The text blocks in a widget's tree, depth first, at most MAX_WIDGETS widgets looked at.
local function text_blocks(widget, out, budget)
    if budget.n <= 0 or not valid(widget) then return out end
    budget.n = budget.n - 1
    if is_a(widget, TEXT) then
        out[#out + 1] = widget
    elseif is_a(widget, USER) then
        local tree = safe(function() return widget.WidgetTree end)
        local root = valid(tree) and safe(function() return tree.RootWidget end) or nil
        if root then text_blocks(root, out, budget) end
    elseif is_a(widget, PANEL) then
        local count = safe(function() return widget:GetChildrenCount() end) or 0
        for i = 0, count - 1 do
            text_blocks(safe(function() return widget:GetChildAt(i) end), out, budget)
        end
    end
    return out
end
local function row_texts(item)
    local blocks_, texts = text_blocks(item, {}, { n = MAX_WIDGETS }), {}
    for i, block in ipairs(blocks_) do texts[i] = text_of(block) or "" end
    return blocks_, table.concat(texts, "|")
end

local function info_blocks(menu)
    local info = safe(function() return menu.InfoWindow end)
    local title = valid(info) and safe(function() return info.Txt_CourseTitle end) or nil
    local description = valid(info) and safe(function() return info.Txt_Info end) or nil
    return title, description, safe(function() return menu.Txt_TitleCourse end)
end

local function note_seen(line)
    if notes_left <= 0 then return end
    notes_left = notes_left - 1
    M.note(line)
end

-- Pre-hook: called from the simulator menu's hooks with the menu (alive: the hook's own context) before the game's
-- code runs. event: the hook's name. item: OnCourseMenuSetupItem's row widget (alive: the hook's own argument).
-- Until the post-hooks are proven, this keeps the tick passes going as before: rows set up may put a key in a block
-- not yet kept, so the next scan pass checks whether a search is needed (see apply); a highlight move or a press
-- rewrites kept blocks only.
function M.remember(menu, event, item)
    if event == "OnCourseMenuSetupItem" then
        if direct.rows then return end
        if item ~= nil and probe.rows > 0 then probe.row_before = select(2, row_texts(item)) end
        M.rows_set_up()
    elseif event ~= nil then
        if direct.info and direct.rows then return end
        if not direct.info and probe.info > 0 and valid(menu) then
            probe.title_before = text_of((info_blocks(menu))) or ""
        end
    else
        M.search_again()
    end
    if valid(menu) then pending.ref = keep(menu) end
    pending.passes = PASSES
end

-- Post-hook: the same arguments, after the game's code has run.
function M.after(menu, event, item)
    if event == "OnCourseMenuSetupItem" then
        if item == nil then return end
        local blocks_, texts = row_texts(item)
        local replaced = 0
        for _, block in ipairs(blocks_) do replaced = replaced + (replace(block) or 0) end
        local before = probe.row_before
        probe.row_before = nil
        note_seen(string.format("row_hook\t%s\t%d text blocks\tbefore %s\tafter %s",
            tostring(safe(function() return item:GetClass():GetFName():ToString() end)), #blocks_,
            tostring(before):sub(1, 60), texts:sub(1, 60)))
        if not direct.rows and before ~= nil then
            probe.rows = probe.rows - 1
            if texts ~= "" and texts:gsub("|", "") ~= "" and texts ~= before then
                direct.rows = true
                M.note("row_text\tfilled when the row's hook returns: rows replaced there, no scans")
            end
        end
        if replaced > 0 then M.trace("text_apply", "row replaced in its hook") end
        return
    end
    if event == nil or not valid(menu) then return end
    local title, description, top = info_blocks(menu)
    local now = text_of(title)
    local replaced = (replace(title) or 0) + (replace(description) or 0) + (replace(top) or 0)
    local before = probe.title_before
    probe.title_before = nil
    note_seen(string.format("info_hook\t%s\tbefore %s\tafter %s", event, tostring(before):sub(1, 60),
        tostring(now):sub(1, 60)))
    if not direct.info and before ~= nil then
        probe.info = probe.info - 1
        if now and now ~= "" and now ~= before then
            direct.info = true
            M.note("info_text\tfilled when the highlight's hook returns: replaced there")
        end
    end
    if replaced > 0 and direct.info and direct.rows then
        -- Our course highlighted: a few passes in case the panel is filled again after the hook.
        pending.ref = keep(menu)
        pending.passes = math.max(pending.passes, OURS_PASSES)
    end
end

-- whole-game-search ok: only until the post-hooks are proven (once, at the first menu, in the 2026-12-06 game check),
-- and before that at most once per RETRY_PASSES (scan_reason)
local function scan(menu_name)
    local replaced, paths, rows, row_paths, unkept = 0, {}, 0, {}, 0
    local under = type(menu_name) == "string" and menu_name:match("^%S+ (/.+)$") or nil
    local list = safe(FindAllOf, "EndTextBlock") or {}
    for _, block in ipairs(list) do
        local n = replace(block) or 0
        replaced = replaced + n
        local short = n == 0 and safe(function() return block:GetFName():ToString() end) or nil
        if n > 0 or (under and short == "Txt_Info") then
            local name = safe(function() return block:GetFullName() end)
            local path = type(name) == "string" and name:match("^%S+ (/.+)$") or nil
            local leaf = path and path:match("([%w_]+)$") or ""
            if path and not OWN_TITLES[leaf] and (n > 0 or path:find(under, 1, true) == 1) then
                if resolves(path, block) then
                    paths[#paths + 1] = path
                    if n > 0 and leaf ~= "Txt_Info" then
                        rows = rows + 1
                        row_paths[path] = true
                    end
                else
                    unkept = unkept + 1
                end
            end
        end
    end
    return replaced, paths, rows, row_paths, #list, unkept
end

-- The kept blocks, looked up by path and replaced. Returns the blocks replaced, how many kept rows still show our
-- course, whether a kept description showed our key (our course highlighted) and whether a kept block has gone.
local function replace_kept()
    local replaced, rows_ours, highlighted, lost = 0, 0, false, false
    for i = #blocks.paths, 1, -1 do
        local path = blocks.paths[i]
        local block = safe(StaticFindObject, path)
        if valid(block) then
            local n, ours = replace(block)
            n = n or 0
            replaced = replaced + n
            if blocks.row_paths[path] then
                if ours then rows_ours = rows_ours + 1 end
            elseif n > 0 then
                highlighted = true
            end
        else
            -- Only a row of ours gone can mean our row moved; a description gone is just dropped.
            table.remove(blocks.paths, i)
            if blocks.row_paths[path] then
                blocks.row_paths[path] = nil
                blocks.rows = blocks.rows - 1
                lost = true
            end
        end
    end
    return replaced, rows_ours, highlighted, lost
end

-- Why the kept blocks are not enough now (a scan is due), or nil. Runs replace_kept unless the answer is known first.
local function wanted_scan(menu_name)
    if direct.rows and info_readable then
        -- Rows are replaced in their hook, the description read through InfoWindow on every pass: no scan.
        blocks.menu, blocks.search, blocks.owed = menu_name, false, false
        return nil, 0
    end
    if blocks.menu ~= menu_name then return "menu", 0 end
    if blocks.search then return "asked", 0 end
    local replaced, rows_ours, highlighted, lost = replace_kept()
    if lost then return "block gone", replaced end
    if blocks.rows > 0 then
        blocks.owed = false
        if rows_ours < blocks.rows then return "row changed", replaced end
        return nil, replaced
    end
    if highlighted or blocks.highlight then return "highlighted", replaced end
    if blocks.setup or blocks.owed then
        if blocks.fruitless_at and passes_done - blocks.fruitless_at < RETRY_PASSES then
            blocks.owed = true
            return nil, replaced
        end
        return "rows set up", replaced
    end
    return nil, replaced
end

-- The same, with a floor: apart from a new menu, a search asked for or our course just highlighted (its row is on
-- screen now, and that happens once per move onto it), no scan within RETRY_PASSES of the last one; it is owed and
-- made when that time is up. So no state the game can put the menu in scans more than about once every 2 seconds
-- without the player moving onto our course.
local FLOORLESS = { menu = true, asked = true, highlighted = true }
local function scan_reason(menu_name)
    local why, replaced = wanted_scan(menu_name)
    if why and not FLOORLESS[why] and blocks.scanned_at
        and passes_done - blocks.scanned_at < RETRY_PASSES then
        blocks.owed = true
        return nil, replaced
    end
    return why, replaced
end

-- One pass over the menu's own title fields, plus a throttled scan; the
-- references are dropped after the last pass.
-- True while the simulator menu has text waiting to be replaced.
function M.has_work()
    return pending.passes > 0
end

function M.apply()
    since_scan = since_scan + 1
    if pending.passes <= 0 then return end
    local menu = kept(pending.ref)
    -- Only work while the menu that asked for it is still alive. Giving up a course tears the simulator's widgets
    -- down and builds them again, and scanning every text block through that window read freed memory: the game hung
    -- once and crashed once on 1.005 (2026-11-13, EXCEPTION_ACCESS_VIOLATION reading -1 from SetText). pcall cannot
    -- catch that, because the fault is inside the engine rather than a Lua error.
    if not menu then
        pending.ref, pending.passes = nil, 0
        blocks.owed = false
        return
    end
    pending.passes = pending.passes - 1
    passes_done = passes_done + 1
    local info = safe(function() return menu.InfoWindow end)
    local course_title = safe(function() return info.Txt_CourseTitle end)
    local titles = (replace(course_title) or 0)
        + (replace(safe(function() return menu.Txt_TitleCourse end)) or 0)
    if titles > 0 then blocks.highlight = true end
    local description = safe(function() return info.Txt_Info end)
    if valid(description) then
        info_readable = true
        titles = titles + (replace(description) or 0)
    end
    local replaced = titles
    if since_scan >= SCAN_GAP then
        since_scan = 0
        local menu_name = safe(function() return menu:GetFullName() end)
        local why, n = scan_reason(menu_name)
        replaced = replaced + n
        blocks.setup, blocks.highlight = false, false
        if why then
            local started = os.clock()
            local found, paths, rows, row_paths, looked, unkept = scan(menu_name)
            replaced = replaced + found
            blocks.menu, blocks.paths, blocks.row_paths, blocks.rows = menu_name, paths, row_paths, rows
            blocks.search, blocks.owed, blocks.scanned_at, blocks.unkept = false, false, passes_done, unkept
            if rows == 0 then
                blocks.fruitless_at = passes_done
                -- Rows may not be filled yet when a menu is new, a search was asked for or our row moved: one more
                -- look, RETRY_PASSES on. Never after a look made for rows set up (the retry itself), a highlight or a
                -- block gone: a path that never resolves again would otherwise keep the passes, and the scans, going.
                if why == "menu" or why == "asked" or why == "row changed" then blocks.owed = true end
            else
                blocks.fruitless_at = nil
            end
            M.note(string.format("text_scan\t%s\t%d text blocks\t%d rows of ours\t%d kept\t%d not findable by path\t%.0f ms",
                why, looked, rows, #paths, unkept, (os.clock() - started) * 1000))
        end
    end
    if replaced > 0 then M.trace("text_apply", "replaced " .. replaced) end
    -- A held-back scan keeps the passes going until it is made.
    if blocks.owed and pending.passes < 1 then pending.passes = 1 end
    if pending.passes == 0 then pending.ref = nil end
end

return M
