-- The stage picker's words in the game's text language (1.0.6), through su_lang (the UI part); English when that isn't
-- there. Stage names are places, so the game's own place names are used where it has one (fetched by key in the
-- player's language; `ja` beside a key is only the fallback). Japanese marked "ours" is our own, for a native speaker to
-- check. English is exactly as before 1.0.6: the stages' English names (stages/data.lua) are also their keys in
-- stages-choices.txt and the logs, and stay so. Call t and stage_name on the game thread; entry is plain data.
local M = {}

M.WORDS = {
    prompt = { en = "Choose a stage", ja = "ステージを選択してください" },          -- ours, as the game's "〜を選択してください"
    combat_simulator = { en = "Combat Simulator", key = "$menu_map_report_page_battlesimulator", ja = "バトルシミュレーター" },
    replay = { en = "Replay: {stage}", ja = "前回: {stage}" },                       -- ours: the last stage picked
}

-- By stage id (stages/data.lua): the place's key in the game's resident text, and its Japanese.
M.STAGES = {
    grasslands = { en = "Grasslands", key = "$map1200", ja = "グラスランドエリア" },
    junon = { en = "Junon", key = "$map1350", ja = "ジュノン" },
    corel = { en = "Corel", key = "$menu_map_researchtarget_areaname_03", ja = "コレルエリア" },
    gongaga = { en = "Gongaga", key = "$menu_map_researchtarget_areaname_04", ja = "ゴンガガエリア" },
    cosmo = { en = "Cosmo Canyon", key = "$map2510", ja = "コスモキャニオン" },
    nibel = { en = "Nibel", key = "$menu_map_researchtarget_areaname_06", ja = "ニブルエリア" },
    lifestream = { en = "Inside the Lifestream", ja = "ライフストリームの中" },          -- ours: no place name
    space_rock = { en = "Edge of Creation", ja = "世界の果て" },                      -- ours: no place name
    mythril_golem = { en = "Mythril Mine", key = "$map1230", ja = "ミスリルマイン" },
    grasptropod = { en = "Costa del Sol", key = "$map2110", ja = "コスタ・デル・ソル" },
    anuran_suppressor = { en = "Corel Desert", key = "$TravelCameraman_Window_CORLA", ja = "コレルエリア（砂漠）" },
    gi_nattak = { en = "Cave of the Gi", key = "$map2550", ja = "ギ族の洞窟" },
    galian_beast = { en = "Shinra Manor", key = "$map2650", ja = "神羅屋敷" },
    gilgamesh = { en = "Gilgamesh's Island", key = "$map0110", ja = "ギルガメッシュ・アイランド" },
    gilgamesh_garden = { en = "Gilgamesh's Garden", ja = "ギルガメッシュ庭園" },        -- ours (the intel report's 庭園)
    midgar_outskirts = { en = "Midgar Outskirts", ja = "ミッドガル郊外" },              -- ours
    red_dragon = { en = "Temple of the Ancients", key = "$map3110", ja = "古代種の神殿" },
}
local BY_NAME = {}
for id, s in pairs(M.STAGES) do
    M.WORDS["stage_" .. id] = s
    BY_NAME[s.en] = id
end

local ok, su_lang = pcall(require, "su_lang")
local L = (ok and type(su_lang) == "table") and su_lang.words(M.WORDS, "stages") or nil

function M.t(name, values)
    if L then return L:t(name, values) end
    local w = M.WORDS[name]
    local text = w and w.en or name
    return values and (text:gsub("{([%w_]+)}", function(k)
        local v = values[k]
        if v == nil then return nil end
        return tostring(v)
    end)) or text
end

-- A stage's words by its id or English name: { en, key, ja }, or nil (plain data, any thread).
function M.entry(id_or_name)
    return M.STAGES[id_or_name] or M.STAGES[BY_NAME[id_or_name] or ""]
end

-- A stage's name in the language, by its id or English name; an unknown one as it is.
function M.stage_name(id_or_name, english)
    local entry = M.entry(id_or_name)
    if not entry then return english or id_or_name end
    if L and not L:english() then
        return L:t("stage_" .. (M.STAGES[id_or_name] and id_or_name or BY_NAME[id_or_name]))
    end
    return english or entry.en
end

-- A picker row's text: the simulator's own stage, a stage, or "Replay: <stage>" (stages.rules options keep their
-- English name, for the log and the tests).
function M.option(option, vanilla)
    if option.id == vanilla then
        if L and not L:english() then return M.t("combat_simulator") end
        return option.name
    end
    local entry = M.entry(option.id)
    if not entry or not L or L:english() then return option.name end
    local name = M.stage_name(option.id)
    if option.replay then return M.t("replay", { stage = name }) end
    return name
end

return M
