-- The development record (perf, 1.0.4). session.status (ct-state.json, written only on a development install) holds
-- damage-source counts, and each count is a FindAllOf (~0.2 s on the game thread): every 2 s in a course, plus one
-- for the shown ones and one per replaced enemy at each opponent change or Respawn. On a player's install
-- (diagnostics = false) none of those searches run; the course itself plays the same.
local session_module = require("ct_session")
local T = "terD"
local catalogue = { territory = T, base = { { id = "mobcolvr_A", level = 20 } },
  opponents = {
    { id = "mobcolvr_A", spec = "EN0001_00_Rat", label = "$en_Rat", category = 3, level = 20, slot = 0, home = {} },
} }
local saved = {}
for _, name in ipairs({ "CustomTrainingFindWaves", "CustomTrainingSetWave", "CustomTrainingGetDifficulty",
        "CustomTrainingSetDifficulty" }) do saved[name] = rawget(_G, name) end
_G.CustomTrainingFindWaves = nil -- only the base slot
_G.CustomTrainingSetWave = nil
_G.CustomTrainingGetDifficulty = function() return 1, 1, 0, 1 end
_G.CustomTrainingSetDifficulty = function() return true end

local function run(diagnostics)
    local world = { enemies = {}, n = 0, searches = 0, destroyed = 0 }
    local function add(spec)
        world.n = world.n + 1
        local a = { name = "E" .. world.n, spec = spec, hp = 100, max = 100 }
        world.enemies[#world.enemies + 1] = a
        return a
    end
    local function search() world.searches = world.searches + 1; return {} end
    local game = {
        enemies = function() return world.enemies end,
        territory_of = function() return T end,
        name_of = function(a) return a.name end,
        spec = function(a) return a.spec end,
        hp = function(a) return a.hp, a.max end,
        refill = function(a) a.hp = a.max end,
        hold = function(a, passive) a.held = passive end,
        stash = function(a, spot) a.stashed = true; return spot or {} end,
        untarget = function() return true end,
        in_battle = function() return #world.enemies > 0 end,
        spawn_wave = function() add("EN0001_00_Rat"); return { "x" } end,
        remove = function(_, a)
            for i, e in ipairs(world.enemies) do if e == a then table.remove(world.enemies, i); return true end end
            return false
        end,
        lookup = function() return nil end,
        fname_index = function() return 100 end,
        keys_down = function() return {} end,
        party = function() return {} end,
        set_hp_percent = function() end,
        refill_mp = function() return 0 end,
        show_panel = function() return true end,
        hide_panel = function() end,
        pause = function() end,
        -- the searches
        damage_source_count = function() search(); return 0 end,
        damage_sources_left = function() search(); return 0 end,
        shown_damage_sources = function() search(); return {} end,
        owned_damage_sources = function() search(); return {} end,
        damage_source_owners = function() search(); return {} end,
        -- the clean-up that stays (not a search)
        clear_damage_sources = function() world.destroyed = world.destroyed + 1; return true end,
    }
    local clock = 0
    local settings = { opponent = "mobcolvr_A", count = 1, behaviour = "passive", difficulty = "normal" }
    local s = session_module.new({ game = game, catalogue = catalogue, settings = settings,
        save_settings = function() end, log = function() end, clock = function() return clock end,
        diagnostics = diagnostics })
    add("EN0001_00_Rat") -- the course's opening enemy
    for _ = 1, 30 do clock = clock + 0.2; s:tick() end   -- 6 s of a course
    assert(s.active, "the course runs")
    s:respawn(clock)                                       -- replaces what is there
    for _ = 1, 10 do clock = clock + 0.2; s:tick() end
    return world, s
end

local on, s_on = run(nil)          -- default: a development install's record, as before
assert(on.searches >= 4, "with the record: damage-source searches, got " .. on.searches)
assert(s_on.status and s_on.status.active == true and s_on.status.damage_sources ~= nil, "the record is kept")
local off, s_off = run(false)      -- a player's install
assert(off.searches == 0, "without the record: no damage-source search, got " .. off.searches)
assert(s_off.active and next(s_off.status) == nil, "the course runs; no record built")
assert(off.destroyed == on.destroyed and off.destroyed > 0, "a replaced enemy's damage sources are still cleared")
assert(#off.enemies == #on.enemies, "the same fight either way")

for name, value in pairs(saved) do _G[name] = value end
