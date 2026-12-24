-- The opening enemy and replaced ones stay put away (player report 2026-12-23: "the Zu that is there at the start stays
-- in the middle of the arena"). The panel opened at once pauses the game; the enemy's own set-up runs on when it closes
-- and puts the enemy back in the arena, shown.
local session_module = require("ct_session")
local T = "terR"
local function catalogue()
    return { territory = T, base = { { id = "mobcolvr_Rat", level = 20 } }, opponents = {
        { id = "mobcolvr_Rat", spec = "EN0001_00_Rat", label = "$en_Rat", name = "Rat", category = 3, level = 20, slot = 0, home = {} },
    }, courses = {} }
end
_G.CustomTrainingFindWaves, _G.CustomTrainingSetWave = nil, nil
_G.CustomTrainingGetDifficulty, _G.CustomTrainingSetDifficulty = nil, nil
local world, paused, stashes, removable
local function add(x)
    local a = { name = "E" .. (#world + 1), spec = "EN0001_00_Rat", x = x, hidden = false }
    world[#world + 1] = a
    return a
end
local game = {
    enemies = function() return world end, territory_of = function() return T end,
    name_of = function(a) return a.name end, spec = function(a) return a.spec end,
    hp = function() return 100, 100 end, refill = function() end, hold = function(a, on) a.held = on end,
    stash = function(a, spot)
        spot = spot or { X = a.x + 6000, Y = 0, Z = 0 }
        a.x, a.hidden = spot.X, true
        stashes = stashes + 1
        return spot
    end,
    hidden = function(a) return a.hidden end, untarget = function(a) a.untargeted = true; return true end,
    in_battle = function() return true end, spawn_wave = function() add(0); return { "x" } end,
    remove = function(_, a) if removable then for i, e in ipairs(world) do if e == a then table.remove(world, i) end end end; return true end,
    lookup = function() return nil end, fname_index = function() return 1 end, keys_down = function() return {} end,
    party = function() return {} end, set_hp_percent = function() end, refill_mp = function() return 0 end,
    show_panel = function() return true end, hide_panel = function() end, pause = function(on) paused = on end,
    location = function(a) return { X = a.x, Y = 0, Z = 0 } end, move_to = function() return true end,
}
local clock = 0
local function start()
    world, stashes, paused, removable = {}, 0, false, true
    local anchor = add(0)
    local s = session_module.new({ game = game, catalogue = catalogue(), settings = { opponent = "mobcolvr_Rat", count = 1,
        group = "", mode = "opponents", round = "", behaviour = "passive", difficulty = "normal", auto_respawn = "off" },
        save_settings = function() end, log = function() end, clock = function() return clock end })
    s.stage_override = false
    local function tick(n) for _ = 1, n do clock = clock + 0.25; s:tick() end end
    return s, tick, anchor
end

-- The panel open from the first moment for 20 s, then closed: the opening enemy is put away afterwards.
do
    local s, tick, anchor = start()
    tick(1)
    s:open_panel()
    assert(paused, "the panel pauses the game")
    tick(80)
    anchor.x, anchor.hidden = 0, false -- its set-up, held up by the pause
    s:close_panel("test")
    tick(12)
    assert(anchor.hidden and anchor.x == 6000, "the opening enemy is away: " .. anchor.x)
end

-- Brought back long after the six tries (shown again, or moved back): away again within about a second, and only then.
do
    local s, tick, anchor = start()
    tick(60)
    local before = stashes
    tick(40)
    assert(stashes == before, "left alone while it is away")
    anchor.hidden = false
    tick(5)
    assert(anchor.hidden, "hidden again")
    anchor.x = 0
    tick(5)
    assert(anchor.x == 6000 and stashes == before + 2, "moved away again, once each")
end

-- A replaced enemy the game is slow to remove: brought back, it is put away again at the same spot.
do
    local s, tick = start()
    tick(20)
    local old = world[2]
    removable = false
    assert(old and not old.hidden, "the chosen Rat fights")
    s:respawn(clock)
    assert(old.hidden and old.x == 6000, "replaced: away")
    old.x, old.hidden = 0, false
    tick(6)
    assert(old.hidden and old.x == 6000, "replaced: away again")
end
