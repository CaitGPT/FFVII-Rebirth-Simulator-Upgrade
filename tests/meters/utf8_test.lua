-- Names in the game's language (player report 2026-12-03, Japanese game): the panel's subtitle keeps every character
-- and stays valid UTF-8 however it is cut. Under a Windows code page Lua's %c, %s and %d also match bytes inside
-- katakana (ネ ends in 0x8D, ロ in 0xAD, ム in 0xA0, ン in 0xB3), so the view must not use them on names.
local view = require("meters_view")

local X, DOT = "\195\151", "\194\183"
local function valid(s) return type(s) == "string" and utf8.len(s) ~= nil end

-- Whole names: nothing dropped.
for _, name in ipairs({ "ネロ", "セフィロスＶＲ", "ギルガメッシュ", "ムーン", "ドラゴンム" }) do
    local s = view.subtitle({ active = true, setup = name, behaviour = "passive" })
    assert(s == name .. ", Passive", s)
end

-- Cut at every width: valid, within the room, and a cut name ends in "...".
local names = { "ネネネネネネネネネネネネネネネネネネネネネネネネ", "ムムムムムムムムムムムムムムムムムムムムムムムム",
                "ンンンンンンンンンンンンンンンンンンンンンンンン", "ロロロロロロロロロロロロロロロロロロロロロロロロ",
                "ギルガメッシュ " .. X .. "2, セフィロスＶＲ, バハムート改ム, アレクサンダーン" }
for _, name in ipairs(names) do
    for room = 4, 60 do
        local s = view.cut(name, room)
        assert(valid(s), ("cut(%q, %d) is not UTF-8"):format(name, room))
        assert(view.text_width(s) <= math.max(room, 3), ("cut(%q, %d) is %d wide"):format(name, room, view.text_width(s)))
    end
    local s = view.subtitle({ active = true, setup = name, behaviour = "aggressive" })
    assert(valid(s) and view.text_width(s) <= view.MAX_SUBTITLE, s)
end

-- A round keeps its number when the course name ends in a katakana whose last byte is a space to %s (ム) or a digit
-- to %d (ン).
for _, course in ipairs({ "ギルガメッシュの試練ム", "ギルガメッシュの試練ン", "ネネネネネネネネネネネネネネネネネネネネネネネネ" }) do
    local s = view.subtitle({ active = true, setup = course .. " " .. DOT .. " Round 1", mode = "round",
                              behaviour = "healing" })
    assert(valid(s), s)
    assert(s:sub(-#(" " .. DOT .. " Round 1, Healing")) == " " .. DOT .. " Round 1, Healing", s)
end
