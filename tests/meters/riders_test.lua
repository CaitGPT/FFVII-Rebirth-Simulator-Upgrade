-- A rider and its mount share one HP bar and must count once (Devil Rider, 2026-12-25: the damage meter doubled).
local Tracker = require("meters_tracker")
local party = { { id = "Cloud", hp = 5000, max = 5000, names = { "Cloud" } } }
local function enemy(key, chara, hp, max, name) return { key = key, name = name or ("mob_" .. chara), chara = chara, hp = hp, max = max or 34145 } end
local function run(native, ...)
    local t = Tracker.new(5)
    for i, step in ipairs({ ... }) do
        t:tick({ now = i, native = native, behaviour = "aggressive", party = party, enemies = step[1], hits = step[2] })
    end
    return t:snapshot(select("#", ...)).kinds.damage
end
local function hit(amount, target) return { damage = amount, causer = "Cloud", target = target, heal = false } end

for _, p in ipairs({
    { "EN0008_02_Vice_VariationB_C_1", "EN0200_00_DevilRide_StandardEnd2_C_2" },
    { "SU2010_00_Odin_Standard_C_1", "SU2015_00_Sleipnir_Standard_C_2" },
    { "SU2010_01_Odin_GilQuest_C_1", "SU2015_01_Sleipnir_GilQuest_C_2" },
    { "EB0007_10_Corneo_Colosseum_C_1", "EB0007_10_Aps_ColosseumEnd2_C_2" },
    { "EN2256_00_Adamantaimai_Moss_C_1", "EN2256_00_Adamantaimai_StandardEnd2_C_2" },
    { "EN0007_01_Soldier3rd_Locche_C_1", "VE1004_01_ArmoredShinrabike_Locche_C_2" },
}) do
    local rider, mount = p[1], p[2]
    local function both(hp, rider_first)
        local r, m = enemy("r", rider, hp), enemy("m", mount, hp)
        return rider_first and { r, m } or { m, r }
    end
    for _, first in ipairs({ true, false }) do
        -- Hits named after either of the two are credited; nothing is left Unattributed.
        local d = run(true, { both(30000, first) }, { both(29000, first), { hit(1000, "mob_" .. mount) } },
            { both(28500, first), { hit(500, "mob_" .. rider) } })
        assert(d.total == 1500 and d.by_source.Cloud == 1500 and not d.by_source.Unattributed, rider)
        assert(run(false, { both(30000, first) }, { both(29000, first) }).total == 1000, rider .. " without hit events")
        -- The killing blow, with the two leaving the list in different readings.
        d = run(true, { both(900, first) }, { both(0, first), { hit(4000, "mob_" .. mount) } }, { { enemy("r", rider, 0) } }, { {} })
        assert(d.total == 900 and d.by_source.Cloud == 900, rider .. " killed")
        assert(run(false, { both(900, first) }, { { enemy("r", rider, 900) } }, { {} }).total == 900, rider .. " left later")
    end
end

local BANDIT, BIKE = "EN0008_02_Vice_VariationB_C_1", "EN0200_00_DevilRide_StandardEnd2_C_2"
-- On foot he has his own HP and counts; once seated, taking the bike's HP is no damage.
local d = run(true, { { enemy("r", BANDIT, 4000, 4000), enemy("m", BIKE, 34145) } },
    { { enemy("r", BANDIT, 3700, 4000), enemy("m", BIKE, 34145) }, { hit(300, "mob_" .. BANDIT) } },
    { { enemy("r", BANDIT, 34145), enemy("m", BIKE, 34145) } },
    { { enemy("r", BANDIT, 34000), enemy("m", BIKE, 34000) }, { hit(145, "mob_" .. BIKE) } })
assert(d.total == 445 and d.by_source.Cloud == 445 and not d.by_source.Unattributed)
assert(run(false, { { enemy("r", BANDIT, 1000, 4000), enemy("m", BIKE, 34145) } },
    { { enemy("r", BANDIT, 34145), enemy("m", BIKE, 34145) } }).total == 0, "seated at low HP: nothing dealt")
-- Another bandit of the same name on foot counts for himself, and so do two ordinary enemies with equal HP.
d = run(true, { { enemy("r", BANDIT, 30000), enemy("m", BIKE, 30000), enemy("x", BANDIT, 4000, 4000) } },
    { { enemy("r", BANDIT, 29000), enemy("m", BIKE, 29000), enemy("x", BANDIT, 3800, 4000) },
        { hit(1000, "mob_" .. BIKE), hit(200, "mob_" .. BANDIT) } })
assert(d.total == 1200 and d.by_source.Cloud == 1200)
-- The same, when the first bandit was on foot before: the second one's hits are still his.
d = run(true, { { enemy("r", BANDIT, 4000, 4000), enemy("m", BIKE, 30000), enemy("x", BANDIT, 4000, 4000) } },
    { { enemy("r", BANDIT, 30000), enemy("m", BIKE, 30000), enemy("x", BANDIT, 4000, 4000) } },
    { { enemy("r", BANDIT, 30000), enemy("m", BIKE, 30000), enemy("x", BANDIT, 3800, 4000) }, { hit(200, "mob_" .. BANDIT) } })
assert(d.total == 200 and d.by_source.Cloud == 200)
assert(run(true, { { enemy("a", "EN0001_00_Rat_C_1", 500, 500), enemy("b", "EN0001_00_Rat_C_2", 500, 500) } },
    { { enemy("a", "EN0001_00_Rat_C_1", 400, 500), enemy("b", "EN0001_00_Rat_C_2", 400, 500) } }).total == 200)
-- Palmer in his mech has HP of his own (no OwnerHPShare), equal or not.
assert(run(true, { { enemy("a", "EB2100_01_Palmer_Standard_C_1", 500), enemy("b", "EB2100_00_PalmerMech_Standard_C_2", 500) } },
    { { enemy("a", "EB2100_01_Palmer_Standard_C_1", 400), enemy("b", "EB2100_00_PalmerMech_Standard_C_2", 400) } }).total == 200)
-- Clearing mid-fight (F5) goes on counting once.
local t = Tracker.new(5)
local function tick(now, hp) t:tick({ now = now, native = false, behaviour = "aggressive", party = party,
    enemies = { enemy("r", BANDIT, hp), enemy("m", BIKE, hp) } }) end
tick(1, 30000); tick(2, 29000); t:reset(); tick(3, 28000)
assert(t:snapshot(3).kinds.damage.total == 1000)
