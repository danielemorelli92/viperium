local _, addon = ...
local Signal = addon.SignalModel
-- Searching outside the guild for the places a dungeon group still has: what
-- the game's group finder lists, filtered for one search. Pure logic; the
-- client is read by OutsideSearch and OutsideFinder.
local Model = {}
addon.OutsideModel = Model

-- The guild is asked first; after this long the outside search is put forward.
Model.patience = 600
Model.maxText = 250
Model.partySize = 5

Model.classes = {
    WARRIOR = 1,
    PALADIN = 2,
    HUNTER = 3,
    ROGUE = 4,
    PRIEST = 5,
    SHAMAN = 7,
    MAGE = 8,
    WARLOCK = 9,
    DRUID = 11,
}
Model.classOrder = { 1, 2, 3, 4, 5, 7, 8, 9, 11 }
Model.classFiles = {}
for file, id in pairs(Model.classes) do
    Model.classFiles[id] = file
end

-- The ways to play a group can declare (Enum.LFGEntryGeneralPlaystyle). The
-- fourth, a paid or free carry, is not offered: the addon is not for that.
Model.styles = { 1, 2, 3 }

Model.roleBits = { TANK = 1, HEALER = 2, DAMAGER = 4 }
local all = 7
Model.anyRole = all

--- One spelling for a character: the client writes "Name Surname" or
--- "Name-Surname". Nil for anything that is not a name.
function Model.nameKey(name)
    if type(name) ~= "string" or name == "" or #name > 128 or name:find("[%c|]") then
        return nil
    end
    return (addon.asciiLower(name):gsub("%-", " "))
end

--- A chat line as plain text: links keep their words, colors and pictures go.
function Model.plainText(text, limit)
    if type(text) ~= "string" then
        return nil
    end
    text = text:gsub("|c%x%x%x%x%x%x%x%x", "")
        :gsub("|cn[^:|]*:", "")
        :gsub("|r", "")
        :gsub("|H.-|h(.-)|h", "%1")
        :gsub("|T.-|t", "")
        :gsub("|A.-|a", "")
        :gsub("[%c|]", " ")
        :gsub("^%s+", "")
        :gsub("%s+$", "")
    limit = limit or Model.maxText
    if #text > limit then
        -- Never half a character.
        text = text:sub(1, limit):gsub("[\194-\244][\128-\191]*$", "")
    end
    return text ~= "" and text or nil
end

--- The free places as a role mask.
function Model.mask(free)
    local mask = 0
    for _, role in ipairs(Signal.roles) do
        if (free[role.name] or 0) > 0 then
            mask = mask + role.bit
        end
    end
    return mask
end

function Model.shares(first, second)
    for _, role in ipairs(Signal.roles) do
        if Signal.hasRole(first, role.bit) and Signal.hasRole(second, role.bit) then
            return true
        end
    end
    return false
end

function Model.count(free)
    return (free.T or 0) + (free.H or 0) + (free.D or 0)
end

--- The filter a search starts with: every class and style, the levels of the
--- dungeon. `roles` stays nil until the player picks other roles by hand.
function Model.filter(row)
    local low = row.low > 0 and row.low or math.max(1, row.minimum)
    return { classes = {}, low = low, high = math.min(60, math.max(low, row.high)) }
end

local function fits(listing, filter)
    if listing.level and (listing.level < filter.low or listing.level > filter.high) then
        return false
    elseif filter.style and listing.style and listing.style ~= filter.style then
        return false
    end
    return true
end

local function byDistance(rows)
    table.sort(rows, function(a, b)
        if a.near ~= b.near then
            return a.near == true
        elseif (a.level or 0) ~= (b.level or 0) then
            return (a.level or 0) > (b.level or 0)
        end
        return a.key < b.key
    end)
    return rows
end

--- Players listed alone who can take one of the places in `mask`, the ones
--- near the dungeon first. `known(key)` is true for who is no outsider:
--- guild members and the player's own party. A fact the client hides never
--- drops a listing.
function Model.players(listings, filter, mask, known)
    local rows = {}
    for _, listing in pairs(listings) do
        local wanted = not listing.group
            and not listing.gone
            and not known(listing.key)
            and (not next(filter.classes) or listing.classID == nil or filter.classes[listing.classID])
            and (listing.roles == 0 or Model.shares(listing.roles, mask))
        if wanted and fits(listing, filter) then
            rows[#rows + 1] = listing
        end
    end
    return byDistance(rows)
end

--- The free places of a listed group, from how many of each role it has.
function Model.open(listing)
    local free = {}
    local missing = math.max(0, Model.partySize - listing.size)
    for role, places in pairs(Signal.composition) do
        local taken = listing.counts and listing.counts[role]
        free[role] = taken and math.max(0, places - taken) or missing > 0 and 1 or 0
    end
    return free
end

--- Groups with room for `seats` people and a place for a role in `mask`.
function Model.groups(listings, filter, mask, seats, known)
    local rows = {}
    for _, listing in pairs(listings) do
        if
            listing.group
            and not listing.gone
            and not known(listing.key)
            and listing.size + seats <= Model.partySize
            and (mask == 0 or Model.shares(Model.mask(Model.open(listing)), mask))
            and fits(listing, filter)
        then
            rows[#rows + 1] = listing
        end
    end
    return byDistance(rows)
end

--- Whether the outside search is put forward: places are free and either the
--- guild had its time or nobody else in it can come.
function Model.due(row, at, free, candidates)
    return free > 0
        and row.start <= at
        and (candidates == 0 or at - math.max(row.created, row.start) >= Model.patience)
end

--- The role mask of a party unit: its assigned role, else the roles it was
--- listed with, else any.
function Model.unitRoles(assigned, listed)
    return Model.roleBits[assigned] or (listed and listed > 0 and listed) or all
end

--- How many outsiders hold a place, by role.
function Model.outsiders(people)
    local counts, seats = { T = 0, H = 0, D = 0 }, Signal.seat(people)
    for role, seated in pairs(seats) do
        for _, person in ipairs(seated) do
            counts[role] = counts[role] + (person.outsider and 1 or 0)
        end
    end
    return counts
end
