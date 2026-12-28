local _, addon = ...
-- The game's group finder of a rehearsal: invented listings, an invented party
-- and answers that arrive as the client's would. Nothing reaches the game.
local Finder = {}
Finder.__index = Finder
addon.RehearsalFinder = Finder

--- `source` holds what the client shows: listings = { { name, level, class,
--- area, comment, style, roles = { tank, healer, dps }, members, counts } },
--- party = { { guid, name, class, level, role } }. `answer(event, ...)` takes
--- the client's events.
function Finder.new(source, answer)
    return setmetatable({ source = source, answer = answer }, Finder)
end

local function info(row)
    return {
        name = row.name,
        level = row.level,
        classFilename = row.class,
        areaName = row.area,
        assignedRole = row.role,
        lfgRoles = row.roles,
    }
end

--- The functions that replace C_LFGList; the rest reads through to `real`.
function Finder:list(real)
    local function listing(id)
        return (self.source.listings or {})[id]
    end
    return setmetatable({
        Search = function(_, _, _, languages, _, _, activities)
            self.languages, self.activities = languages, activities
            self.answer("LFG_LIST_SEARCH_RESULTS_RECEIVED")
        end,
        GetFilteredSearchResults = function()
            local ids = {}
            for index = 1, #(self.source.listings or {}) do
                ids[index] = index
            end
            return #ids, ids
        end,
        GetSearchResultInfo = function(id)
            local row = listing(id)
            return row
                and {
                    searchResultID = id,
                    leaderName = row.name,
                    numMembers = row.members and #row.members or 1,
                    comment = row.comment or "",
                    generalPlaystyle = row.style,
                    isDelisted = row.gone == true,
                    hasSelf = row.own == true,
                }
        end,
        GetSearchResultPlayerInfo = function(id, index)
            local row = listing(id)
            local person = row and (row.members and row.members[index] or index == 1 and row)
            return person and info(person) or nil
        end,
        GetSearchResultLeaderInfo = function(id)
            return listing(id) and info(listing(id))
        end,
        GetSearchResultMemberCounts = function(id)
            return listing(id) and listing(id).counts
        end,
        GetAvailableLanguageSearchFilter = function()
            return { itIT = true, enUS = true, deDE = true, frFR = true, esES = true }
        end,
        GetDefaultLanguageSearchFilter = function()
            return { itIT = true }
        end,
        HasActiveEntryInfo = function()
            return self.entry ~= nil
        end,
        CreateListing = function(entry)
            self.entry = entry
            self.answer("LFG_LIST_ACTIVE_ENTRY_UPDATE", true)
            return true
        end,
        RemoveListing = function()
            self.entry = nil
            self.answer("LFG_LIST_ACTIVE_ENTRY_UPDATE", false)
        end,
    }, { __index = real })
end

--- The functions that describe the party, over those of `real`.
function Finder:party(real)
    local function person(unit)
        local index = type(unit) == "string" and tonumber(unit:match("^party(%d)$"))
        return index and (self.source.party or {})[index], index ~= nil
    end
    local unitClass = real.UnitClass
    local function field(name, value)
        local read = real[name]
        return function(unit, ...)
            local member, party = person(unit)
            if party then
                return member and value(member)
            end
            if read then
                return read(unit, ...)
            end
        end
    end
    return {
        IsInGroup = function()
            return #(self.source.party or {}) > 0
        end,
        IsInRaid = function()
            return false
        end,
        GetNumGroupMembers = function()
            local count = #(self.source.party or {})
            return count > 0 and count + 1 or 0
        end,
        UnitIsGroupLeader = function(unit)
            return unit == "player"
        end,
        UnitExists = field("UnitExists", function()
            return true
        end),
        UnitGUID = field("UnitGUID", function(member)
            return member.guid
        end),
        GetUnitName = field("GetUnitName", function(member)
            return member.name
        end),
        UnitLevel = field("UnitLevel", function(member)
            return member.level
        end),
        UnitGroupRolesAssigned = field("UnitGroupRolesAssigned", function(member)
            return member.role or "NONE"
        end),
        UnitClass = function(unit)
            local member, party = person(unit)
            if party then
                return member and member.class,
                    member and member.class,
                    member and addon.OutsideModel.classes[member.class]
            end
            if unitClass then
                return unitClass(unit)
            end
        end,
    }
end
