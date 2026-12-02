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
    return nil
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

-- Called from the simulator menu's hooks with the menu (alive: the hook's own context).
-- event: the hook's name. Rows set up (OnCourseMenuSetupItem: the menu opening or its list scrolling) may put a key
-- in a block not yet kept, so the next scan pass searches again; a highlight move or a press rewrites kept blocks only.
function M.remember(menu, event)
    if valid(menu) then pending.ref = keep(menu) end
    pending.passes = PASSES
    if event == nil or event == "OnCourseMenuSetupItem" then M.search_again() end
end

-- Called when a battle starts or ends: the menu's text is not ours to touch while the game is tearing its widgets
-- down, and nothing of ours is visible then anyway.
function M.stop()
    pending.ref, pending.passes = nil, 0
    M.search_again()
end

local function replace(block)
    if not valid(block) then return end
    local text = safe(function() return block:GetText():ToString() end)
    if type(text) ~= "string" then return end
    local mode, field = text:match(TITLE), "title"
    if not M.NAMES[mode] then mode, field = text:match(FLAVOR), "flavor" end
    if M.NAMES[mode] then
        local wanted = M.NAMES[mode][field]
        -- EndTextBlock:SetText takes a string; a plain TextBlock takes FText.
        local ok, err = pcall(function() block:SetText(wanted) end)
        if not ok then
            M.trace("text_set_string", tostring(err))
            ok, err = pcall(function() block:SetText(FText(wanted)) end)
            if not ok then M.trace("text_set_ftext", tostring(err)) end
        end
        return 1
    end
    return 0
end

-- The list rows (VR_ListItem.Txt_Name) and the description
-- (InfoWindow.Txt_Info) are Blueprint widgets with no reflected path to them
-- (UUserWidget:GetWidgetFromName is not exposed in this game), so they are
-- found by scanning the text blocks. Only blocks showing one of our keys change.
-- A scan (FindAllOf) walks every object on the game thread, ~200 ms; it ran every third pass for 8 passes after every
-- row move, a hitch on each (perf survey, 2026-12-01). Now one scan per menu opening finds the blocks, kept by path
-- (never as wrappers: crash-220): those showing one of our keys and the menu's description (Txt_Info under the
-- menu, which shows our key only while the course is highlighted). Every SCAN_GAP passes the kept blocks are looked
-- up by path (~25 ms each) and replaced. The menu scans again when its rows are set up again (scrolling can move a
-- course to another row's block), when a kept block is gone, or while a scan has found none of our rows yet: the
-- description alone doesn't end the search (review, 2026-12-01: our row is the last of the list, off the first page, or
-- not yet filled at the first scan, and would keep its raw key). Until a row is found it scans on the old schedule,
-- every SCAN_GAP passes while the menu's events keep passes coming.
local SCAN_GAP = 3
local since_scan = SCAN_GAP
local blocks = { menu = nil, paths = {}, search = true }
local OWN_TITLES = { Txt_CourseTitle = true, Txt_TitleCourse = true } -- replaced through the menu on every pass
function M.search_again() blocks.search = true end

-- Returns the blocks replaced, the paths to keep and how many of them are rows of ours (not the description).
local function scan(menu_name)
    local replaced, paths, rows = 0, {}, 0
    local under = type(menu_name) == "string" and menu_name:match("^%S+ (/.+)$") or nil
    for _, block in ipairs(safe(FindAllOf, "EndTextBlock") or {}) do
        local n = replace(block) or 0
        replaced = replaced + n
        local short = n == 0 and safe(function() return block:GetFName():ToString() end) or nil
        if n > 0 or (under and short == "Txt_Info") then
            local name = safe(function() return block:GetFullName() end)
            local path = type(name) == "string" and name:match("^%S+ (/.+)$") or nil
            local leaf = path and path:match("([%w_]+)$") or ""
            if path and not OWN_TITLES[leaf] and (n > 0 or path:find(under, 1, true) == 1) then
                paths[#paths + 1] = path
                if n > 0 and leaf ~= "Txt_Info" then rows = rows + 1 end
            end
        end
    end
    return replaced, paths, rows
end

-- The kept blocks, looked up by path and replaced; one that is gone asks for a scan.
local function replace_kept()
    local replaced = 0
    for i = #blocks.paths, 1, -1 do
        local block = safe(StaticFindObject, blocks.paths[i])
        if valid(block) then
            replaced = replaced + (replace(block) or 0)
        else
            table.remove(blocks.paths, i)
            blocks.search = true
        end
    end
    return replaced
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
        return
    end
    pending.passes = pending.passes - 1
    local replaced = 0
    local info = safe(function() return menu.InfoWindow end)
    replaced = (replace(safe(function() return info.Txt_CourseTitle end)) or 0)
        + (replace(safe(function() return menu.Txt_TitleCourse end)) or 0)
    if since_scan >= SCAN_GAP then
        since_scan = 0
        local menu_name = safe(function() return menu:GetFullName() end)
        if blocks.search or blocks.menu ~= menu_name then
            local n, paths, rows = scan(menu_name)
            replaced = replaced + n
            -- Done only once a row of ours is found: the menu's Txt_Info is always kept, so it can't be the sign.
            blocks.menu, blocks.paths, blocks.search = menu_name, paths, rows == 0
        else
            replaced = replaced + replace_kept()
        end
    end
    if replaced > 0 then M.trace("text_apply", "replaced " .. replaced) end
    if pending.passes == 0 then pending.ref = nil end
end

return M
