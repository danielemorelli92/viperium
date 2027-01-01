local _, addon = ...
-- What a piece of loot is for a character: whether the class can use it at all,
-- which decides who may roll, and what it is worth to the player.
local Fit = {}
addon.LootFit = Fit

local Catalogue = addon.DungeonCatalogue
local weaponClass, armorClass = 2, 4

-- The classes named in the tooltip of an item ("Classes: Warrior, Shaman"), as
-- a set of class IDs; false when the tooltip names none.
local named = {}
local function classes(platform, id)
    if named[id] ~= nil then
        return named[id]
    end
    -- Who can hand in a corrupted piece is known before the client has its tooltip.
    local token = addon.PieceCosts.raidToken(id)
    if token then
        return token.classes
    end
    local api = platform.api
    local reader, info = api.C_TooltipInfo, api.C_CreatureInfo
    local data = reader and platform:read(reader.GetItemByID, id)
    local prefix = tostring(api.ITEM_CLASSES_ALLOWED or ""):match("^(.-)%%s")
    if
        type(data) ~= "table"
        or type(data.lines) ~= "table"
        or #data.lines < 2
        or not prefix
        or prefix == ""
    then
        return nil
    end
    local set = false
    for _, line in ipairs(data.lines) do
        local text = platform:plain(line.leftText)
        if type(text) == "string" and text:sub(1, #prefix) == prefix then
            local list = ", " .. text:sub(#prefix + 1):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") .. ","
            set = {}
            for class = 1, 11 do
                local row = info and platform:read(info.GetClassInfo, class)
                local name = type(row) == "table" and platform:plain(row.className)
                if type(name) == "string" and list:find(", " .. name .. ",", 1, true) then
                    set[class] = true
                end
            end
            -- Names this reading does not know: better everybody than nobody.
            set = next(set) and set or false
        end
    end
    named[id] = set
    return set
end

--- Whether a class can use a piece, also lighter armor than its own. What is
--- not known is for everybody.
function Fit.usable(platform, id, classID)
    if not classID then
        return true
    end
    local only = classes(platform, id)
    if only then
        return only[classID] == true
    end
    local facts = Catalogue.itemFacts(platform, id)
    if not facts or not facts.subclass then
        return true
    elseif facts.class == armorClass and facts.subclass >= 1 and facts.subclass <= 4 then
        return facts.invType == "INVTYPE_CLOAK"
            or facts.subclass <= (addon.DungeonLootModel.armor[classID] or facts.subclass)
    elseif facts.class == weaponClass or facts.class == armorClass then
        return addon.DungeonLootModel.forClass(facts, classID)
    end
    return true
end

--- The classes a piece is for, by name; nil when it is for everybody.
function Fit.classNames(platform, id)
    local only = classes(platform, id)
    if not only then
        return nil
    end
    local list = {}
    for class = 1, 11 do
        local row = only[class] and platform:read(platform.api.C_CreatureInfo.GetClassInfo, class)
        list[#list + 1] = row and platform:plain(row.className) or nil
    end
    return table.concat(list, ", ")
end

--- What a piece is for the player: "bis" of the build and still to get, "build"
--- when it is better than what is worn, "use", or "no" for another class.
function Fit.own(core, id)
    local platform, member = core.platform, core.roster and core.roster.members[core.character]
    if not Fit.usable(platform, id, member and member.classID) then
        return "no"
    end
    local squads = addon.Squads.of(core)
    squads:advance({ core.character }, platform:time() or 0)
    local known = squads:fit(core.character)
    local build = known and (known.fit and known.fit.build or known.build)
    if addon.PreRaid.pieces(build)[id] and addon.PreRaid.missing(core, build, id) then
        return "bis"
    end
    local upgrades = addon.DungeonUpgrades.of(core)
    if upgrades.values[id] == nil then
        upgrades:measure({ id })
    end
    return upgrades.values[id] and "build" or "use"
end
