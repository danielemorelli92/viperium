local _, addon = ...
-- What each character says of itself to the guild, in its profile (ProfileCodec):
-- how far it is on the way to each key and amulet, whether it has the item, and the
-- raids it has already begun this week (RaidWeek). Only yes or no: never where the
-- item is or what else is there. Nobody reads it of another, and nobody guesses:
-- who has an earlier version is "not known".
local Week = addon.RaidWeek
local Share = {
    -- Seconds between two looks, before the first one and between two notices.
    every = 15,
    first = 25,
    pause = 120,
    -- From this level it is news for the guild the first time too.
    level = 55,
}
addon.EntryShare = Share

-- The item of each access.
Share.items = { onyxia = 16309 }
for key, route in pairs(addon.RewardKeysData.routes) do
    Share.items[key] = route.item
end
-- The raids where each one needs the item, and those where one in the raid is enough.
Share.personal = { onyxiasLair = "onyxia" }
Share.single = { barrowDeeps = "barrow" }

local maxSteps = 20

-- The character -------------------------------------------------------------------

local function count(platform, item, bank)
    local api = platform.api
    local method = api.C_Item and api.C_Item.GetItemCount or api.GetItemCount
    local value = platform:read(method, item, bank, false, false, false)
    return addon.isInteger(value, 0, 10000000) and value or nil
end

--- Whether the character has the item of an access, the bank included, then whether
--- it has it along. Nil when the client does not say.
function Share.owned(platform, key)
    local carried = count(platform, Share.items[key], false)
    if carried and carried > 0 then
        return true, true
    end
    local all = count(platform, Share.items[key], true)
    if not carried and not all then
        return nil, nil
    end
    return (all or 0) > 0, false
end

local function accesses(core)
    local Guides, rows = addon.Guides, {}
    local guides = Guides.of(core)
    for _, key in ipairs(Guides.accesses) do
        local guide = guides:read(Guides.id("access", key))
        if guide then
            local has = Share.owned(core.platform, key)
            local total = math.min(maxSteps, guide.total)
            local done = has and total or math.min(total, guide.done)
            rows[key] = {
                done = done,
                total = total,
                -- The step under way: some may be done before it.
                step = not has and math.min(total, guide.step or done + 1) or 0,
                has = has,
            }
        end
    end
    return rows
end

--- What the player's character says; `known` is what it said before.
function Share.read(core, known, at)
    known = type(known) == "table" and known or {}
    return { access = accesses(core), weeks = Week.own(core, known.weeks, at) }
end

-- On the way ------------------------------------------------------------------------

local signs = { [true] = "1", [false] = "0" }
local has = { ["1"] = true, ["0"] = false }

