-- The simulator with its sky replaced by another mod ("VR Lighting Change", player report 2026-12-13), against the real
-- game.lua over a stand-in for UE4SS.
local catalogue = require("stages.data")
local VR = catalogue.vr_stage
local function eq(a, b, what) if a ~= b then error(what .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2) end end
local saved = { FindAllOf = rawget(_G, "FindAllOf"), StaticFindObject = rawget(_G, "StaticFindObject") }
local L = "/Game/Level/Game/Field/0001-WORLD/Layout/Lighting/"
local streams, searches, by_path = {}, 0, {}
local function level(package, visible)
    local s = { package = package, visible = visible ~= false, asked = nil }
    function s:IsValid() return true end
    function s:GetWorldAssetPackageFName() return { ToString = function() return package end } end
    function s:GetFullName() return "LevelStreamingDynamic /W." .. package end
    function s:GetAddress() return s end
    function s:IsLevelLoaded() return true end
    function s:IsLevelVisible() return s.visible end
    function s:SetShouldBeVisible(on) s.asked = on; s.visible = on end
    streams[#streams + 1] = s; by_path["/W." .. package] = s
    return s
end
_G.FindAllOf = function(class) if class == "LevelStreamingDynamic" then searches = searches + 1; return streams end return {} end
_G.StaticFindObject = function(path) return by_path[path] end
package.loaded["stages.game"] = nil
local game = require("stages.game")
local function start(...) streams, searches, by_path = {}, 0, {}; game.forget_visit(); for _, p in ipairs({ ... }) do level(p) end end
local LIGHT, EFFECT = "/Game/x/0000-COMON_VR_Light", "/Game/x/0000-COMON_VR_Effect"
local function first(limit)
    for t = 0, limit do for _ = 1, 10 do
        local ok, count, note = game.simulator_shown(VR, t)
        if ok then return t, count, note end
    end end
end

start(LIGHT, EFFECT, L .. "VR/0001-WORLD_VRSky")
local t, count, note = first(60)
eq(t, 0, "untouched: at once"); eq(count, 3, "all three"); eq(note, nil, "nothing to report"); eq(searches, 1, "one search")

start(LIGHT, EFFECT, L .. "Other/0001-WORLD_OtherSky_Black", L .. "0001-WORLD_SkySetting", "/Game/x/1300-JUNOA_Terrain",
    "/Temp/SimStage_gi_nattak_5_1/0001-WORLD_MountSky_Cave_SimStage_gi_nattak_5_1")
local hidden = level(L .. "Grass/0001-WORLD_GrassSky_Day", false)
t, count, note = first(60)
eq(t, game.SKY_PATIENCE, "another sky: a short wait"); eq(count, 3, "its sky counts"); eq(note ~= nil, true, "logged")
eq(game.set_dressing_hidden(VR, true, true), 3, "its sky goes with the rest")
eq(streams[3].asked, false, "the replacement hidden"); eq(streams[4].asked, nil, "the table of skies left alone")
eq(streams[5].asked, nil, "other levels left alone"); eq(streams[6].asked, nil, "our stage's own sky left alone")
eq(hidden.asked, nil, "a sky that wasn't showing left alone")
game.set_dressing_hidden(VR, false, true)
eq(streams[3].asked, true, "put back after the visit")

start(LIGHT, EFFECT, L .. "Other/0001-WORLD_OtherSky_Black")
first(60); eq(game.set_dressing_hidden(VR, true, false), 2, "a stage without a sky keeps the one there")

-- The game's own sky a little late: its own is used, the field's sky is not touched.
start(LIGHT, EFFECT, L .. "SouthSea/0001-WORLD_CostaSky_Day")
eq(game.simulator_shown(VR, 0), false, "wait"); eq(game.simulator_shown(VR, 2), false, "still")
level(L .. "VR/0001-WORLD_VRSky"); eq(game.simulator_shown(VR, 3), true, "the own sky")
game.set_dressing_hidden(VR, true, true); eq(streams[3].asked, nil, "the field's sky left alone")

-- The effect level comes last, up to about 10 s in: still waited for.
start(LIGHT, L .. "VR/0001-WORLD_VRSky")
for s = 0, 10 do eq((game.simulator_shown(VR, s)), false, "effect not in yet") end
level(EFFECT); t, count, note = game.simulator_shown(VR, 11); eq(t, true, "effect in"); eq(note, nil, "as usual")

start(LIGHT, L .. "VR/0001-WORLD_VRSky"); eq((first(60)), game.LEVELS_PATIENCE, "never comes: bounded")
start(); eq((first(60)), game.LEVELS_PATIENCE, "none at all: bounded")

game.forget_visit()
for _, k in ipairs({ "FindAllOf", "StaticFindObject" }) do _G[k] = saved[k] end
package.loaded["stages.game"] = nil
