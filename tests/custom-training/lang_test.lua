-- Custom Training's own words in the game's text language (1.0.6): the course's title and description, the tags after
-- a few names, the setup's joins and the wave-cleared notice. A fake game answers in Japanese, then in English, which
-- must be exactly as before and never fetched.
local su_lang = require("su_lang")
local JA = {
    ["$menu_pause_0007_0001"] = "はい",
    ["$menu_options_0002_0012"] = "HARD",
    ["$menu_Colosseum_SystemWord_BattleRoundCount"] = "BATTLE <count=0>",
    ["$en_Vice_Standard"] = "バグラー",
    ["$en_Gilgamesh_Standard"] = "ギルガメッシュ",
    ["$en_Titan_Standard"] = "タイタン",
    ["$menu_Colosseum_CourseTitle_COL_A"] = "【討伐解析】コレル：突き刺し注意報",
}
local asked = {}
local function japanese(key) asked[#asked + 1] = key; return JA[key] end
local function english(key) asked[#asked + 1] = key; return key == "$menu_pause_0007_0001" and "Yes" or nil end

local session_module = require("ct_session")
local course_text = require("ct_course_text")
local words = require("ct_text")

local function session(lookup)
    return setmetatable({ names = {}, game = { lookup = lookup }, by_id = {
        axe = { id = "axe", label = "$en_Vice_Standard", name = "Bandit", tag = "Axe" },
        gil = { id = "gil", label = "$en_Gilgamesh_Standard", name = "Gilgamesh", tag = "Hard" },
        titan = { id = "titan", label = "$en_Titan_Standard", name = "Titan", tag = "Gilgamesh's trial" },
    } }, { __index = session_module })
end
local round = { course = { id = "COL_A", label = "$menu_Colosseum_CourseTitle_COL_A", name = "Corel Battle Intel" },
                round = { number = 2 } }

-- Japanese.
su_lang.configure({ lookup = japanese, log = function() end })
local s = session(japanese)
assert(s:name(s.by_id.axe) == "バグラー (斧)", s:name(s.by_id.axe))
assert(s:name(s.by_id.gil) == "ギルガメッシュ (HARD)" and s:name(s.by_id.titan) == "タイタン (ギルガメッシュの試練)")
assert(s:enemies_text({ { as = "axe", count = 2 }, { as = "titan", count = 1 } }) == "バグラー (斧) ×2、タイタン (ギルガメッシュの試練)")
assert(s:round_name(round) == "【討伐解析】コレル：突き刺し注意報 · BATTLE 2", s:round_name(round))
local notice = words.t("cleared", { time = "1:23", key = "F4" })
assert(notice == "ウェーブクリア（1:23）。F4またはメニュー（LB+RB）の「敵を再出現」で同じ戦闘をもう一度。", notice)
-- The course in the simulator's list: our title and description, and the title still known as ours.
local title = course_text.text("Custom", "title")
assert(title == "カスタムトレーニング" and utf8.len(course_text.text("Custom", "flavor")) <= 118)
assert(course_text.mode_of("$menu_Colosseum_CourseTitle_COL99_SimOverhaul_CT_Custom") == "Custom")
assert(course_text.mode_of("Custom Training") == "Custom", "the English title is always known")
-- The game's round word is used only when it is usable: a text without <count=0> falls back to English.
JA["$menu_Colosseum_SystemWord_BattleRoundCount"] = "BATTLE"
su_lang.configure({ lookup = japanese, log = function() end })
assert(session(japanese):round_name(round):find(" · Round 2$"))

-- English: exactly as before, and the game is asked nothing but its language (names are looked up as before).
asked = {}
su_lang.configure({ lookup = english, log = function() end })
local en_lookup = function(key) return ({ ["$en_Vice_Standard"] = "Bandit", ["$en_Titan_Standard"] = "Titan",
    ["$menu_Colosseum_CourseTitle_COL_A"] = "Corel Battle Intel: Oh, Skewer It" })[key] end
s = session(en_lookup)
assert(s:name(s.by_id.axe) == "Bandit (Axe)" and s:name(s.by_id.titan) == "Titan (Gilgamesh's trial)")
assert(s:enemies_text({ { as = "axe", count = 2 }, { as = "titan", count = 1 } }) == "Bandit (Axe) ×2, Titan (Gilgamesh's trial)")
assert(s:round_name(round) == "Corel Battle Intel: Oh, Skewer It · Round 2")
assert(words.t("cleared", { time = "1:23", key = "F4" })
    == "Wave cleared in 1:23. F4 or Respawn in the menu (LB+RB) for the same fight.")
assert(course_text.text("Custom", "title") == "Custom Training")
assert(course_text.text("Custom", "flavor") == course_text.NAMES.Custom.flavor)
for _, key in ipairs(asked) do assert(key == "$menu_pause_0007_0001", "English fetched " .. key) end
su_lang.configure(nil)
