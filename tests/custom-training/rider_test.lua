-- Riders (player report 2026-12-06, "Odin has nothing but a horse"): Odin rides Sleipnir, the Devil Rider's bandit its
-- bike, and the rider is another model family than its mount. The game check (2026-12-06) showed the mount does not
-- bring its rider: its own template has to be spawned beside it (catalogue rides), as the vanilla rounds list both; it
-- then stands on the floor, and the session seats it on its mount (catalogue seat, game.seat), once. With the
-- catalogue's brings it is left alone: not retired, not moved, held with its mount in
-- Passive; in a round, a rider whose mount fell does not keep the round from coming back, and it goes when the new
-- mount comes with its own.
local session_module = require("ct_session")
local api = require("ct_api")
local T = "terR"
local FLOOR, SADDLE = 10000, 250
local function make_catalogue(brings, rides, seat, bomb_stays)
    return { territory = T, base = { { id = "mobcolvr_Rat", level = 20 } }, opponents = {
        { id = "mobcolvr_Rat", spec = "EN0001_00_Rat", label = "$en_Rat", name = "Rat", category = 3, level = 20, slot = 0, home = {} },
        { id = "mobcolvr_Bomb", spec = "EN0002_00_Bomb", label = "$en_Bomb", name = "Bomb", category = 3, level = 25, slot = 0, home = {},
          stays = bomb_stays },
        { id = "mobcolvr_Mount", spec = "SU2015_01_Mount", chara = "SU2015_01_Mount", label = "$en_Rider", name = "Rider",
          category = 5, level = 70, slot = 0, home = {}, brings = brings, rides = rides, seat = seat },
    }, courses = {
        { id = "COL_R", label = "$course_R", name = "Summon Entity: Rider", tab = 1, rounds = {
            { id = "terR_010", number = 1, mobs = { { "mobcolvr_Mount", 1, 50, "SU2015_01_Mount", "mobcolvr_Mount" } }, waves = {} },
        } },
    } }
end
local names = { "mobcolvr_Bomb", "mobcolvr_Mount", "mobcolvr_Rat", "mobcolvr_Rider" }
local index_of = {}
for i, n in ipairs(names) do index_of[n] = i end
local spec_of = { mobcolvr_Rat = "EN0001_00_Rat", mobcolvr_Bomb = "EN0002_00_Bomb", mobcolvr_Mount = "SU2015_01_Mount",
                  mobcolvr_Rider = "SU2010_01_Rider" }
local size = { EN0001_00_Rat = { half = 60, radius = 40 }, EN0002_00_Bomb = { half = 60, radius = 60 },
               SU2015_01_Mount = { half = 200, radius = 300 }, SU2010_01_Rider = { half = 150, radius = 60 } }
