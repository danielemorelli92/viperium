local _, addon = ...
-- The evenings gone by: when another one begins, what the last gave stays on
-- this client, with who had each piece and why. Nothing of it is sent again.
local Night = addon.LootNight
Night.maxEvenings = 12

-- Whether the evening gave a piece to somebody or to the bank.
local function gave(night)
    for _, piece in pairs(night.pieces) do
        if piece.state ~= "N" then
            return true
        end
    end
    return false
end

--- The raid of an evening, the one of its last boss; nil when it was none.
function Night.raidOf(evening)
    local raid, last = evening.raid, 0
    for id, boss in pairs(evening.bosses or {}) do
        if boss.raid and id > last then
            raid, last = boss.raid, id
        end
    end
    return raid
end

--- Puts the evening away before another takes its place.
function Night:archive()
    local night, guild = self:data(), self.core.guild
    if not night or not gave(night) then
        return
    end
    local log = {}
    local kept = { id = night.id, at = night.at, raid = Night.raidOf(night), pieces = {}, names = {} }
    for id, piece in pairs(night.pieces) do
        if piece.state ~= "N" then
            kept.pieces[id] = {
                id = id,
                boss = piece.boss,
                item = piece.item,
                state = piece.state,
                how = piece.how,
                value = piece.value,
                target = piece.target,
                at = piece.at,
                done = piece.done,
            }
            if piece.target and not kept.names[piece.target] then
                -- Who leaves the guild keeps their name here.
                local name, classID = self:nameOf(piece.target)
                kept.names[piece.target] = { name = name, classID = classID }
            end
        end
    end
    for _, old in ipairs(guild.lootLog or {}) do
        if old.id ~= kept.id then
            log[#log + 1] = old
        else
            -- Told again in part by who was not there for all of it.
            for id, piece in pairs(old.pieces) do
                if not night.pieces[id] then
                    kept.pieces[id] = piece
                    if piece.target and not kept.names[piece.target] then
                        kept.names[piece.target] = old.names[piece.target]
                    end
                end
            end
        end
    end
    log[#log + 1] = kept
    table.sort(log, function(a, b)
        return a.id > b.id
    end)
    for index = #log, Night.maxEvenings + 1, -1 do
        log[index] = nil
    end
    guild.lootLog = log
end

--- The evenings with something given, the last first: the one going on, then
--- those gone by.
function Night:evenings()
    local night, guild, list = self:data(), self.core.guild, {}
    if night and gave(night) then
        list[1] = night
    end
    for _, old in ipairs(guild and guild.lootLog or {}) do
        -- The evening of before is told again by who gives the loot.
        if not night or old.id ~= night.id then
            list[#list + 1] = old
        end
    end
    return list
end
