-- Names in the game's language (player report 2026-12-03, Japanese game, "Summons and others"): every window's text
-- stays valid UTF-8 however it is cut (UE4SS 3.0.1 throws on anything else, past every pcall), and full-width
-- characters count two in a row's width.
package.loaded.ui_model = nil
local model = require("ui_model")

local function valid(s) return type(s) == "string" and utf8.len(s) ~= nil end

-- The cutters on their own.
assert(model.width("Titan") == 5)
assert(model.width("タイタン") == 8, model.width("タイタン"))
assert(model.width("Ifrit é") == 7) -- Latin accents are one each
assert(model.head_of("アレクサンダー", 5) == "アレ", model.head_of("アレクサンダー", 5))
assert(model.head_of("abcアレ", 4) == "abc")
for room = 4, 40 do
    for _, name in ipairs({ "アレクサンダー (Gilgamesh's trial)", "バーチャルセフィロス", "ギ・ランサー", "Elite Grenadier (Junon)",
                            "Crème brûlée Zu", "神羅兵・ジュノン配属精鋭隊員",
                            "ギチヌンムタゼタウル" }) do -- ム ends in byte 0xA0, a space to %s under a Windows code page
        local s = model.short(name, room)
        assert(valid(s), ("short(%q, %d) is not UTF-8"):format(name, room))
        assert(model.width(s) <= math.max(room, 3), ("short(%q, %d) is %d wide"):format(name, room, model.width(s)))
        local r = model.range_label(name, name)
        assert(valid(r) and model.width(r) <= model.ROW_CHARS, r)
    end
end
local rl = model.round_label({ number = 1, enemies = "ギルガメッシュ ×1, バーチャルセフィロス ×2, アレクサンダー, フェニックス" })
assert(valid(rl) and model.width(rl) <= model.ROW_CHARS, rl)

-- Every window of the opponent lists, katakana names of many lengths in every kind, on the plain arena and on a small
-- stage (rows marked "(larger stage)").
local KATA = {}
for cp = 0x30A2, 0x30F3 do KATA[#KATA + 1] = utf8.char(cp) end
local seed = 7
local function rand(n) seed = (seed * 1103515245 + 12345) % 2147483648; return seed % n + 1 end
local KINDS = { "Humans", "Machines", "Beasts", "Anomalies", "Summons and others" }
local SIZES = { 24, 5, 141, 18, 18 } -- 1.0.2's catalogue
local opponents = {}
for kind, n in ipairs(SIZES) do
    for i = 1, n do
        local t = {}
        for _ = 1, 2 + rand(12) do t[#t + 1] = KATA[rand(#KATA)] end
        local name = table.concat(t) .. (i % 4 == 0 and " (Gilgamesh's trial)" or "")
        opponents[#opponents + 1] = { id = kind .. "_" .. i, name = name, kind = kind, kind_name = KINDS[kind],
                                      needs_m = 10 + rand(20) }
    end
end
table.sort(opponents, function(a, b) if a.kind ~= b.kind then return a.kind < b.kind end return a.name < b.name end)
for _, room in ipairs({ false, 13 }) do
    local lists = { opponents = opponents, behaviours = { { id = "passive", name = "Passive" } },
                    difficulties = { { id = "normal", name = "Normal" } }, max_count = 3,
                    stage_name = room and "Small" or nil, room_m = room or nil }
    local state = { active = true, opponent = opponents[1].id, count = 1, behaviour = "passive", difficulty = "normal",
                    stage_name = room and "Small" or nil, room_m = room or nil, needs_m = room and 0 or nil }
    local probe = model.new(lists, state)
    local checked = 0
    local function check(w)
        assert(valid(w.body), w.screen .. " body")
        for _, o in ipairs(w.options) do
            assert(valid(o), w.screen .. ": a row is not UTF-8: "
                .. o:gsub("[\128-\255]", function(c) return ("<%02X>"):format(c:byte()) end))
            -- The names window shows a name whole unless it is marked (as in English); every other row is cut to fit.
            if w.screen ~= "names" or o:sub(-#model.MARK) == model.MARK then
                assert(model.width(o) <= model.ROW_CHARS, w.screen .. ": " .. o .. " is " .. model.width(o) .. " wide")
            end
            checked = checked + 1
        end
    end
    for kind = 1, #probe.sections do
        local m = model.new(lists, state)
        m:choose(m:index("opponent") - 1); check(m:window())
        m:choose(kind - 1); check(m:window())
        if m.screen == "ranges" then
            for r = 1, #m:ranges(m.sections[kind]) do
                m:choose(r - 1); check(m:window())
                m:choose(nil); check(m:window())
            end
        end
    end
    assert(checked > 200, checked)
end
