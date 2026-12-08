-- The stage picker in the game's text language (1.0.6): the game's place names where it has one, ours otherwise.
-- English must be exactly as before (the stages' English names, which are also their keys) and never fetched.
local su_lang = require("su_lang")
local rules = require("stages.rules")
local catalogue = require("stages.data")
local text = require("stages.text")

local JA = {
    ["$menu_pause_0007_0001"] = "はい",
    ["$map1200"] = "グラスランドエリア",
    ["$map3110"] = "古代種の神殿",
    ["$menu_map_report_page_battlesimulator"] = "バトルシミュレーター",
}
local asked = {}
local function japanese(key) asked[#asked + 1] = key; return JA[key] end
local function english(key) asked[#asked + 1] = key; return key == "$menu_pause_0007_0001" and "Yes" or ("EN " .. key) end

-- Every stage has its words, under its id, with its English name exactly as the data's.
local seen = 0
for _, stage in ipairs(catalogue.stages) do
    local entry = text.entry(stage.id)
    assert(entry, "no words for " .. stage.id)
    assert(entry.en == stage.name, stage.id .. ": " .. tostring(entry.en) .. " ~= " .. stage.name)
    assert(text.entry(stage.name) == entry and entry.ja and utf8.len(entry.ja))
    seen = seen + 1
end
local count = 0
for _ in pairs(text.STAGES) do count = count + 1 end
assert(count == seen, "words for a stage that isn't in the data")

local vanilla = { id = rules.VANILLA, name = "Combat Simulator" }
local grass = { id = "grasslands", name = "Grasslands" }
local space = { id = "space_rock", name = "Edge of Creation" }
local replay = { id = "red_dragon", name = "Replay: Temple of the Ancients", replay = true }

-- Japanese.
su_lang.configure({ lookup = japanese, log = function() end })
assert(text.t("prompt") == "ステージを選択してください")
assert(text.option(vanilla, rules.VANILLA) == "バトルシミュレーター")
assert(text.option(grass, rules.VANILLA) == "グラスランドエリア", text.option(grass, rules.VANILLA))
assert(text.option(space, rules.VANILLA) == "世界の果て")
assert(text.option(replay, rules.VANILLA) == "前回: 古代種の神殿", text.option(replay, rules.VANILLA))
assert(text.stage_name("Junon") == "ジュノン", "the fallback when the game has no answer")
assert(text.stage_name("Somewhere new") == "Somewhere new" and text.option({ id = "x", name = "X" }, rules.VANILLA) == "X")

-- English: as before, and the game is asked nothing but its language.
asked = {}
su_lang.configure({ lookup = english, log = function() end })
assert(text.t("prompt") == "Choose a stage")
assert(text.option(vanilla, rules.VANILLA) == "Combat Simulator" and text.option(grass, rules.VANILLA) == "Grasslands")
assert(text.option(replay, rules.VANILLA) == "Replay: Temple of the Ancients")
assert(text.stage_name("grasslands") == "Grasslands" and text.stage_name("Corel Desert") == "Corel Desert")
for _, key in ipairs(asked) do assert(key == "$menu_pause_0007_0001", "English fetched " .. key) end
su_lang.configure(nil)
