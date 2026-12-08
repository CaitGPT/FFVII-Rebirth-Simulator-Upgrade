-- Simulator Upgrade's words in the game's text language, for every part but the settings menu (1.0.6). The settings
-- menu keeps ui_text.lua (1.0.4), from which game_lang.lua was generalised; the meters panel, Custom Training's course
-- text and wave notice, the stage picker and the equipment hint get their words here.
--
--   local ok, su_lang = pcall(require, "su_lang")          -- a part installed on its own stays English without it
--   local L = su_lang.words({ title = { en = "Custom Training", ja = "カスタムトレーニング" } }, "ct")
--   L:t("title")                                            -- game_lang's t, game, language, english, japanese, list
--
-- Each part's words get their own game_lang instance (made on first use). All of them follow `ui_language` in
-- settings.txt (auto, en, ja), as the menu does: auto asks the game (its "Yes" in Options > Language Text & Audio), the
-- others force one. English is never fetched, so an English game shows the English below exactly as before 1.0.6.
-- GetString is game-thread only: call t, game and language from game-thread code.
local game_lang = require("game_lang")

local M = {}
M.game_lang = game_lang
M.options = nil     -- tests: { force, lookup, log }
M.generation = 0    -- configure() makes every part's instance anew

-- ui_language from the shared settings.txt (the integrated mod's folder), or nil.
function M.setting(text)
    if text == nil then
        local dir = rawget(_G, "SIM_OVERHAUL_DIR")
        local f = dir and io.open(dir .. "settings.txt", "rb")
        text = f and f:read("a") or ""
        if f then f:close() end
    end
    for line in text:gmatch("[^\r\n]+") do
        local v = line:match("^[ \t]*ui_language[ \t]*=[ \t]*([%w_]*)")
        if v then return v end
    end
    return nil
end

-- Tests: a fake game (lookup) and a forced language; every instance is made again on its next use.
function M.configure(options)
    M.options = options
    M.generation = M.generation + 1
end

-- An object with game_lang's methods (t, game, language, english, japanese, list) over these words.
function M.words(words, part)
    local instance, made = nil, nil
    local function get()
        if not instance or made ~= M.generation then
            local o = M.options or {}
            local force = o.force
            if force == nil then force = M.setting() end
            local log = o.log or function(line) print("[SimulatorUpgrade] " .. tostring(part) .. " " .. line .. "\n") end
            instance = game_lang.new({ words = words, force = force, lookup = o.lookup, log = log })
            made = M.generation
        end
        return instance
    end
    return setmetatable({}, { __index = function(_, key)
        local f = game_lang[key]
        if type(f) == "function" then return function(_, ...) return f(get(), ...) end end
        return get()[key]
    end })
end

-- "Round 3" in the game's words: its "Round #<count=0>" (Japanese "BATTLE <count=0>") with the number, as the menu
-- shows it (ui_text.round_n); nil in English or when the game has no usable text.
M.ROUND_KEY = "$menu_Colosseum_SystemWord_BattleRoundCount"
function M.round_n(L, n)
    if L:english() then return nil end
    local t = L:game(M.ROUND_KEY)
    if type(t) ~= "string" then return nil end
    local plain, count = t:gsub("<count=0>", "")
    if count ~= 1 or not game_lang.clean(plain, 16) then return nil end
    return (t:gsub("<count=0>", (tostring(n):gsub("%%", "%%%%"))))
end

return M