local world = { enemies = {}, n = 0, slots = {}, removed = {} }
local function add(spec, x, y, z)
    world.n = world.n + 1
    local a = { name = "E" .. world.n, spec = spec, hp = 100, max = 100, x = x or 0, y = y or 0, z = z or (FLOOR + 300), moves = 0 }
    world.enemies[#world.enemies + 1] = a
    return a
end
local function all(spec)
    local list = {}
    for _, e in ipairs(world.enemies) do if e.spec == spec then list[#list + 1] = e end end
    return list
end
_G.CustomTrainingFindWaves = function() return "found" end
_G.CustomTrainingSetWave = function(slot, index) world.slots[slot] = names[index]; return true end
_G.CustomTrainingGetDifficulty, _G.CustomTrainingSetDifficulty = nil, nil
local game = {
    enemies = function() return world.enemies end,
    territory_of = function() return T end,
    name_of = function(a) return a.name end,
    spec = function(a) return a.spec end,
    hp = function(a) return a.hp, a.max end,
    refill = function(a) a.hp = a.max end,
    hold = function(a, passive) a.held = passive end,
    stash = function(a, spot) a.stashed = true; return spot or {} end,
    untarget = function(a) a.untargeted = true; return true end,
    in_battle = function() return true end,
    -- A wave brings only its own template (the game check, 2026-12-06: Sleipnir came alone), and a rider spawned from
    -- its own wave stands on the floor, in either order: only seat puts it on its mount.
    spawn_wave = function(t, w)
        local spec = spec_of[world.slots[w]]
        if spec then
            add(spec, 1000 * world.n, 0, spec == "SU2010_01_Rider" and FLOOR + 150 or FLOOR + 300)
        end
        return { "x" }
    end,
    remove = function(t, a)
        for i, e in ipairs(world.enemies) do
            if e == a then table.remove(world.enemies, i); world.removed[#world.removed + 1] = a; return true end
        end
        return false
    end,
    lookup = function() return nil end,
    fname_index = function(name) return index_of[name] end,
    keys_down = function() return {} end,
    party = function() return {} end,
    set_hp_percent = function() end,
    refill_mp = function() return 0 end,
    show_panel = function() return true end,
    hide_panel = function() end,
    pause = function() end,
    location = function(a) return { X = a.x, Y = a.y, Z = a.z } end,
    move_to = function(a, spot) a.x, a.y, a.z = spot.X, spot.Y, spot.Z; a.moves = a.moves + 1; return true end,
    floor_z = function() return FLOOR end,
    clear_way = function() return true end,
    size = function(a) return size[a.spec] end,
    seat = function(r, mount, socket)
        r.riding, r.socket, r.seats = mount, socket, (r.seats or 0) + 1
        r.x, r.y, r.z = mount.x, mount.y, mount.z + SADDLE
        return true
    end,
}
local clock = 0

-- Bomb first, then the mount chosen: a change, so the 8 s window for late adds of the Bomb is open.
local function start(brings, behaviour, seat, bomb_stays)
    world.enemies, world.removed = {}, {}
    add("EN0001_00_Rat", 0, 0, FLOOR + 60) -- the course's opening enemy: the anchor
    local logged = {}
    local settings = { opponent = "mobcolvr_Bomb", count = 1, group = "", mode = "opponents", round = "",
                       behaviour = behaviour or "aggressive", difficulty = "normal", auto_respawn = "off" }
    local s = session_module.new({ game = game, catalogue = make_catalogue(brings, brings and { "mobcolvr_Rider" } or nil, seat == nil and "Attach_Chara02" or seat or nil, bomb_stays),
        settings = settings,
        save_settings = function() end, log = function(line) logged[#logged + 1] = line end,
        clock = function() return clock end })
    s.stage_override = false
    local function tick(n) for _ = 1, n or 1 do clock = clock + 0.25; s:tick() end end
    tick(4)
    assert(#all("EN0002_00_Bomb") == 1, "the Bomb first")
    if bomb_stays ~= nil then return s, tick, logged end
    s:apply({ opponent = "mobcolvr_Mount", count = 1 }, clock)
    tick(12) -- 3 s: inside the 8 s window, and every placing pass done
    return s, tick, logged
end

-- The bug, without rides: the mount comes alone.
do
    local s, tick = start(nil)
    assert(#all("SU2015_01_Mount") == 1, "the mount came")
    assert(#all("SU2010_01_Rider") == 0, "without rides no rider (the reported bug)")
end

-- With brings: the rider stays on its mount, untouched.
do
    local s, tick, logged = start({ "SU2010_01" })
    local mount, rider = all("SU2015_01_Mount")[1], all("SU2010_01_Rider")[1]
    assert(mount and rider, "the mount and its rider")
    assert(not s.stale[rider.name] and not rider.stashed and not rider.untargeted, "the rider is not retired")
    assert(mount.z == FLOOR + 200, "the mount is put on the floor: " .. mount.z)
    assert(rider.riding == mount and rider.socket == "Attach_Chara02" and rider.seats == 1, "the rider is seated on its mount, once")
    assert(rider.moves == 0, "the rider is not placed")
    assert(s:count() == 1, "the setup is one opponent")
    local said = false
    for _, line in ipairs(logged) do if line:match("^rider\t" .. rider.name .. "\tSU2010_01_Rider\tleft on its mount$") then said = true end end
    assert(said, "the log names the rider")
    tick(40) -- past the window: still there
    assert(#all("SU2010_01_Rider") == 1 and not s.stale[rider.name], "the rider stays")
    -- Passive holds it with its mount.
    s:apply({ behaviour = "passive" }, clock)
    tick(2)
    assert(mount.held == true and rider.held == true, "Passive holds the mount and its rider")
    -- Changing away: the rider goes with its mount.
    s:apply({ behaviour = "aggressive" }, clock)
    s:apply({ opponent = "mobcolvr_Bomb", count = 1 }, clock)
    tick(8)
    assert(#all("SU2015_01_Mount") == 0 and #all("SU2010_01_Rider") == 0 and #all("EN0002_00_Bomb") == 1,
        "a change away removes the mount and its rider")
end

-- With the game's own link (native helper): asked for until he is attached, never sat there by us; and when it never
-- takes, sat there as before.
do
    local asked, takes = 0, 3
    game.link = function(r, mount)
        asked = asked + 1
        if asked < takes then return false, "not attached" end
        r.riding, r.linked = mount, true
        return true, "ok"
    end
    start({ "SU2010_01" })
    local rider = all("SU2010_01_Rider")[1]
    assert(rider.linked and asked == 3 and not rider.seats, "linked at the third try, once: " .. asked)
    asked, takes = 0, 1000
    start({ "SU2010_01" })
    rider = all("SU2010_01_Rider")[1]
    assert(not rider.linked and rider.seats == 1 and asked == 8, "never linked: sat on the mount after eight tries: " .. asked)
    game.link = nil
end

-- A round of the mount (Summon Entity: Odin): the round's rider is spawned with its mount, not as a member; the mount
-- falls and the rider stands on: the round is cleared all the same, and Respawn's new mount comes with a new rider.
do
    local s, tick = start({ "SU2010_01" })
    api.bind(s)
    assert(api.apply({ round = "terR_010" }))
    tick(8)
    assert(#all("SU2015_01_Mount") == 1 and #all("SU2010_01_Rider") == 1, "the round: one mount, one rider")
    local old_rider = all("SU2010_01_Rider")[1]
    assert(not s.stale[old_rider.name], "the round's rider kept")
    local mount = all("SU2015_01_Mount")[1]
    for i, e in ipairs(world.enemies) do if e == mount then table.remove(world.enemies, i) end end
    tick(2)
    assert(s.clear_noted, "the round is cleared with only the rider left")
    assert(api.respawn())
    tick(8)
    local riders = all("SU2010_01_Rider")
    assert(#all("SU2015_01_Mount") == 1 and #riders == 1 and riders[1] ~= old_rider, "Respawn: a new mount and its rider")
    assert(riders[1].riding == all("SU2015_01_Mount")[1], "Respawn: the new rider seated on the new mount")
    -- ct_auto_respawn on: the mount falls, the round comes back by itself, and the old rider goes.
    s.settings.auto_respawn = "on"
    old_rider, mount = riders[1], all("SU2015_01_Mount")[1]
    for i, e in ipairs(world.enemies) do if e == mount then table.remove(world.enemies, i) end end
    tick(8)
    riders = all("SU2010_01_Rider")
    assert(#all("SU2015_01_Mount") == 1 and #riders == 1 and riders[1] ~= old_rider, "auto respawn: the old rider replaced")
end

-- A mount without a seat in the catalogue: its rider is spawned and left alone, not seated.
do
    local s, tick = start({ "SU2010_01" }, nil, false)
    local rider = all("SU2010_01_Rider")[1]
    assert(rider and not rider.riding and not s.stale[rider.name], "no seat: the rider stands, kept")
end

-- The shipped catalogue: both Odins bring Odin (SU2010_01) and the Devil Rider its bandit (EN0008_02); Odin's rounds
-- are offered with Sleipnir alone (the vanilla round's Odin is the rider Sleipnir brings).
do
    local cat = require("ct_catalogue")
    local by_id = {}
    for _, o in ipairs(cat.opponents) do by_id[o.id] = o end
    for _, id in ipairs({ "mobcolvr_SU2015_00_Sleipnir_Standard_00", "mobcolvr_SU2015_01_Sleipnir_GilQuest_00" }) do
        local o = by_id[id]
        assert(o and o.brings and o.brings[1] == "SU2010_01" and #o.brings == 1, id .. " brings Odin")
        assert(o.seat == "Attach_Chara02", id .. " seats Odin at Attach_Chara02 (the vanilla course's socket)")
    end
    local devil = by_id["mobcolvr_EN0200_00_DevilRide_StandardEnd2_00"]
    assert(devil and devil.brings and devil.brings[1] == "EN0008_02", "the Devil Rider brings its rider")
    assert(devil.seat == "Attach_Chara02", "the Devil Rider seats its bandit at Attach_Chara02")
    assert(not by_id["mobcolvr_SU2010_00_Odin_Standard_00"] and not by_id["mobcolvr_SU2010_01_Odin_GilQuest_00"],
        "Odin alone is still not offered (never appears spawned alone)")
    local odin_rounds = {}
    for _, c in ipairs(cat.courses) do
        for _, r in ipairs(c.rounds) do
            for _, m in ipairs(r.mobs) do
                assert(not m[1]:match("SU2010_") and m[1] ~= "mobcolvr_EN0008_02_Vice_VariationB_00",
                    r.id .. " spawns a rider beside its mount")
                if m[1] == "mobcolvr_SU2015_00_Sleipnir_Standard_00" then odin_rounds[r.id] = #r.mobs end
            end
        end
    end
    for _, id in ipairs({ "terVR_COL30_SUMMON_Odin_010", "terVR_COL30_EXTRA_14_100", "terVR_COL30_EXTRA_15_100" }) do
        assert(odin_rounds[id] == 1, id .. ": Sleipnir alone")
    end
end

-- Out of its own hole (Mu, catalogue stays): the hole stays at the spawn spot, so the opponent is left where the game
-- put it, never spread or grounded, and counts as placed (Passive holds it). Without stays the same spawn is moved.
do
    local s, tick, logged = start(nil, nil, nil, true)
    local bomb = all("EN0002_00_Bomb")[1]
    tick(12)
    assert(bomb.moves == 0 and bomb.z == FLOOR + 300, "a staying opponent is not moved")
    assert(s.placed[bomb.name] and s.placed[bomb.name].tries > 0, "it counts as placed")
    local said = 0
    for _, line in ipairs(logged) do if line == "stays	" .. bomb.name .. "	at its hole" then said = said + 1 end end
    assert(said == 1, "the log says so once: " .. said)
    s:apply({ behaviour = "passive" }, clock)
    tick(2)
    assert(bomb.held == true, "Passive holds it")
    local _, tick2 = start(nil, nil, nil, false)
    tick2(12)
    assert(all("EN0002_00_Bomb")[1].moves > 0, "without stays the Bomb is placed")
end

-- The shipped catalogue: Mu and Mi stay at their hole.
do
    local cat = require("ct_catalogue")
    for _, o in ipairs(cat.opponents) do
        if o.spec:match("^EN2204_0[01]_") then assert(o.stays == true, o.id .. " stays at its hole") end
    end
end
