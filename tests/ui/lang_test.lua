-- The menu in the game's text language (1.0.4): the language asked of the game, the game's own words by key, our
-- Japanese where the game has none, English unchanged, and every Japanese window valid UTF-8 that fits its rows.
for _, m in ipairs({ "ui_text", "ui_model", "ui_menu", "ui_keys" }) do package.loaded[m] = nil end
local text = require("ui_text")
local model = require("ui_model")
local menu_module = require("ui_menu")
local keys = require("ui_keys")

local function valid(s) return type(s) == "string" and utf8.len(s) ~= nil end

-- The language, from the game's "Yes" (the fight Pause menu's).
assert(text.PROBE == "$menu_pause_0007_0001")
assert(text.classify("はい") == "ja" and text.classify("Yes") == "en" and text.classify("Oui") == "fr")
assert(text.classify("Ja") == "de" and text.classify("S\195\172") == "it" and text.classify("S\195\173") == "es")
assert(text.classify("S\195\173.") == "es", "Spain's Yes ends with a full stop")
assert(text.classify("Sim") == "pt" and text.classify("예") == "ko" and text.classify("是") == "zh")
assert(text.classify("Da") == "other" and text.classify(nil) == nil and text.classify("") == nil)
assert(text.classify("\227\129") == nil, "cut UTF-8 is no answer")
assert(text.detect(nil) == nil and text.detect(function() return nil end) == nil)
assert(text.detect(function() error("no game") end) == nil)
assert(text.detect(function(k) return k == text.PROBE and "はい" or nil end) == "ja")

-- Game text made a word: the button tag and spaces go; markup, other lines, cut characters or a long text don't pass.
assert(text.clean("<button=cancel> 戻る") == "戻る" and text.clean("<button=cancel>\227\128\128戻る") == "戻る")
assert(text.clean(" Back ") == "Back" and text.clean("<color=orange>X</color>") == nil and text.clean("a\nb") == nil)
assert(text.clean("戻\227\130") == nil and text.clean("") == nil and text.clean(nil) == nil)
assert(text.clean("Round<nbsp><count=0>", nil, true) == "Round <count=0>", "a no-break space is a space")
assert(text.clean("<count=0>", nil, true) == nil and text.clean("BATTLE", nil, true) == nil, "a template needs its number and words")
assert(text.clean(string.rep("長", 13)) == nil and text.clean(string.rep("長", 12)) == string.rep("長", 12))

-- English never asks the game: the words as shipped.
local asked = 0
local en = text.new("en", function() asked = asked + 1; return "X" end)
assert(en:word("difficulty") == "Difficulty" and en:word("back") == "Back" and en:kind(5, "Summons and others") == "Summons and others")
assert(en:kind(7) == "Kind 7" and en:tab(1, "Summon Entities") == "Summon Entities" and en:round_n(3) == "Round 3")
assert(en:rounds(1, 12) == "Rounds 1 - 12" and en:too_big("Junon") == "Needs a larger stage than Junon")
assert(en:at_most(1, "Titan") == "At most 1 Titan at a time" and en:cant_beside("Zu", "Titan") == "Zu can't fight beside Titan")
assert(asked == 0, "English never looks a word up")

-- Every Japanese word of ours fits a row (about 30 half-width; full-width counts two), and each entry says where it
-- comes from: a game key, or ours.
for name, w in pairs(text.WORDS) do
    assert(w.en and w.ja, name)
    assert(w.key or w.ours, name .. ": a game key or ours")
    assert(valid(w.ja) and text.width(w.ja) <= 30, name .. " is " .. text.width(w.ja) .. " wide")
end

