-- The menu's words in the game's text language (1.0.4; player report after 1.0.3: a Japanese player who doesn't read
-- English hid the meters from our English-only menu). Game-free; tested offline.
--
-- Which language: the game is asked. UEndMenuAPI:GetString answers in the language chosen in the game's own Options
-- (Language: Text & Subtitles), so the text of a fixed key tells it: PROBE is the fight Pause menu's "Yes", in the
-- resident text table, which is always loaded. Japanese has kana, Korean hangul, Chinese only ideographs; the
-- European languages are told by their word for Yes. The engine's culture isn't used: it follows Windows or the
-- launcher, not the game's option. ui_language in settings.txt (auto, en, ja) can force one.
--
-- Where the game has its own word (Difficulty, Easy, Normal, Hard, Dynamic, None, Apply, Cancel, Back, Hidden, the
-- kinds of enemy, the simulator's tabs, "Round N"), that word is fetched by its key in the player's language, so every
-- language the game has gets it. The keys were chosen in the vanilla resident tables of all eleven languages
-- (Text/<lang>/Resident_TxtRes, read offline); `ja` beside a key is the Japanese the table holds for it, used only when
-- the key gives nothing usable. Entries marked `ours = true` are words the game doesn't have: our own translation, for
-- a native speaker to check (its vocabulary kept: バースト for stagger, 与ダメージ, 被ダメージ, 回復量, BATTLE for a
-- simulator round). Languages without our translation get English for those.
--
-- English is never fetched: the game in English shows exactly the English below, byte for byte as before 1.0.4.
local M = {}
M.__index = M

M.PROBE = "$menu_pause_0007_0001" -- "Yes" (End the battle and return to the selection screen? Yes / No)
-- The word for Yes in the European languages the game has (its Options list: Japanese, English, French, German,
-- Italian, Spanish, Traditional and Simplified Chinese, Korean, Brazilian Portuguese, Latin American Spanish).
M.YES = { Yes = "en", Oui = "fr", Ja = "de", ["S\195\172"] = "it", ["S\195\173"] = "es", ["S\195\173."] = "es", Sim = "pt" }

-- Width in Latin characters, as ui_model measures rows: a CJK or other full-width character takes two.
local function wide(cp) return cp >= 0x1100 and (cp <= 0x115F or (cp >= 0x2E80 and cp <= 0xA4CF)
    or (cp >= 0xAC00 and cp <= 0xD7A3) or (cp >= 0xF900 and cp <= 0xFAFF) or (cp >= 0xFE30 and cp <= 0xFE4F)
    or (cp >= 0xFF00 and cp <= 0xFF60) or (cp >= 0xFFE0 and cp <= 0xFFE6)) end
local function width(text)
    if not utf8.len(text) then return #text end
    local w = 0
    for _, cp in utf8.codes(text) do w = w + (wide(cp) and 2 or 1) end
    return w
end
M.width = width

-- The language a "Yes" is in: "ja", "ko", "zh", "en", "fr", "de", "it", "es", "pt", "other", or nil for no answer.
function M.classify(yes)
    if type(yes) ~= "string" or yes == "" or not utf8.len(yes) then return nil end
    local han = false
    for _, cp in utf8.codes(yes) do
        if (cp >= 0x3040 and cp <= 0x30FF) or (cp >= 0x31F0 and cp <= 0x31FF) or (cp >= 0xFF66 and cp <= 0xFF9F) then
            return "ja"
        end
        if (cp >= 0xAC00 and cp <= 0xD7A3) or (cp >= 0x1100 and cp <= 0x11FF) or (cp >= 0x3130 and cp <= 0x318F) then
            return "ko"
        end
        if cp >= 0x4E00 and cp <= 0x9FFF then han = true end
    end
    if han then return "zh" end
    return M.YES[(yes:gsub("^[ \t]+", ""):gsub("[ \t]+$", ""))] or "other"
end

-- Asks the game (lookup(key) -> text or nil, game thread): the language, and the probe's text for the log.
function M.detect(lookup)
    if type(lookup) ~= "function" then return nil end
    local ok, yes = pcall(lookup, M.PROBE)
    if not ok then return nil end
    return M.classify(yes), yes
end

-- The words. en: ours, as shipped (never fetched). key: the game's own word, fetched in the player's language. ja: our
-- Japanese, or beside a key the Japanese table's text for it (used only when the key gives nothing). ours = true: no
-- game word exists; ours to check. skip: languages whose text for the key doesn't fit.
M.WORDS = {
    -- The main window's rows.
    mode = { en = "Mode", ja = "モード", ours = true },
    opponent = { en = "Opponent", ja = "敵", ours = true },
    opponent1 = { en = "Opponent 1", ja = "敵1", ours = true },
    opponent2 = { en = "Opponent 2", ja = "敵2", ours = true },
    opponent3 = { en = "Opponent 3", ja = "敵3", ours = true },
    count = { en = "Number", ja = "体数", ours = true },
    round = { en = "Round", ja = "バトル", ours = true }, -- the simulator's rounds are BATTLE 1, 2, ... in Japanese
    behaviour = { en = "Behaviour", ja = "敵の行動", ours = true },
    -- "Difficulty" (minigame menus): 難易度; the Options' own (0002_0000) is longer, ゲームの難易度.
    difficulty = { en = "Difficulty", key = "$minigame_soldierformation_Level", ja = "難易度" },
    meter = { en = "Meter", ja = "メーター", ours = true },
    clear = { en = "Clear meter", ja = "メーターをクリア", ours = true },
    stagger = { en = "Reset stagger", ja = "バーストをリセット", ours = true },
    apply = { en = "Apply", key = "$menu_button_guide_00_120_000", ja = "決定" }, -- "<button=decide> Confirm"
    cancel = { en = "Cancel", key = "$sys_confirm_window_cancel_button", ja = "キャンセル" },
    respawn = { en = "Respawn", ja = "敵を再出現", ours = true },
    -- Values.
    opponents = { en = "Opponents", ja = "敵を指定", ours = true }, -- Mode: Opponents
    round_mode = { en = "Round", ja = "コースのバトル", ours = true }, -- Mode: Round
    damage = { en = "Damage", ja = "与ダメージ", ours = true },
    taken = { en = "Tanking", ja = "被ダメージ", ours = true },
    heal = { en = "Healing", ja = "回復量", ours = true },
    hidden = { en = "Hidden", key = "$menu_options_0002_0020", ja = "表示しない" }, -- Options: Hide
    passive = { en = "Passive", ja = "攻撃しない", ours = true },
    aggressive = { en = "Aggressive", ja = "攻撃する", ours = true },
    healing = { en = "Healing", ja = "回復練習", ours = true },
    -- The difficulties, as the game's Options list them (Japanese keeps them in Latin capitals; Dynamic is ADVANCED).
    easy = { en = "Easy", key = "$menu_options_0002_0010", ja = "EASY" },
    normal = { en = "Normal", key = "$menu_options_0002_0011", ja = "NORMAL" },
    hard = { en = "Hard", key = "$menu_options_0002_0012", ja = "HARD" },
    dynamic = { en = "Dynamic", key = "$menu_options_0002_0034", ja = "ADVANCED" }, -- 0018 is the minimap's Dynamic
    -- Italian has no fitting None: this key's Italian is "Non visualizzare" (don't show), so Italian keeps English.
    none = { en = "None", key = "$menu_options_gameplay_areamap_navi_type_none", ja = "なし", skip = { it = true } },
    back = { en = "Back", key = "$menu_button_guide_00_130_001", ja = "戻る" }, -- "<button=cancel> Back", tag dropped
    -- The kinds of enemy: the enemy book's categories (EnemyCategory 1-4, 0), named as Assess names them.
    kind1 = { en = "Humans", key = "$menu_Libra_0010_0000", ja = "人間" },      -- Human
    kind2 = { en = "Machines", key = "$menu_Libra_0010_0001", ja = "機械" },    -- Mechanical
    kind3 = { en = "Beasts", key = "$menu_Libra_0010_0002", ja = "生物" },      -- Biological
    kind4 = { en = "Anomalies", key = "$menu_Libra_0010_0003", ja = "人工生命" }, -- Artificial
    kind5 = { en = "Summons and others", ja = "召喚獣・その他", ours = true },  -- the game's 0004 is Unreadable
    -- Texts.
    title = { en = "Custom Training", ja = "カスタムトレーニング", ours = true },
    shinra_manor = { en = "Shinra Manor", ja = "神羅屋敷", ours = true },
}

