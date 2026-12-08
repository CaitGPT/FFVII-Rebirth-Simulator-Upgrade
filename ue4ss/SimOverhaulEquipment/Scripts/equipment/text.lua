-- The equipment key hint's word in the game's text language (1.0.6), through su_lang (the UI part); English when that
-- isn't there, and exactly as before 1.0.6 in English. The game has no plain "Equipment" (its main menu says MATERIA &
-- EQUIPMENT); the Japanese is ours, in the style of its key guides ("<button=...> 装備変更"), for a native speaker to
-- check. Call on the game thread.
local M = {}

M.WORDS = {
    equipment = { en = "Equipment", ja = "装備変更" }, -- ours
}

local ok, su_lang = pcall(require, "su_lang")
local L = (ok and type(su_lang) == "table") and su_lang.words(M.WORDS, "equipment") or nil

function M.t(name)
    if L then return L:t(name) end
    local w = M.WORDS[name]
    return w and w.en or name
end

return M
