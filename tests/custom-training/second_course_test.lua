-- A course given up, then Custom Training started again (1.0.0: every second start froze on "begin" and the game
-- exited a minute later, 2026-11-27/29). Giving up frees the fight's actors, the party's too. The new course's first
-- tick placed its enemies around the party of the last tick it had seen, the given-up course's Cloud, and read his
-- location: a call on a freed actor, which crashes inside UE4SS and which pcall can't catch.
-- Here a freed actor counts every read, and the second course must make none.
local session_module = require("ct_session")
local T = "terS"
local FLOOR = 10000
local catalogue = { territory = T, base = { { id = "mobcolvr_Zu", level = 20 } }, opponents = {
    { id = "mobcolvr_Zu", spec = "EN2200_00_Zu", label = "$en_Zu", category = 3, level = 20, slot = 0, home = {} },
} }
local world = { enemies = {}, n = 0, freed_reads = 0, in_battle = true, party = nil }
local function touch(a)
    if type(a) == "table" and a.freed then
        world.freed_reads = world.freed_reads + 1
        world.last_freed = a.name
    end
    return a
end
local function add(z)
    world.n = world.n + 1
    local a = { name = "Zu" .. world.n, spec = "EN2200_00_Zu", hp = 100, max = 100, x = 0, y = 0, z = z or (FLOOR + 300) }
    world.enemies[#world.enemies + 1] = a
    return a
end
local function new_party(tag)
    local cloud = { name = "Cloud" .. tag, spec = "PC0000", x = 300, y = 0, z = FLOOR + 88 }
    world.party = { { id = "Cloud", actor = cloud, kind = 0, hp = 100, max = 100 } }
    return cloud
end
_G.CustomTrainingFindWaves = function() return "found" end
_G.CustomTrainingSetWave = function() return true end
_G.CustomTrainingGetDifficulty, _G.CustomTrainingSetDifficulty = nil, nil
local game = {
    enemies = function() return world.enemies end,
    territory_of = function(a) touch(a); return T end,
    name_of = function(a) touch(a); return a.name end,
    spec = function(a) touch(a); return a.spec end,
    hp = function(a) touch(a); return a.hp, a.max end,
    refill = function(a) touch(a); a.hp = a.max end,
    hold = function(a) touch(a) end,
    stash = function(a, spot) touch(a); a.x = 99999; return spot or {} end,
    untarget = function(a) touch(a); return true end,
    in_battle = function() return world.in_battle end,
    spawn_wave = function() add(); return { "x" } end,
    remove = function(_, a) touch(a); return true end,
    lookup = function() return nil end,
    fname_index = function() return 1 end,
    keys_down = function() return {} end,
    party = function()
        local list = {}
        for _, m in ipairs(world.party or {}) do list[#list + 1] = m end
        return list
    end,
    set_hp_percent = function(a) touch(a) end,
    clear_bad_status = function(a) touch(a); return {} end,
    keep_reraise = function(a) touch(a); return false end,
    LETHAL_STATUSES = {},
    full_mp = function() end,
    refill_mp = function() return 0 end,
    show_panel = function() return true end,
    hide_panel = function() end,
    pause = function() end,
    location = function(a) touch(a); return { X = a.x, Y = a.y, Z = a.z } end,
    move_to = function(a, spot) touch(a); a.x, a.y, a.z = spot.X, spot.Y, spot.Z; return true end,
    floor_z = function(context, spot, ignore)
        touch(context)
        for _, o in ipairs(ignore or {}) do touch(o) end
        return FLOOR
    end,
    clear_way = function(context) touch(context); return true end,
    size = function(a) touch(a); return { half = 80, radius = 60 } end,
    hidden = function(a) touch(a); return false end,
    battle_spec = function(a) touch(a); return nil end,
    controller = function() return nil end,
}
local clock = 0
local settings = { opponent = "mobcolvr_Zu", count = 1, group = "", mode = "opponents", round = "", behaviour = "passive",
    difficulty = "normal" }
local logged = {}
local s = session_module.new({ game = game, catalogue = catalogue, settings = settings, save_settings = function() end,
    log = function(line) logged[#logged + 1] = line end, clock = function() return clock end })

local function run(seconds)
    for _ = 1, math.floor(seconds / 0.25) do clock = clock + 0.25; s:tick() end
end

-- Course 1: the opening Zu (the anchor), a Zu spawned for the setup, Cloud.
local cloud1 = new_party("A")
add(FLOOR + 60)
s:tick()
run(4)
assert(s.active, "the first course runs")
assert(world.freed_reads == 0, "nothing freed yet")

-- Given up: the fight ends, its actors are freed (the enemies leave the battle, the party actors die with the fight).
for _, e in ipairs(world.enemies) do e.freed = true end
world.enemies, world.in_battle = {}, false
cloud1.freed = true
world.party = nil
run(4)
assert(not s.active, "the course is over once its enemies have been gone 3 s out of battle")
assert(world.freed_reads == 0, "the course's end reads no freed actor (" .. tostring(world.last_freed) .. ")")
assert(s.party_members == nil, "no party actor kept after the course")

-- Course 2: a new Cloud and a new opening Zu, in battle again. The first tick must not touch course 1's Cloud.
new_party("B")
world.in_battle = true
add(FLOOR + 60)
s:tick()
assert(s.active, "the second course begins")
assert(world.freed_reads == 0, "the second course's first tick read a freed actor: " .. tostring(world.last_freed))
run(4)
assert(world.freed_reads == 0, "the second course read a freed actor: " .. tostring(world.last_freed))
assert(s.party_members == nil, "no party actor kept between ticks")

-- And a third, straight after another give-up (the repro gave up and restarted several times).
for _, e in ipairs(world.enemies) do e.freed = true end
for _, m in ipairs(world.party) do m.actor.freed = true end
world.enemies, world.in_battle, world.party = {}, false, nil
run(4)
new_party("C")
world.in_battle = true
add(FLOOR + 60)
s:tick()
run(4)
assert(s.active and world.freed_reads == 0, "the third course read a freed actor: " .. tostring(world.last_freed))
