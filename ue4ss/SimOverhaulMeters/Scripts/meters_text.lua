-- The meters panel's words in the game's text language (1.0.6), through su_lang (the UI part); English when that isn't
-- there. English is exactly as before 1.0.6. Japanese marked "ours" is our own translation, for a native speaker to
-- check (the menu's words kept: 与ダメージ, 被ダメージ, 回復量, バースト for stagger); the rest is the game's own word,
-- fetched by key in the player's language (`ja` beside a key is only the fallback).
--
-- The panel's columns are fixed (meters_overlay.lua), so the Japanese is chosen to fit them; meters_view cuts anything
-- wider by display width (a full-width character counts two). Call on the game thread.
local M = {}

M.WORDS = {
    -- Tabs: 3 full-width characters each (TAB_W at size 16; meters_view.SLOTS has every column's width).
    tab_damage = { en = "Damage", ja = "与ダメ" },          -- ours: 与ダメージ cut as players say it
    tab_taken = { en = "Tanking", ja = "被ダメ" },          -- ours
    tab_heal = { en = "Healing", ja = "回復" },             -- ours
    custom_training = { en = "Custom Training", ja = "カスタムトレーニング" }, -- ours (as the menu's title)
    passive = { en = "Passive", ja = "攻撃しない" },          -- ours (as the menu)
    aggressive = { en = "Aggressive", ja = "攻撃する" },      -- ours (as the menu)
    healing = { en = "Healing", ja = "回復練習" },            -- ours (as the menu)
    behaviour_tail = { en = ", {b}", ja = "、{b}" },          -- after the setup: "Bomb ×3, Passive"
    wave = { en = "Wave {n}", ja = "ウェーブ{n}" },           -- ours
    last_clear = { en = "Last clear {time}", ja = "前回のクリア {time}" }, -- ours
    -- What the big number is: about 7 full-width characters.
    unit_damage = { en = "Damage per second", ja = "秒間与ダメージ" },      -- ours
    unit_taken = { en = "Damage taken per second", ja = "秒間被ダメージ" }, -- ours
    unit_heal = { en = "Healing per second", ja = "秒間回復量" },          -- ours
    -- Stats rows: about 9 full-width characters.
    last_seconds = { en = "Last {n} seconds", ja = "直近{n}秒" },           -- ours
    total = { en = "Total", key = "$menu_shop_0010_0004", ja = "合計" },    -- the shop's Total
    biggest_damage = { en = "Biggest hit", ja = "最大与ダメージ" },          -- ours
    biggest_taken = { en = "Biggest hit taken", ja = "最大被ダメージ" },     -- ours
    biggest_heal = { en = "Biggest heal", ja = "最大回復量" },               -- ours
    dealt_per_second = { en = "Damage dealt per second", ja = "秒間与ダメージ" }, -- ours
    mp_spent = { en = "MP spent", key = "$menu_mainmenu_0014_0003", ja = "消費MP" }, -- the menu's MP Cost
    heal_per_mp = { en = "Healing per MP", ja = "MP1あたりの回復量" },       -- ours
    -- Column heads: name about 6 full-width characters, per second 4, total 4.
    head_name = { en = "By character", ja = "メンバー別" },                  -- ours (the game's メンバー for party members)
    head_rate = { en = "per sec", ja = "秒間" },                             -- ours
    head_total = { en = "total", key = "$menu_shop_0010_0004", ja = "合計" },
    -- Rows: about 5 full-width characters (longer names are narrowed). The party's names are the game's own (as
    -- Materia Loadouts reads them).
    unattributed = { en = "Unattributed", key = "$menu_options_extra_date_0007", ja = "その他" }, -- Others
    -- Notes and key hints: the panel's whole width at size 12 (about 16 full-width characters).
    note_native = { en = "By character: needs the meters helper (native)", ja = "メンバー別にはネイティブヘルパーが必要" }, -- ours
    note_heal = { en = "Healing shown by who received it", ja = "回復量は受けた側で表示" }, -- ours
    hint = { en = "{next} Meter   {clear} Clear   {stagger} Stagger   {toggle} Hide",
             ja = "{next} 切替  {clear} クリア  {stagger} バースト  {toggle} 非表示" }, -- ours
    pad_hint = { en = "Pad: LB+RB, then Meters", ja = "パッド: LB+RB →「メーター」" },   -- ours (the menu's Meter row)
}

-- The party's names by EPlayerType (meters_tracker.PLAYER_NAMES): the game's $menu_partyname_<type>_0000.
M.CHARACTERS = { "Cloud", "Barret", "Tifa", "Aerith", "Red XIII", "Yuffie", "Cait Sith", "Zack", "Sephiroth",
    "Vincent", "Cid" }
M.CHARACTERS_JA = { "クラウド", "バレット", "ティファ", "エアリス", "レッドXIII", "ユフィ", "ケット・シー", "ザックス",
    "セフィロス", "ヴィンセント", "シド" }
local CHARACTER_WORD = {}
for i, name in ipairs(M.CHARACTERS) do
    local word = "character_" .. (i - 1)
    M.WORDS[word] = { en = name, key = string.format("$menu_partyname_%04d_0000", i - 1), ja = M.CHARACTERS_JA[i] }
    CHARACTER_WORD[name] = word
end

local ok, su_lang = pcall(require, "su_lang")
local L = (ok and type(su_lang) == "table") and su_lang.words(M.WORDS, "meters") or nil

local function english(name, values)
    local w = M.WORDS[name]
    local text = w and w.en or name
    if not values then return text end
    return (text:gsub("{([%w_]+)}", function(k)
        local v = values[k]
        if v == nil then return nil end
        return tostring(v)
    end))
end

function M.t(name, values)
    if L then return L:t(name, values) end
    return english(name, values)
end

function M.english() return L == nil or L:english() end
function M.japanese() return L ~= nil and L:japanese() end

-- A row's name for the panel: a party member's name in the game's language, Unattributed in ours; anyone else as the
-- game named them. The English names stay the keys everywhere else (colours, counting, meters.json).
function M.character(name, unattributed)
    if name == unattributed then return M.t("unattributed") end
    local word = CHARACTER_WORD[name]
    if not word then return name end
    return M.t(word)
end

return M
