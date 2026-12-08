-- Custom Training's own words in the game's text language (1.0.6), through su_lang (the UI part); English when that
-- isn't there. Opponent and course names were already the game's own (ct_session:name, course_name); these are the
-- words around them: the course's title and description in the simulator's list, the wave-cleared notice, the plain
-- tags after a few names, and the round and list joins in the player's words for a setup. English is exactly as before
-- 1.0.6. Japanese marked "ours" is our own translation, for a native speaker to check (the settings menu's words kept:
-- 攻撃しない, 攻撃する, 回復練習, 敵を再出現). Call on the game thread.
local M = {}

M.WORDS = {
    title = { en = "Custom Training", ja = "カスタムトレーニング" }, -- ours (as the menu's title)
    -- Within the English text's length (251), which fits the info panel; the game's descriptions use full-width digits.
    flavor = {
        en = "Fight any opponent, up to three at once, or a round from any course, at any difficulty. "
            .. "Passive holds them and refills you; Aggressive is real practice, Auto-Life only; "
            .. "Healing holds your party at 1% HP. F7 or LB+RB changes it all; F4 fights again.",
        ja = "好きな敵と最大３体まで、または各コースのバトルと、好きな難易度で戦えます。"
            .. "「攻撃しない」は敵が攻撃せず味方が回復、「攻撃する」はリレイズのみの実戦、"
            .. "「回復練習」は味方のHPを１％に保ちます。F7またはLB+RBで設定変更、F4で再戦。", -- ours
    },
    -- The message log after a wave is cleared (Aggressive, waiting for Respawn).
    cleared = { en = "Wave cleared in {time}. {key} or Respawn in the menu (LB+RB) for the same fight.",
                ja = "ウェーブクリア（{time}）。{key}またはメニュー（LB+RB）の「敵を再出現」で同じ戦闘をもう一度。" }, -- ours
    -- " (tag)" after the few names the game gives two opponents alike.
    tag = { en = " ({tag})", ja = " ({tag})" },
    tag_Scimitar = { en = "Scimitar", ja = "シミター" },                       -- ours
    ["tag_Iron Pipe"] = { en = "Iron Pipe", ja = "鉄パイプ" },                 -- ours
    tag_Axe = { en = "Axe", ja = "斧" },                                       -- ours
    ["tag_Spiked Bat"] = { en = "Spiked Bat", ja = "トゲ付きバット" },          -- ours
    ["tag_Gilgamesh's trial"] = { en = "Gilgamesh's trial", ja = "ギルガメッシュの試練" }, -- ours
    tag_Hard = { en = "Hard", key = "$menu_options_0002_0012", ja = "HARD" },  -- the Options' difficulty Hard
    -- A setup in the player's words: "Bomb, Wererat ×2", "Grasslands 1 · Round 2".
    joiner = { en = ", ", ja = "、" },
    round = { en = "{course} · Round {n}" },  -- other languages: the game's own "Round #" (su_lang.round_n)
}

local ok, su_lang = pcall(require, "su_lang")
if not (ok and type(su_lang) == "table") then su_lang = nil end
local L = su_lang and su_lang.words(M.WORDS, "ct") or nil

local function fill(text, values)
    if not values then return text end
    return (text:gsub("{([%w_]+)}", function(k)
        local v = values[k]
        if v == nil then return nil end
        return tostring(v)
    end))
end

function M.t(name, values)
    if L then return L:t(name, values) end
    local w = M.WORDS[name]
    return fill(w and w.en or name, values)
end

function M.english() return L == nil or L:english() end

-- The plain tag in the language ("Axe" -> "斧"); an unknown tag as it is.
function M.tag(tag)
    if M.WORDS["tag_" .. tostring(tag)] then return M.t("tag_" .. tag) end
    return tag
end

-- "Grasslands 1 · Round 2": the game's own words for the round in other languages ("… · BATTLE 2" in Japanese).
function M.round(course, n)
    if L and not L:english() then
        local r = su_lang.round_n(L, n)
        if r then return course .. " · " .. r end
    end
    return fill(M.WORDS.round.en, { course = course, n = n })
end

return M
