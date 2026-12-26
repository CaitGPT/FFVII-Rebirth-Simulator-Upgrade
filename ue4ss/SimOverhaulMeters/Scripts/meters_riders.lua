-- Opponents that share one HP bar, counted once. The game lists a rider and its mount as two enemies, but on the mount
-- both report the mount's HP, so every hit counted twice, half of it as Unattributed (seen 2026-12-25, Devil Rider).
--
-- PAIRS: every row of the game's BattleCharaAttach table with OwnerHPShare set (Epic 1.005), by the actors' names. In
-- Custom Training only the first two are met (Odin's Gilgamesh version included); the rest can't be chosen there.
-- Palmer, Scarlet and the others in that table without the flag have HP of their own and are left alone.
-- A rider on foot also has HP of its own (Odin and the bandit until they are seated), so the HP must agree as well.
local M = {}
M.__index = M

M.PAIRS = {
    { rider = "^SU2010_%d+_Odin", mount = "^SU2015_%d+_Sleipnir" },
    { rider = "^EN0008_02_Vice_VariationB", mount = "^EN0200_00_DevilRide" },
    { rider = "^EB0007_%d+_Corneo", mount = "^EB0007_%d+_Aps" },
    { rider = "^EN2256_00_Adamantaimai_Moss", mount = "^EN2256_00_Adamantaimai_Standard" },
    { rider = "^EN0007_01_Soldier3rd_Locche", mount = "^VE1004_01_ArmoredShinrabike" },
}

local function mount_pattern(chara)
    for _, p in ipairs(M.PAIRS) do
        if type(chara) == "string" and chara:match(p.rider) then return p.mount end
    end
    return nil
end

function M.new() return setmetatable({ riding = {}, names = {} }, M) end

-- enemies: { { key, name, chara = the actor's object name, hp, max } }. Returns those to count, and the keys of the riders left out.
-- Once a rider has shared a mount's HP it stays out while that mount is gone (they fall together, but may not leave
-- the list in the same reading); beside a mount with other HP it counts for itself.
function M:split(enemies)
    local counted, out, riding = {}, {}, {}
    for _, e in ipairs(enemies) do
        local pattern, shares = mount_pattern(e.chara), nil
        if pattern then
            shares = self.riding[e.key] == e.chara
            for _, m in ipairs(enemies) do
                if type(m.chara) == "string" and m.chara:match(pattern) then
                    shares = e.hp ~= nil and e.hp == m.hp
                    if shares then
                        if e.name ~= m.name then self.names[e.name] = m.name end
                        break
                    end
                end
            end
        end
        if shares then out[e.key], riding[e.key] = true, e.chara else counted[#counted + 1] = e end
    end
    self.riding = riding
    return counted, out
end

-- Whose HP a hit on this name took: the mount's, for a rider's name.
function M:target(name) return self.names[name] or name end

return M
