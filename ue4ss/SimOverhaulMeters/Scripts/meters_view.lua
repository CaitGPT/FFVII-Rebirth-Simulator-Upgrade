-- What the panel shows, as a plain table (tested offline); meters_overlay.lua draws it. Training Dummy's panel
-- (course header, timer, key hints, member rows with bars) and Battle Meters' (character colours, Unattributed,
-- MP rows), as one.
local controls = require("meters_controls")
local text = require("meters_text")

local M = {}

M.MAX_ROWS = 5                 -- a party of four at most, plus Unattributed
M.MAX_SUBTITLE = 44            -- Latin characters (a full-width one counts two); longer setups are cut with "..."
-- Fitting other languages than English to the panel's fixed columns (1.0.6; English is never cut or narrowed, as
-- before). Widths in the panel's 1920x1080 units at a font size, as measured in the game (2026-12-03, Japanese,
-- evidence epic-103-ja/7-meters-subtitle-zoom.png): a Latin character about 0.6 of the size (Roboto), a full-width one
-- about 1.85 (the engine's CJK fallback draws kana wider than an em). The overlay narrows a text that is still too wide
-- for its column down to SQUEEZE of its width; what would need more is cut here, at whole characters.
M.LATIN_EM, M.WIDE_EM = 0.6, 1.85
M.SQUEEZE = 0.8
-- The columns (meters_overlay.lua): { font size, width }.
M.SLOTS = { tab = { 16, 90 }, subtitle = { 13, 368 }, wave = { 13, 368 }, unit = { 14, 202 }, stat = { 15, 250 },
            head_name = { 12, 150 }, head_rate = { 12, 92 }, head_total = { 12, 110 }, name = { 15, 150 },
            line = { 12, 368 } }

-- Battle Meters' colours, in its order (meter_view.lua). Black Tifa is drawn with an edge.
M.CHARACTERS = {
    { name = "Cloud", color = { R = 1.00, G = 0.85, B = 0.10, A = 1 } },
    { name = "Barret", color = { R = 0.10, G = 0.65, B = 0.20, A = 1 } },
    { name = "Tifa", color = { R = 0, G = 0, B = 0, A = 1 } },
    { name = "Aerith", color = { R = 1.00, G = 0.45, B = 0.72, A = 1 } },
    { name = "Red XIII", color = { R = 0.85, G = 0.08, B = 0.08, A = 1 } },
    { name = "Yuffie", color = { R = 0.10, G = 0.35, B = 1.00, A = 1 } },
    { name = "Cait Sith", color = { R = 1, G = 1, B = 1, A = 1 } },
    { name = "Zack", color = { R = 0.40, G = 0.95, B = 1.00, A = 1 } },
    { name = "Sephiroth", color = { R = 0.60, G = 0.30, B = 0.90, A = 1 } },
    { name = "Vincent", color = { R = 0.45, G = 0.05, B = 0.15, A = 1 } },
    { name = "Cid", color = { R = 1.00, G = 0.55, B = 0.10, A = 1 } },
}
M.OTHER = { R = 0.55, G = 0.60, B = 0.65, A = 1 }
M.UNATTRIBUTED = "Unattributed"
local COLOR = {}
for _, c in ipairs(M.CHARACTERS) do COLOR[c.name] = c.color end

-- Words by name in meters_text (the game's language; English as before).
local BIGGEST = { damage = "biggest_damage", taken = "biggest_taken", heal = "biggest_heal" }
local UNIT = { damage = "unit_damage", taken = "unit_taken", heal = "unit_heal" }
local BEHAVIOUR = { passive = "passive", aggressive = "aggressive", healing = "healing" }
local TAB = { damage = "tab_damage", taken = "tab_taken", heal = "tab_heal" }

function M.format_number(value)
    local text = tostring(math.floor((value or 0) + 0.5))
    local grouped = text:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    return (grouped:gsub("^,", ""))
end

function M.format_time(seconds)
    local whole = math.floor(seconds or 0)
    if whole >= 3600 then
        return string.format("%d:%02d:%02d", math.floor(whole / 3600), math.floor(whole / 60) % 60, whole % 60)
    end
    return string.format("%d:%02d", math.floor(whole / 60), whole % 60)
end

-- Text as UTF-8 (opponent names come in the game's language): control characters out, and bytes that aren't UTF-8
-- dropped, so the text can be measured and cut by characters. Patterns on such text name their bytes and never use
-- %c, %s, %S, %d, %p, %a or %w: under a Windows code page those classes also match bytes inside multi-byte characters
-- (%c the 0x8D of ネ, %s the 0xA0 of ム, %d the 0xB3 of ン), and a strip or cut there breaks the character.
local function clean(text)
    text = tostring(text or ""):gsub("[%z\1-\31\127]", "")
    if utf8.len(text) then return text end
    local good = {}
    local i = 1
    while i <= #text do
        local c = text:byte(i)
        local n = c < 0x80 and 1 or c >= 0xF0 and 4 or c >= 0xE0 and 3 or c >= 0xC2 and 2 or 0
        local piece = n > 0 and text:sub(i, i + n - 1) or ""
        if n > 0 and #piece == n and utf8.len(piece) then good[#good + 1] = piece; i = i + n else i = i + 1 end
    end
    return table.concat(good)
end

-- Width in the panel, in Latin characters: CJK and other full-width characters take two.
local function wide(cp) return cp >= 0x1100 and (cp <= 0x115F or (cp >= 0x2E80 and cp <= 0xA4CF)
    or (cp >= 0xAC00 and cp <= 0xD7A3) or (cp >= 0xF900 and cp <= 0xFAFF) or (cp >= 0xFE30 and cp <= 0xFE4F)
    or (cp >= 0xFF00 and cp <= 0xFF60) or (cp >= 0xFFE0 and cp <= 0xFFE6)) end
function M.text_width(text)
    local w = 0
    for _, cp in utf8.codes(text) do w = w + (wide(cp) and 2 or 1) end
    return w
end

-- Cut to a width, whole characters only, with "..." when anything was cut.
function M.cut(text, room)
    if M.text_width(text) <= room then return text end
    local w, last = 0, 0
    for p, cp in utf8.codes(text) do
        local cw = wide(cp) and 2 or 1
        if w + cw > room - 3 then break end
        w, last = w + cw, utf8.offset(text, 2, p) - 1
    end
    return (text:sub(1, last):gsub("[ \t,]+$", "")) .. "..."
end

-- Text that fits a column of `room` Latin characters: cut in every language but English, which is never cut.
-- A text's width in the panel at a font size (rough).
function M.panel_width(value, size)
    value = tostring(value or "")
    if not utf8.len(value) then return #value * M.LATIN_EM * size end
    local w = 0
    for _, cp in utf8.codes(value) do w = w + (wide(cp) and M.WIDE_EM or M.LATIN_EM) end
    return w * size
end

-- Cut to a width in the panel, whole characters only, with "..." when anything was cut.
function M.cut_px(value, size, px)
    if M.panel_width(value, size) <= px then return value end
    local room = px - M.panel_width("...", size)
    local w, last = 0, 0
    for p, cp in utf8.codes(value) do
        local cw = (wide(cp) and M.WIDE_EM or M.LATIN_EM) * size
        if w + cw > room then break end
        w, last = w + cw, utf8.offset(value, 2, p) - 1
    end
    return (value:sub(1, last):gsub("[ \t,]+$", "")) .. "..."
end

-- A text for a column (M.SLOTS): in every language but English, cut to what the overlay can narrow into it.
local function fit(value, slot)
    if value == nil or text.english() then return value end
    local s = M.SLOTS[slot]
    return M.cut_px(value, s[1], s[2] / M.SQUEEZE)
end
M.fit = fit

-- "Bomb ×3, Passive", "Tonberry King, Mindflayer, Bomb, Aggressive", "Brutal: … · Round 1, Healing": Custom Training's
-- own words for the setup (state().setup: a group's members, copies as "×N", a round by its course), cut to fit, never
-- the behaviour. Without them (an older Custom Training) the first opponent and the count.
function M.subtitle(course)
    if not course or course.active ~= true then return text.t("custom_training") end
    local tail = BEHAVIOUR[course.behaviour] and text.t("behaviour_tail", { b = text.t(BEHAVIOUR[course.behaviour]) }) or ""
    local name = clean(course.setup)
    if name == "" then
        name = clean(course.name)
        local count = tonumber(course.count)
        if name ~= "" and count and count > 1 then name = name .. " ×" .. count end
    end
    if name == "" then return text.t("custom_training") .. tail end
    -- A round keeps its number ("… · Round 1", Custom Training's words): the course name is what gets cut.
    local head, round = name:match("^(.-)([ \t]*\194\183[ \t]*[^ \t]+[ \t]+[0-9]+)$")
    if head and head ~= "" then tail = round .. tail; name = head end
    if text.english() then return M.cut(name, M.MAX_SUBTITLE - M.text_width(tail)) .. tail end
    -- Other languages by the panel's widths (a Japanese name is much wider than its count of characters suggests).
    local size, px = M.SLOTS.subtitle[1], M.SLOTS.subtitle[2]
    return M.cut_px(name, size, px - M.panel_width(tail, size)) .. tail
end

-- "Wave 3   Last clear 1:23": Custom Training's waves, nil without them. Only Aggressive has real conditions (owner,
-- 2026-11-21: enemies die and stay dead until a respawn); elsewhere enemies refill, so the line shows only once a wave
-- has really been cleared.
function M.wave(course)
    local wave = course and course.active == true and tonumber(course.wave)
    if not wave or wave < 1 then return nil end   -- 0: the first spawn is still coming
    local clear = tonumber(course.last_clear)
    if course.behaviour ~= "aggressive" and not clear then return nil end
    local line = text.t("wave", { n = string.format("%d", wave) })
        .. (clear and ("   " .. text.t("last_clear", { time = M.format_time(clear) })) or "")
    return fit(line, "wave")
end

-- The rows: the party in battle-slot order (everyone, at 0 too), then anyone else credited, then Unattributed.
local function rows_of(kind, k, party, elapsed)
    local rows, listed = {}, {}
    local function add(name, amount)
        if #rows >= M.MAX_ROWS or listed[name] then return end
        listed[name] = true
        amount = amount or 0
        -- name: the key (English for the party); label: what the panel shows, in the game's language.
        rows[#rows + 1] = { name = name, label = fit(text.character(name, M.UNATTRIBUTED), "name"),
            color = COLOR[name] or M.OTHER, total = M.format_number(amount),
            rate = M.format_number(elapsed > 0 and amount / math.max(elapsed, 1) or 0),
            share = k.total > 0 and amount / k.total or 0, amount = amount }
    end
    local by = k.by_source or {}
    for _, name in ipairs(party or {}) do add(name, by[name]) end
    local others = {}
    for name in pairs(by) do if not listed[name] and name ~= M.UNATTRIBUTED then others[#others + 1] = name end end
    table.sort(others)
    for _, name in ipairs(others) do add(name, by[name]) end
    if (by[M.UNATTRIBUTED] or 0) >= 0.5 then add(M.UNATTRIBUTED, by[M.UNATTRIBUTED]) end
    return rows
end

-- What the rows can't say yet, as a short note under them.
local function note_of(kind, k, snapshot)
    if kind == "damage" and not k.attributed then
        return k.total > 0 and fit(text.t("note_native"), "line") or nil
    end
    if kind == "heal" and not k.attributed then return fit(text.t("note_heal"), "line") end
    return nil
end

-- snapshot: meters_tracker's; meter: "damage" | "taken" | "heal"; course: Custom Training's state; settings: the
-- panel's. Returns the view.
function M.build(snapshot, meter, course, settings)
    local k = snapshot.kinds[meter]
    local elapsed = snapshot.elapsed or 0
    local tabs = {}
    for _, m in ipairs(controls.METERS) do
        tabs[#tabs + 1] = { text = fit(text.t(TAB[m]), "tab"), current = m == meter }
    end
    local function label(name, values) return fit(text.t(name, values), "stat") end
    local stats = {
        { label("last_seconds", { n = string.format("%d", settings.window or 5) }), M.format_number(k.recent) },
        { label("total"), M.format_number(k.total) },
        { label(BIGGEST[meter]), M.format_number(k.biggest) },
    }
    if meter == "taken" then
        stats[#stats + 1] = { label("dealt_per_second"), M.format_number(snapshot.kinds.damage.average) }
    elseif meter == "heal" then
        local mp = snapshot.kinds.mp and snapshot.kinds.mp.total or 0
        stats[#stats + 1] = { label("mp_spent"), M.format_number(mp) }
        stats[#stats + 1] = { label("heal_per_mp"), mp > 0 and M.format_number(k.total / mp) or "-" }
    end
    local show_rows = meter ~= "damage" or k.attributed == true
    local rows = show_rows and rows_of(meter, k, snapshot.party, elapsed) or {}
    return {
        tabs = tabs,
        timer = M.format_time(elapsed),
        subtitle = M.subtitle(course),
        wave = M.wave(course),
        unit = fit(text.t(UNIT[meter]), "unit"),
        value = M.format_number(k.average),
        stats = stats,
        rows = rows,
        note = note_of(meter, k, snapshot),
        hint = fit(text.t("hint", { next = settings.next_key, clear = settings.clear_key, stagger = settings.stagger_key,
            toggle = settings.toggle_key }), "line"),
        pad_hint = fit(text.t("pad_hint"), "line"),
        -- Narrow texts wider than their column (not in English).
        squeeze = not text.english(),
        -- The rows' column heads.
        heads = { name = fit(text.t("head_name"), "head_name"), rate = fit(text.t("head_rate"), "head_rate"),
                  total = fit(text.t("head_total"), "head_total") },
    }
end

return M
