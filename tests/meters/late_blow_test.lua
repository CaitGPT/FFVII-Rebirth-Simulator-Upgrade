-- The killing blow's hit event a reading or more after the opponent has left (2026-12-25: a Flan's last 63 HP missing).
local Tracker = require("meters_tracker")
local party = { { id = "Cloud", hp = 5000, max = 5000, names = { "Cloud" } } }
local function foe(hp, key) return { key = key or "f", name = "flan", chara = "EN2210_00_Flan_C_1", hp = hp, max = 675 } end
local function hit(amount) return { { damage = amount, causer = "Cloud", target = "flan", heal = false } } end
local function run(...)
    local t = Tracker.new(5)
    for _, s in ipairs({ ... }) do
        if s.outgoing then t:outgoing() end
        if s.reset ~= nil then t:reset(s.reset) end
        t:tick({ now = s[1], native = s.native ~= false, behaviour = "aggressive", party = party, enemies = s[2], hits = s[3] })
    end
    local d = t:snapshot(10).kinds.damage
    return d.total, d.by_source.Cloud or 0
end
local function same(total, cloud, a, b, why) assert(a == total and b == cloud, why .. ": " .. a .. ", " .. b) end
local start, down = { 1, { foe(675) } }, { 1.2, { foe(63) }, hit(612) }
local function check(total, why, ...) local a, b = run(start, down, ...); same(total, total, a, b, why) end
check(675, "in the same reading", { 1.4, {}, hit(340) }, { 1.6, {} })
check(675, "one reading late, overkill", { 1.4, {} }, { 1.6, {}, hit(340) }, { 1.8, {} })
check(675, "counted once", { 1.4, {} }, { 1.6, {}, hit(340) }, { 1.8, {}, hit(340) })
check(675, "in two parts", { 1.4, {}, hit(20) }, { 1.6, {}, hit(340) })
check(612, "left without a blow", { 1.4, {} }, { 1.6, {} }, { 3, {} })
check(612, "too late", { 1.4, {} }, { 2.6, {} }, { 2.8, {}, hit(340) })
check(612, "taken away by a respawn", { 1.4, {}, nil, outgoing = true }, { 1.6, {}, hit(340) })
check(0, "numbers cleared meanwhile", { 1.4, {} }, { 1.6, {}, hit(340), reset = false })
-- Another opponent of that name is in the fight: the hit is its own, and it stays known.
check(652, "the name is taken again", { 1.4, {} }, { 1.6, { foe(675, "g") } }, { 1.8, { foe(635, "g") }, hit(40) })
