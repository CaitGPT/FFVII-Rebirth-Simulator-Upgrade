-- The meters panel in the game's text language (1.0.6): a fake game answering in Japanese, then in English. English
-- must be exactly as before (and never fetched); Japanese comes from the game's keys where it has a word, else ours,
-- and every text fits its column (cut by the panel's widths, or narrowed by the overlay down to SQUEEZE).
local su_lang = require("su_lang")
local JA = {
    ["$menu_pause_0007_0001"] = "はい",
    ["$menu_shop_0010_0004"] = "合計",
    ["$menu_mainmenu_0014_0003"] = "消費MP",
    ["$menu_options_extra_date_0007"] = "その他",
    ["$menu_partyname_0000_0000"] = "クラウド",
    ["$menu_partyname_0006_0000"] = "ケット・シー",
    ["$menu_partyname_0007_0000"] = "ザックス",
    ["$menu_partyname_0009_0000"] = "ヴィンセント",
}
local asked = {}
local function japanese(key) asked[#asked + 1] = key; return JA[key] end
local function english(key) asked[#asked + 1] = key; return key == "$menu_pause_0007_0001" and "Yes" or ("EN " .. key) end

local view = require("meters_view")
local controls = require("meters_controls")
local settings = controls.parse("")
local function snapshot(kinds, party)
    local s = { elapsed = 10, party = party or { "Cloud", "Zack" }, kinds = {} }
    for _, kind in ipairs({ "damage", "taken", "heal", "mp" }) do
        s.kinds[kind] = { average = 0, recent = 0, total = 0, biggest = 0, by_source = {}, attributed = kind ~= "damage" }
    end
    for kind, v in pairs(kinds or {}) do for k2, x in pairs(v) do s.kinds[kind][k2] = x end end
    return s
end
local course = { active = true, setup = "オーディン", behaviour = "passive" }
local full = snapshot({ damage = { total = 1000, attributed = true, by_source = { Cloud = 600, Vincent = 300,
    ["Cait Sith"] = 50, Unattributed = 50 } }, mp = { total = 10 } }, { "Cloud", "Vincent", "Cait Sith", "Zack" })

-- Japanese.
su_lang.configure({ lookup = japanese, log = function() end })
local v = view.build(full, "damage", course, settings)
assert(v.tabs[1].text == "与ダメ" and v.tabs[2].text == "被ダメ" and v.tabs[3].text == "回復", v.tabs[1].text)
assert(v.subtitle == "オーディン、攻撃しない", v.subtitle)
assert(v.unit == "秒間与ダメージ" and v.stats[1][1] == "直近5秒" and v.stats[2][1] == "合計" and v.stats[3][1] == "最大与ダメージ")
assert(v.heads.name == "メンバー別", v.heads.name)
assert(v.heads.rate == "秒間" and v.heads.total == "合計")
-- Rows: the game's names for the party, ours for Unattributed; the English names stay the keys.
assert(v.rows[1].name == "Cloud" and v.rows[1].label == "クラウド", v.rows[1].label)
assert(v.rows[2].name == "Vincent" and v.rows[2].label == "ヴィンセント")
assert(v.rows[3].label == "ケット・シー" and v.rows[4].label == "ザックス" and v.rows[5].label == "その他", v.rows[5].label)
assert(v.rows[1].color == view.CHARACTERS[1].color, "colours still by the English name")
assert(v.hint == "F9 切替  F5 クリア  F6 バースト  F8 非表示", v.hint)
assert(v.pad_hint:find("LB+RB", 1, true) and v.squeeze == true)
v = view.build(full, "heal", course, settings)
assert(v.stats[4][1] == "消費MP" and v.stats[5][1] == "MP1あたりの回復量" and v.unit == "秒間回復量", v.stats[4][1])
v = view.build(snapshot({ damage = { total = 5, attributed = false } }), "damage", course, settings)
assert(v.note == "メンバー別にはネイティブヘルパーが必要", v.note)
assert(view.wave({ active = true, behaviour = "aggressive", wave = 3, last_clear = 83 }) == "ウェーブ3   前回のクリア 1:23")
assert(view.subtitle(nil) == "カスタムトレーニング")
-- A long setup: cut by the panel's widths, whole characters, the behaviour kept.
local long = view.subtitle({ active = true, setup = string.rep("トンベリ", 6), behaviour = "aggressive" })
assert(utf8.len(long) and long:find("%.%.%.、攻撃する$") and view.panel_width(long, 13) <= 368, long)
-- A round keeps the game's round word ("· BATTLE 2"), the course name is cut.
local round = view.subtitle({ active = true, setup = "【討伐解析】コレル：突き刺し注意報 · BATTLE 2", behaviour = "aggressive" })
assert(round:find("%.%.%. · BATTLE 2、攻撃する$") and view.panel_width(round, 13) <= 368, round)

-- Every Japanese text fits its column, at most narrowed to SQUEEZE (the overlay's columns, meters_view.SLOTS).
local function fits(text, slot)
    local s = view.SLOTS[slot]
    return view.panel_width(text, s[1]) * view.SQUEEZE <= s[2] + 0.01, text
end
for _, meter in ipairs(controls.METERS) do
    v = view.build(full, meter, course, settings)
    for _, t in ipairs(v.tabs) do assert(fits(t.text, "tab")) end
    for _, st in ipairs(v.stats) do assert(fits(st[1], "stat")) end
    for _, r in ipairs(v.rows) do assert(fits(r.label, "name")) end
    assert(fits(v.unit, "unit") and fits(v.hint, "line") and fits(v.pad_hint, "line") and fits(v.subtitle, "subtitle"))
    assert(fits(v.heads.name, "head_name") and fits(v.heads.rate, "head_rate") and fits(v.heads.total, "head_total"))
end
for _, t in ipairs({ "与ダメ", "被ダメ", "回復" }) do
    assert(view.panel_width(t, 16) <= 90 + 0.01 or view.panel_width(t, 16) * view.SQUEEZE <= 90, t)
end
-- Never a broken character from a cut.
assert(utf8.len(view.cut_px(string.rep("ヴィンセント", 3), 15, 150)))

-- English: as before 1.0.6, and the game is asked nothing but its language.
asked = {}
su_lang.configure({ lookup = english, log = function() end })
v = view.build(full, "damage", course, settings)
assert(v.tabs[1].text == "Damage" and v.tabs[2].text == "Tanking" and v.tabs[3].text == "Healing")
assert(v.subtitle == "オーディン, Passive" and v.unit == "Damage per second" and v.stats[2][1] == "Total")
assert(v.rows[1].label == "Cloud" and v.rows[5].label == "Unattributed" and v.squeeze == false)
assert(v.heads.name == "By character" and v.heads.rate == "per sec" and v.heads.total == "total")
assert(v.hint == "F9 Meter   F5 Clear   F6 Stagger   F8 Hide" and v.pad_hint == "Pad: LB+RB, then Meters")
v = view.build(full, "heal", course, settings)
assert(v.stats[4][1] == "MP spent" and v.stats[5][1] == "Healing per MP")
assert(view.wave({ active = true, behaviour = "aggressive", wave = 3, last_clear = 83 }) == "Wave 3   Last clear 1:23")
for _, key in ipairs(asked) do assert(key == "$menu_pause_0007_0001", "English fetched " .. key) end

-- Forced in settings.txt (ui_language = en): English even in a Japanese game.
su_lang.configure({ lookup = japanese, force = "en", log = function() end })
assert(view.build(full, "damage", course, settings).tabs[1].text == "Damage")
assert(su_lang.setting("# x\nui_language = ja\n") == "ja" and su_lang.setting("ui_menu_key = F7\n") == nil)
su_lang.configure(nil)
