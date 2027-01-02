local _, addon = ...
-- The role each one has in the game's party is the one of the search: the player
-- sets the own one, who leads also that of the guild members whose client did
-- not. One request for each role, so what is changed by hand afterwards stays.
local Signal, Model = addon.SignalModel, addon.OutsideModel
local Search = addon.OutsideSearch

-- The client of a companion has this long to set its own role; an own request
-- without effect after this long was refused.
local patience, answerTime = 6, 4
local words, bits = {}, {}
for word, bit in pairs(Model.roleBits) do
    words[bit] = word
end
for _, role in ipairs(Signal.roles) do
    bits[role.name] = role.bit
end

function Search:forgetPartyRoles()
    self.partyRoles = { done = {}, since = {} }
end

--- The player chose the roles to play: the party follows again, also where the
--- client had refused.
function Search:roleChosen()
    local state = self.partyRoles
    state.done[self.core.character or ""], state.refused, state.asked = nil, nil, nil
end

--- The search the party is for: the last one started by somebody in it.
function Search:partySearch(at)
    local key = self:current(at)
    local row = key and self.core.groups:get(key)
    for _, person in ipairs(self:party()) do
        local other = person.member and self:current(at, person.guid)
        local found = other and self.core.groups:get(other)
        if found and (not row or found.created > row.created) then
            key, row = other, found
        end
    end
    return key
end

-- The only role of a person, else the one of the place they hold.
local function wanted(person, seats)
    if words[person.roles] then
        return person.roles
    end
    for role, seated in pairs(seats) do
        for _, other in ipairs(seated) do
            if other == person and Signal.hasRole(person.roles, bits[role]) then
                return bits[role]
            end
        end
    end
end

-- Whether the class can take the role, as far as the client tells.
local function allowed(platform, unit, bit)
    local api = platform.api
    if
        type(api.UnitGetAvailableRoles) ~= "function"
        or platform:read(api.AreClassRolesSoftSuggestions) == true
    then
        return true
    end
    local ok, tank, healer, damage = pcall(api.UnitGetAvailableRoles, unit)
    local can = { [1] = tank, [2] = healer, [4] = damage }
    return not ok or platform:plain(can[bit]) ~= false
end

-- Whether roles can be set now: the menu of the game asks the same.
local function settable(platform)
    local api = platform.api
    return type(api.UnitSetRole) == "function"
        and platform:read(api.CanShowSetRoleButton) ~= false
        and platform:read(api.HasLFGRestrictions) ~= true
end

function Search:alignRoles(at)
    local platform, state = self.platform, self.partyRoles
    local api, me, party = platform.api, self.core.character, self:party()
    if #party == 0 then
        if next(state.done) or next(state.since) then
            self:forgetPartyRoles()
        end
        return
    elseif platform:inCombat() or not settable(platform) or not self.core:verified() then
        return
    end
    at = at or platform:serverTime()
    local key = at and self:partySearch(at)
    if not key then
        return
    end
    local now, units = self:now(), { [me] = "player" }
    local leads = platform:read(api.UnitIsGroupLeader, "player") == true
    for _, person in ipairs(party) do
        units[person.guid] = person.member and person.unit or nil
    end
    local people = self.core.groups:people(key)
    local seats = Signal.seat(people)
    for _, person in ipairs(people) do
        local unit, own = units[person.guid], person.guid == me
        local bit
        if own then
            -- Nothing was ever said about the roles of who only came along.
            local known = not person.unit or self.core.groups:myRoles() > 0
            bit = known and wanted(person, seats) or nil
        elseif not person.unit then
            -- Which place a flexible companion takes is for their client to say.
            bit = words[person.roles] and person.roles
        end
        if unit and bit then
            self:alignRole(unit, person.guid, bit, own, leads, now)
        end
    end
end

function Search:alignRole(unit, guid, bit, own, leads, now)
    local platform, state = self.platform, self.partyRoles
    local assigned = platform:read(platform.api.UnitGroupRolesAssigned, unit)
    if assigned == nil then
        return
    elseif assigned == words[bit] then
        state.done[guid] = bit
        if own then
            state.asked = nil
        end
        return
    elseif not own and not leads then
        -- Only looked at: who leads later does not undo what was changed by hand.
        return
    elseif own and state.asked and now >= state.asked + answerTime then
        -- Asked and nothing changed: only a choice of the player asks again.
        state.asked, state.refused = nil, true
    end
    state.since[guid] = state.since[guid] or now
    if
        state.done[guid] == bit
        or own and state.refused
        or not own and now < state.since[guid] + patience
        or not allowed(platform, unit, bit)
    then
        return
    end
    state.done[guid] = bit
    if own then
        state.asked = now
    end
    pcall(platform.api.UnitSetRole, unit, words[bit])
end