-- The game's Japanese, as a fake lookup: the vanilla Japanese resident table's text for these keys (machines left out,
-- to show our fallback).
local JA = { ["$menu_pause_0007_0001"] = "はい", ["$minigame_soldierformation_Level"] = "難易度",
    ["$menu_options_0002_0010"] = "EASY", ["$menu_options_0002_0011"] = "NORMAL", ["$menu_options_0002_0012"] = "HARD",
    ["$menu_options_0002_0034"] = "ADVANCED", ["$menu_options_0002_0020"] = "表示しない",
    ["$menu_options_gameplay_areamap_navi_type_none"] = "なし", ["$menu_button_guide_00_120_000"] = "<button=decide> 決定",
    ["$sys_confirm_window_cancel_button"] = "キャンセル", ["$menu_button_guide_00_130_001"] = "<button=cancel> 戻る",
    ["$menu_Libra_0010_0000"] = "人間", ["$menu_Libra_0010_0002"] = "生物", ["$menu_Colosseum_group_vr_01"] = "召喚獣",
    ["$menu_Colosseum_group_NIBLSvr_01"] = "基礎試験", ["$menu_Colosseum_SystemWord_BattleRoundCount"] = "BATTLE <count=0>" }
local looked = {}
local function lookup(k) looked[k] = (looked[k] or 0) + 1; return JA[k] end

local lists = {
    opponents = {
        { id = "o1", name = "バンディット", kind = 1, kind_name = "Humans" },
        { id = "o2", name = "ズー", kind = 3, kind_name = "Beasts" },
        { id = "o3", name = "タイタン", kind = 5, kind_name = "Summons and others", max_count = 1 },
    },
    behaviours = { { id = "passive", name = "Passive" }, { id = "aggressive", name = "Aggressive" }, { id = "healing", name = "Healing" } },
    difficulties = { { id = "easy", name = "Easy" }, { id = "normal", name = "Normal" }, { id = "dynamic", name = "Dynamic" },
                     { id = "hard", name = "Hard" } },
    max_count = 3, group_max = 3, conflicts = { { "o1", "o2" } },
    courses = {
        { id = "c1", tab = 1, tab_name = "Summon Entities", name = "召喚獣バトル: タイタン", rounds = {
            { id = "c1r1", number = 1, name = "Round 1", enemies = "タイタン" } } },
        { id = "c2", tab = 8, tab_name = "Shinra Manor: Preliminary Trials", name = "予備試験1", rounds = {
            { id = "c2r1", number = 1, name = "Round 1", enemies = "ズー ×2" } } },
    },
}
local state = { active = true, group = { "o2" }, behaviour = "healing", difficulty = "dynamic", wave = 1,
                cleared = true, cleared_in_s = 83, stage_name = "Junon", room_m = 40, needs_m = 12 }