--- The rows of a profile: { place, number, number, text }. The first one says that
--- this version tells it, and whether the raids of the week are known.
function Share.pack(entry)
    if type(entry) ~= "table" or type(entry.access) ~= "table" then
        return {}
    end
    local rows = { { 0, entry.weeks and 1 or 0, 0, "entry" } }
    for index, key in ipairs(addon.Guides.accesses) do
        local row = entry.access[key]
        if row then
            local sign = signs[row.has] or "-"
            rows[#rows + 1] = { index, row.done, row.total, ("%s:%s:%d"):format(key, sign, row.step) }
        end
    end
    for index, raid in ipairs(addon.Squads.order) do
        local week = entry.weeks and entry.weeks[raid]
        if week then
            local text = ("%s:%d"):format(raid, week.til)
            text = week.lock and ("%s:%.0f"):format(text, week.lock) or text
            rows[#rows + 1] = { 50 + index, week.guild and 1 or 0, week.down or 0, text }
        end
    end
    return rows
end

--- The first row received.
function Share.head(weeks)
    return { access = {}, weeks = weeks == 1 and {} or nil }
end

local function isAccess(key)
    return Share.items[key] ~= nil
end

--- Adds a received row; what this version does not know is left out. `at` is the date
--- of the profile.
function Share.add(entry, first, second, text, at)
    if not entry or not first or not second or type(text) ~= "string" then
        return
    end
    local key, sign, step = text:match("^(%a+):([01%-]):(%d+)$")
    if key then
        step = tonumber(step)
        if isAccess(key) and not entry.access[key] and first <= second and second <= maxSteps then
            entry.access[key] =
                { done = first, total = second, step = math.min(step, second), has = has[sign] }
        end
        return
    end
    -- The number of the raid begun may be missing, and a later version may say more.
    local raid, til, lock = text:match("^(%a+):(%d+):?(%d*)")
    til, lock = tonumber(til), tonumber(lock)
    if
        entry.weeks
        and addon.Squads.raids[raid]
        and not entry.weeks[raid]
        and addon.isInteger(til, at - Week.longest, at + Week.longest)
        and first <= 1
        and second <= 40
    then
        lock = addon.isInteger(lock, 1, Week.locks) and lock or nil
        entry.weeks[raid] = { til = til, down = second, guild = first == 1 or nil, lock = lock }
    end
end

local function signature(entry)
    local parts = {}
    for _, row in ipairs(Share.pack(entry)) do
        parts[#parts + 1] = table.concat(row, ",")
    end
    return table.concat(parts, ";")
end

--- Keeps the shared profile up to date; it says so only when something changed.
function Share.tick(core, now)
    local state = core.entryShare
    if not state or state.owner ~= core.character then
        -- The bags and the answer of the server need a moment after the login.
        state = { owner = core.character, at = now + Share.first, sentAt = 0 }
        core.entryShare = state
        Week.ask(core)
    end
    if now < state.at or core.platform:inCombat() then
        return
    end
    state.at = now + Share.every
    local profile, at = core.profiles:localProfile(core.character), core.platform:serverTime()
    local combat = profile and profile.combat
    local member = core.roster.members[core.character]
    if type(combat) ~= "table" or not combat.observedAt or not member or not at then
        return
    end
    local known = combat.entry
    local entry = Share.read(core, known, at)
    if signature(known) ~= signature(entry) then
        combat.entry = entry
        -- Who is far from the raids says it with the next change of the profile.
        state.due = state.due or type(known) == "table" or (member.level or 0) >= Share.level
    end
    if state.due and now >= state.sentAt + Share.pause then
        state.due, state.sentAt = nil, now
        core.profiles:publishCombat(combat, at)
    end
end

-- The guild ---------------------------------------------------------------------------

--- What a member said, nil when it is not known.
function Share.of(core, guid)
    local profile = core.profiles:memberProfile(guid)
    local combat = profile and type(profile.combat) == "table" and profile.combat
    local entry = combat and combat.entry
    return type(entry) == "table" and type(entry.access) == "table" and entry or nil
end

--- Whether a member has what each one needs to enter a raid, whatever its week: true,
--- false with the steps done and how many they are, nil when nobody said. A raid where
--- nobody needs an item of their own is open to everybody.
function Share.opens(core, guid, raid)
    local key = Share.personal[raid]
    if not key then
        return true
    end
    local entry = Share.of(core, guid)
    local access = entry and entry.access[key]
    if not access or access.has == nil then
        return nil
    end
    return access.has, access.done, access.total
end

--- Whether a member can enter a raid that starts at `start`: { state, … }.
---   free     nothing in the way that we know
---   busy     the raid is already begun with others, until `til`
---   lacks    without the item each one needs: `done` steps of `total`
---   unknown  nobody said
--- `weeks` tells whether the raids of the week are known.
function Share.state(core, guid, raid, start)
    local entry = Share.of(core, guid)
    if not entry then
        return { state = "unknown" }
    end
    local weeks = entry.weeks ~= nil
    local week = weeks and entry.weeks[raid]
    if week and week.til > start and not week.guild then
        return { state = "busy", til = week.til, weeks = true }
    end
    local key = Share.personal[raid]
    local access = key and entry.access[key]
    if key and (not access or access.has == nil) or not key and not weeks then
        return { state = "unknown", weeks = weeks }
    elseif key and not access.has then
        return { state = "lacks", done = access.done, total = access.total, weeks = weeks }
    end
    return { state = "free", weeks = weeks }
end

--- Of these members ({ guid }), who can enter a raid: { free, busy, lacks, unknown,
--- no } as numbers, `byGuid` with the state of each, `weeks` whether anybody's week is
--- known and `items` how many have the item that serves once for the whole raid.
--- `answers` are those to the event: who cannot come is counted apart.
function Share.tally(core, rows, raid, start, answers)
    local tally = { free = 0, busy = 0, lacks = 0, unknown = 0, no = 0, total = #rows, byGuid = {} }
    local single = Share.single[raid]
    tally.items = single and 0 or nil
    for _, row in ipairs(rows) do
        local found, answer = Share.state(core, row.guid, raid, start), answers and answers[row.guid]
        tally.byGuid[row.guid] = found
        tally.weeks = tally.weeks or found.weeks or nil
        if answer and answer.status == "N" then
            tally.no = tally.no + 1
        else
            tally[found.state] = tally[found.state] + 1
            local entry = single and Share.of(core, row.guid)
            local access = entry and entry.access[single]
            tally.items = tally.items and tally.items + (access and access.has and 1 or 0)
        end
    end
    return tally
end

local function online(row)
    return row.member.presence == "memberStatusOnline" and 1 or 0
end

--- Who in the guild is on the way to each access, by its key: `here`, at the same step
--- as the player, `others`, at another one, and `owners`, the player included, each
--- { guid, member, done, total, step }; `steps` counts who else is at each step and
--- `known` tells whether anybody else said it. `levels` are those where the accesses
--- serve: below, only who has already done a step. Then a text that changes when any
--- of this does.
function Share.companies(core, levels)
    local companies, seen = {}, {}
    for key in pairs(levels) do
        companies[key] = { here = {}, others = {}, owners = {}, steps = {} }
    end
    local own = Share.of(core, core.character)
    for _, member in ipairs(core.roster.namedMembers) do
        local entry = Share.of(core, member.guid)
        local me = member.guid == core.character
        for _, key in ipairs(entry and addon.Guides.accesses or {}) do
            local access, company = entry.access[key], companies[key]
            local serves = company and access and ((member.level or 0) >= levels[key] or access.done > 0)
            if company and access and (serves or access.has) then
                company.known = company.known or not me or nil
                local row = {
                    guid = member.guid,
                    member = member,
                    done = access.done,
                    total = access.total,
                    step = access.step,
                }
                seen[#seen + 1] = table.concat(
                    { key, member.guid, access.step, access.done, tostring(access.has), online(row) },
                    ":"
                )
                if access.has then
                    company.owners[#company.owners + 1] = row
                elseif access.has == false and access.total > 0 and not me then
                    company.steps[access.step] = (company.steps[access.step] or 0) + 1
                    local mine = own and own.access[key]
                    local same = mine and mine.has == false and mine.step == access.step
                    table.insert(same and company.here or company.others, row)
                end
            end
        end
    end
    for _, company in pairs(companies) do
        for _, list in ipairs({ company.here, company.others, company.owners }) do
            table.sort(list, function(a, b)
                if list ~= company.others and online(a) ~= online(b) then
                    return online(a) > online(b)
                elseif a.done ~= b.done then
                    return a.done > b.done
                end
                return a.member.target < b.member.target
            end)
        end
    end
    return companies, table.concat(seen, ";")
end