-- The simulator's own tab names (Colosseum TabCategory -> its group label), for every language but English, where
-- Custom Training's names stay. 8 and 9: Shinra Manor's simulator.
M.TABS = { [1] = "$menu_Colosseum_group_vr_01", [2] = "$menu_Colosseum_group_vr_02", [3] = "$menu_Colosseum_group_vr_03",
           [4] = "$menu_Colosseum_group_vr_04", [5] = "$menu_Colosseum_group_vr_05", [6] = "$menu_Colosseum_group_vr_06",
           [8] = "$menu_Colosseum_group_NIBLSvr_01", [9] = "$menu_Colosseum_group_NIBLSvr_02" }
M.ROUND_KEY = "$menu_Colosseum_SystemWord_BattleRoundCount" -- "Round #<count=0>"; Japanese "BATTLE <count=0>"
M.WORD_MAX = 24 -- a game word wider than this is not used (a row holds about 30 in Japanese)

-- A game text usable as a word: UTF-8, one line, no markup left. A leading button tag ("<button=cancel> Back") and
-- spaces around it go (ASCII, no-break and ideographic spaces).
local SPACE = "[ \t]"
local function trim(s)
    local changed = true
    while changed do
        changed = false
        for _, sp in ipairs({ "\227\128\128", "\194\160" }) do -- U+3000, U+00A0
            if s:sub(1, #sp) == sp then s = s:sub(#sp + 1); changed = true end
            if #s >= #sp and s:sub(-#sp) == sp then s = s:sub(1, -#sp - 1); changed = true end
        end
        local t = s:gsub("^" .. SPACE .. "+", ""):gsub(SPACE .. "+$", "")
        if t ~= s then s = t; changed = true end
    end
    return s
end
-- template: the text must hold one <count=0> (the number it is filled with), which isn't counted.
function M.clean(text, max, template)
    if type(text) ~= "string" or text == "" or not utf8.len(text) then return nil end
    text = trim((text:gsub("^<button=[^>]*>", ""):gsub("<nbsp>", " ")))
    local plain, counts = text, 0
    if template then plain, counts = text:gsub("<count=0>", "") end
    if (template and counts ~= 1) or plain == "" or plain:find("[<>$\r\n%z]") or width(plain) > (max or M.WORD_MAX) then
        return nil
    end
    return text
end

-- lang: "en", "ja", ... ; lookup(key) -> the game's text or nil (game thread), for every language but English.
function M.new(lang, lookup)
    return setmetatable({ lang = lang or "en", lookup = lookup, cache = {} }, M)
end

function M:english() return self.lang == "en" end

-- The game's text for a key, cleaned, or nil (never in English).
function M:game(key, max, template)
    if self:english() or not key or type(self.lookup) ~= "function" then return nil end
    local c = self.cache[key]
    if c == nil then
        local ok, t = pcall(self.lookup, key)
        c = ok and M.clean(t, max, template) or false
        self.cache[key] = c
    end
    return c or nil
end

-- A word by its name in WORDS.
function M:word(name)
    local w = M.WORDS[name]
    if not w then return name end
    if self:english() then return w.en end
    if w.skip and w.skip[self.lang] then return w[self.lang] or w.en end
    return self:game(w.key) or w[self.lang] or w.en
end

-- The kind of enemy n (1-5); english: the name Custom Training gave it.
function M:kind(n, english)
    if self:english() then return english or ("Kind " .. tostring(n)) end
    if M.WORDS["kind" .. tostring(n)] then return self:word("kind" .. tostring(n)) end
    return self.lang == "ja" and ("種類" .. tostring(n)) or (english or ("Kind " .. tostring(n)))
end

-- A simulator tab by its id; english: Custom Training's name for it.
function M:tab(id, english)
    if self:english() then return english end
    local word = self:game(M.TABS[tonumber(id)])
    if word and (tonumber(id) == 8 or tonumber(id) == 9) then word = self:word("shinra_manor") .. ": " .. word end
    return word or english
end

-- "Round 3": the game's own "Round #<count=0>" with the number, where it has one.
function M:round_n(n)
    n = tostring(n)
    if self:english() then return "Round " .. n end
    local t = self:game(M.ROUND_KEY, 16, true)
    if t then return (t:gsub("<count=0>", (n:gsub("%%", "%%%%")))) end
    return (self.lang == "ja" and "BATTLE " or "Round ") .. n
end

-- A round's name as Custom Training sends it ("Round 3"), in the language.
function M:round_name(name)
    if self:english() or type(name) ~= "string" then return name end
    local n = name:match("^Round ([0-9]+)$")
    return n and self:round_n(n) or name
end

-- A stage's name (Custom Training sends the English one) in the language: the game's place name by its key, else our
-- Japanese (stages/text.lua, the Stages part, holds them, 1.0.6); English, or a stage it doesn't know, as it is.
function M:stage(name)
    if self:english() or type(name) ~= "string" then return name end
    local ok, stages_text = pcall(require, "stages.text")
    local entry = ok and type(stages_text) == "table" and stages_text.entry(name) or nil
    if not entry then return name end
    return self:game(entry.key) or entry[self.lang] or name
end

-- Texts that take values. Japanese is ours throughout.
local JA = {
    now = "\n現在: ",
    stage = "\nステージ: ",
    prompt = "\n<button=decide> 設定を変えて「決定」で反映",
    kind_of_enemy = ": 敵の種類",
    simulator_tab = "バトル: シミュレーターのタブ",
    mark = " (広いステージ用)",
}
local EN = {
    now = "\nNow: ",
    stage = "\nStage: ",
    prompt = "\n<button=decide> Change a setting, then Apply",
    kind_of_enemy = ": kind of enemy",
    simulator_tab = "Round: simulator tab",
    mark = " (larger stage)",
}
function M:text(name)
    return (self.lang == "ja" and JA[name]) or EN[name]
end

-- "\nNow: Bahamut Arisen, round 2"
function M:now_round(course, n)
    if self.lang == "ja" then return JA.now .. course .. (n and (" " .. self:round_n(n)) or "") end
    return EN.now .. course .. (n and (", round " .. tostring(n)) or "")
end

-- "Rounds 1 - 12"
function M:rounds(a, b)
    if self:english() then return "Rounds " .. tostring(a) .. " - " .. tostring(b) end
    return self:round_n(a) .. " - " .. self:round_n(b)
end

-- The main window's Round value tail: " - Round 3".
function M:round_tail(n)
    if self:english() then return " - Round " .. tostring(n) end
    return " - " .. self:round_n(n)
end

-- "Needs a larger stage than Junon"
function M:too_big(stage)
    if self.lang == "ja" then return stage and ("「" .. stage .. "」より広いステージが必要") or "より広いステージが必要" end
    return "Needs a larger stage" .. (stage and (" than " .. stage) or "")
end

-- "\nWave cleared in 1:23", "\nWave cleared", "\nLast wave cleared in 1:23"
function M:cleared(time) -- time: "1:23" or nil
    if self.lang == "ja" then return time and ("\nウェーブクリア: " .. time) or "\nウェーブクリア" end
    return time and ("\nWave cleared in " .. time) or "\nWave cleared"
end
function M:last_cleared(time)
    if self.lang == "ja" then return "\n前回のウェーブクリア: " .. time end
    return "\nLast wave cleared in " .. time
end

-- "At most 1 Titan at a time", "At most 2 Zu"
function M:at_most(n, name)
    if self.lang == "ja" then return name .. "は同時に" .. n .. "体まで" end
    return "At most " .. n .. " " .. name .. (n == 1 and " at a time" or "")
end

-- "Zu can't fight beside Titan"
function M:cant_beside(a, b)
    if self.lang == "ja" then return a .. "と" .. b .. "は同時に出せません" end
    return a .. " can't fight beside " .. b
end

return M