local ja = text.new("ja", lookup)
local m = model.new(lists, state, { meter = "damage", visible = false }, { respawn = true, text = ja })
local w = m:window()
assert(w.body == "カスタムトレーニング\nウェーブクリア: 1:23\nステージ: ジュノン\n<button=decide> 設定を変えて「決定」で反映", w.body)
-- The stage's name is the game's place name (Stages' words, 1.0.6): ours when the game has no answer, as here; the
-- game's by key when it has one; a name Stages doesn't know as Custom Training sent it.
assert(ja:stage("Junon") == "ジュノン" and ja:stage("Somewhere") == "Somewhere")
JA["$map2550"] = "ギ族の洞窟（ゲーム）"
assert(ja:stage("Cave of the Gi") == "ギ族の洞窟（ゲーム）")
JA["$map2550"] = nil
assert(text.new("en", lookup):stage("Cave of the Gi") == "Cave of the Gi", "English: the name as sent")
local want = { "敵を再出現", "モード:   敵を指定", "敵1:   ズー", "敵2:   なし", "敵3:   なし", "敵の行動:   回復練習",
               "難易度:   ADVANCED", "メーター:   表示しない", "メーターをクリア", "バーストをリセット", "決定", "キャンセル" }
for i, row in ipairs(want) do assert(w.options[i] == row, i .. ": " .. tostring(w.options[i])) end
assert(#w.options == #want)
-- The kinds of enemy: the game's (Assess) words; ours where the game gives nothing (machines are not in the fake).
m:choose(m:index("opponent1") - 1)
w = m:window()
assert(w.body == "敵1: 敵の種類\n現在: ズー", w.body)
assert(w.options[1] == "人間" and w.options[2] == "生物" and w.options[3] == "召喚獣・その他" and w.options[4] == "戻る",
    table.concat(w.options, "|"))
-- A pick the group refuses says why in Japanese.
m:choose(2); m:choose(0) -- Summons and others, Titan: fine
assert(m.screen == "main")
m = model.new(lists, { active = true, group = { "o2" }, behaviour = "passive", difficulty = "normal" }, nil, { text = ja })
m:choose(m:index("opponent2") - 1); m:choose(0); m:choose(0)
assert(m:window().body:find("バンディットとズーは同時に出せません", 1, true), m:window().body)
-- Values: the difficulty's words are the game's, by key.
m = model.new(lists, state, { meter = "taken", visible = true }, { text = ja })
m:choose(m:index("difficulty") - 1)
w = m:window()
assert(w.body == "難易度\n現在: ADVANCED", w.body)
assert(table.concat(w.options, "|") == "EASY|NORMAL|ADVANCED|HARD|戻る", table.concat(w.options, "|"))
m:choose(0)
assert(m:changes().difficulty == "easy", "ids unchanged")
m:choose(m:index("meter") - 1)
assert(table.concat(m:window().options, "|") == "与ダメージ|被ダメージ|回復量|表示しない|戻る")
m:choose(3)
assert(m:meter_actions()[1] == "hide")
-- Rounds: the simulator's tab names and its "Round N", Shinra Manor's with our prefix.
m = model.new(lists, { active = true, mode = "round", round = "c2r1", behaviour = "passive", difficulty = "normal" }, nil, { text = ja })
w = m:window()
assert(w.options[1] == "モード:   コースのバトル" and w.options[2] == "バトル:   予備試験1 - BATTLE 1", w.options[2])
m:choose(1)
w = m:window()
assert(w.body == "バトル: シミュレーターのタブ\n現在: 予備試験1 BATTLE 1", w.body)
assert(w.options[1] == "召喚獣" and w.options[2] == "神羅屋敷: 基礎試験", w.options[2])
m:choose(1); m:choose(0)
assert(m:window().options[1] == "BATTLE 1: 2 ズー", m:window().options[1])
-- The game's words are asked once each.
for k, n in pairs(looked) do assert(n == 1, k .. " asked " .. n .. " times") end

-- Without the game's words (lookups fail): our Japanese throughout, and no English word of ours.
local bare = text.new("ja", function() return nil end)
m = model.new(lists, state, { meter = "damage", visible = true }, { respawn = true, text = bare })
w = m:window()
assert(w.options[7] == "難易度:   ADVANCED" and w.options[8] == "メーター:   与ダメージ" and w.options[12] == "キャンセル",
    w.options[7])
assert(w.options[4] == "敵2:   なし" and w.options[11] == "決定" and bare:round_n(2) == "BATTLE 2", w.options[11])
m:choose(m:index("opponent1") - 1)
assert(table.concat(m:window().options, "|") == "人間|生物|召喚獣・その他|戻る", table.concat(m:window().options, "|"))

-- Other languages: the game's words, English for ours.
local fr = text.new("fr", function(k) return ({ ["$minigame_soldierformation_Level"] = "Difficulté",
    ["$menu_options_0002_0034"] = "Dynamique", ["$menu_Colosseum_SystemWord_BattleRoundCount"] = "Round<nbsp><count=0>" })[k] end)
assert(fr:round_n(4) == "Round 4")
m = model.new(lists, state, nil, { text = fr })
w = m:window()
assert(w.options[7] == "Difficulté:   Dynamique" and w.options[6] == "Behaviour:   Healing", w.options[7])
assert(w.body:find("^Custom Training"))
local it = text.new("it", function(k) return ({ ["$menu_options_gameplay_areamap_navi_type_none"] = "Non visualizzare",
    ["$sys_confirm_window_cancel_button"] = "Annulla" })[k] end)
assert(it:word("none") == "None" and it:word("cancel") == "Annulla", "Italian's None is \"don't show\": English instead")

-- English given explicitly is the English without one, window for window.
local a, b = model.new(lists, state, { meter = "damage", visible = true }, { respawn = true }),
             model.new(lists, state, { meter = "damage", visible = true }, { respawn = true, text = text.new("en", lookup) })
for _, path in ipairs({ {}, { 1 }, { 2 }, { 2, 0 }, { 2, 2 }, { 6 }, { 7 } }) do
    for _, x in ipairs({ a, b }) do x:reset(state); for _, c in ipairs(path) do x:choose(c) end end
    local wa, wb = a:window(), b:window()
    assert(wa.body == wb.body and table.concat(wa.options, "|") == table.concat(wb.options, "|"), wa.body .. " / " .. wb.body)
end

-- Long Japanese names in every window: valid UTF-8, and rows cut at whole characters as in 1.0.3.
local KATA = {}
for cp = 0x30A2, 0x30F3 do KATA[#KATA + 1] = utf8.char(cp) end
local many = { opponents = {}, behaviours = lists.behaviours, difficulties = lists.difficulties, max_count = 3, group_max = 3,
               courses = lists.courses }
for i = 1, 40 do
    local t = {}
    for k = 1, 8 + i % 17 do t[#t + 1] = KATA[(i * 7 + k * 3) % #KATA + 1] end
    many.opponents[i] = { id = "k" .. i, name = table.concat(t), kind = i % 5 + 1, needs_m = 20 + i % 7 }
end
table.sort(many.opponents, function(x, y) if x.kind ~= y.kind then return x.kind < y.kind end return x.name < y.name end)
local small = { active = true, group = { "k1" }, behaviour = "passive", difficulty = "normal", stage_name = "ジュノン",
                room_m = 23, needs_m = 21 }
local checked = 0
for kind = 1, 5 do
    for _, tx in ipairs({ ja, bare }) do
        local mm = model.new(many, small, nil, { text = tx })
        mm:choose(mm:index("opponent2") - 1)
        local function check(win)
            assert(valid(win.body), win.screen .. " body")
            for _, o in ipairs(win.options) do
                assert(valid(o), win.screen .. ": not UTF-8")
                if win.screen ~= "names" or o:sub(-#tx:text("mark")) == tx:text("mark") then
                    assert(model.width(o) <= model.ROW_CHARS, o .. " is " .. model.width(o) .. " wide")
                end
                checked = checked + 1
            end
        end
        check(mm:window())
        mm:choose(kind - 1)
        check(mm:window())
        if mm.screen == "names" then mm:choose(0); check(mm:window()) end
    end
end
assert(checked > 50, checked)

-- ui_menu asks the game once, logs the language, and shows Japanese; ui_language forces one.
local function fake_game(lookup_fn)
    local g = { windows = {}, paused_now = false, lookup = lookup_fn }
    function g.show(body, options) local x = { body = body, options = options, open = true }; g.windows[#g.windows + 1] = x; return x end
    function g.closed(x) return not x.open end
    function g.selected(x) return x.choice end
    function g.hide(x) x.open = false; x.choice = -1 end
    function g.rows(x) local r = {}; for i in ipairs(x.options) do r[i] = {} end; return r end
    function g.focused() return 1, "hover" end
    function g.focus() return "none" end
    function g.paused() return g.paused_now end
    function g.pause(on) g.paused_now = on; return true end
    function g.in_battle() return true end
    function g.keys_down() return {} end
    return g
end
local ct = { state = function() return { active = true, opponent = "o1", count = 1, behaviour = "passive", difficulty = "normal" } end,
             lists = function() return lists end, apply = function() return true end }
for _, case in ipairs({ { lookup = lookup, language = nil, body = "^カスタムトレーニング", log = "language\tja\tthe game's Yes reads はい" },
                        { lookup = lookup, language = "en", body = "^Custom Training\n", log = "language\ten\tui_language" },
                        { lookup = nil, language = "auto", body = "^Custom Training\n", log = "language\tno answer" } }) do
    local g = fake_game(case.lookup)
    local lines = {}
    local menu = menu_module.new({ game = g, ct = ct, keys = keys, log = function(x) lines[#lines + 1] = x end,
                                   options = { language = case.language } })
    menu:request(); menu:tick(0.05)
    assert(menu.screen == "main" and g.windows[#g.windows].body:find(case.body), g.windows[#g.windows].body)
    local said = false
    for _, line in ipairs(lines) do if line:find(case.log, 1, true) then said = true end end
    assert(said, case.log)
    -- Closed and opened again: the language is not asked again.
    local before = looked[text.PROBE] or 0
    menu:request(); menu:tick(0.1); menu:request(); menu:tick(0.15)
    assert((looked[text.PROBE] or 0) == before, "asked once")
end
print("lang ok")
