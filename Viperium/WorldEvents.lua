local _, addon = ...
local Date = addon.CalendarDate
-- The game's own events (feasts, the Darkmoon Faire, the fishing contest):
-- when each one runs and its guide. Pages and Home show an event only while
-- it runs. The dates come from the calendar inside the Forever client
-- (REFERENCES.md), in realm time, which for the guild's realm is Rome's.
local Events = {}
addon.WorldEvents = Events

local guides = {}
-- The event that something exists for, by what it is: names of merchants and
-- containers, IDs of items and quests (`season` of WorldEventGuides.lua).
local seasonal = { sellers = {}, goods = {}, quests = {}, containers = {} }

--- Registers the guide of an event (format in WorldEventGuides.lua).
function Events.add(key, guide)
    guide.key, guide.quests = key, {}
    for _, section in ipairs(guide.sections) do
        for _, block in ipairs(section.blocks) do
            if block.quest then
                guide.quests[block.quest] = block
            end
        end
    end
    for kind, values in pairs(guide.season or {}) do
        for _, value in ipairs(values) do
            seasonal[kind][value] = key
        end
    end
    guides[key] = guide
end

for key, guide in pairs(addon.WorldEventContent.entries) do
    Events.add(key, guide)
end
addon.WorldEventContent = nil

function Events.guide(key)
    return guides[key]
end

local function rome(year, month, day, hour)
    return Date.fromRomeForward(Date.timestamp(year, month, day, hour, 0))
end

-- A feast on fixed days of the year; `year` is the one it starts in.
local function yearly(fromMonth, fromDay, toMonth, toDay, hour)
    return function(year)
        local finish = toMonth < fromMonth and year + 1 or year
        return rome(year, fromMonth, fromDay, hour), rome(finish, toMonth, toDay, hour)
    end
end

-- A feast whose days change: only the years the client lists.
local function listed(years)
    return function(year)
        local row = years[year]
        if row then
            return rome(year, row[1], row[2], row[5]), rome(year, row[3], row[4], row[5])
        end
    end
end

-- Seven days from the Monday after the first Saturday of the month.
local function faire(at)
    local year, month = Date.parts(Date.toRome(at))
    local _, _, _, _, _, weekday = Date.parts(Date.timestamp(year, month, 1, 0, 0))
    local monday = 1 + (6 - weekday) % 7 + 2
    return rome(year, month, monday, 4), rome(year, month, monday + 7, 4), month
end

-- Every Sunday from 14 to 16; the fish are taken in until 17.
local function contest(at)
    local sunday = Date.week(Date.toRome(at)) + 6 * Date.day
    local year, month, day = Date.parts(sunday)
    return rome(year, month, day, 14), rome(year, month, day, 17)
end

local feasts = {
    winterVeil = yearly(12, 15, 1, 2, 6),
    lunarFestival = listed({ [2027] = { 2, 2, 2, 16, 10 } }),
    loveInTheAir = listed({ [2027] = { 2, 11, 2, 16, 6 } }),
}
local recurring = { darkmoonFaire = faire, fishingContest = contest }

-- When the event running at `at` began and ends, or nil.
local function window(key, at)
    if recurring[key] then
        local start, finish, month = recurring[key](at)
        if at >= start and at < finish then
            return start, finish, month
        end
        return nil
    end
    local year = Date.parts(Date.toRome(at))
    for candidate = year - 1, year do
        local start, finish = feasts[key](candidate)
        if start and at >= start and at < finish then
            return start, finish
        end
    end
end

-- Events begin and end on the hour, and the menu asks twice a second: what was
-- found for an hour holds until the next one.
local found, foundHour = {}, nil

--- When the event running at `at` began and ends, and its month, or nil.
function Events.window(key, at)
    local hour = math.floor(at / 3600)
    if hour ~= foundHour then
        found, foundHour = {}, hour
    end
    local row = found[key]
    if not row then
        row = { window(key, at) }
        found[key] = row
    end
    return row[1], row[2], row[3]
end

--- The event of a recipe source (RecipeSources), nil for one always there.
function Events.ofSource(source)
    return source.quest and seasonal.quests[source.quest]
        or source.kind == "container" and seasonal.containers[source.name]
        or (source.kind == "vendor" or source.kind == "alliance") and seasonal.sellers[source.name]
        or nil
end

--- What limits the sale of an item by a merchant, either may be nil: nil when
--- they are always there, else { key, finish }, without `finish` while the
--- event is not running and nobody sells it.
function Events.sale(platform, item, seller)
    local key = seasonal.goods[item or 0] or seasonal.sellers[seller or ""]
    if not key then
        return nil
    end
    local at = platform:serverTime()
    local _, finish = nil, nil
    if at then
        _, finish = Events.window(key, at)
    end
    return { key = key, finish = finish }
end

--- The events running at `at`, the one that ends first on top:
--- { key, guide, start, finish, away }. `away` is true when the Darkmoon
--- Faire is in Elwynn Forest, the odd months.
function Events.active(at)
    local rows = {}
    if not at then
        return rows
    end
    for key, guide in pairs(guides) do
        local start, finish, month = Events.window(key, at)
        if start then
            rows[#rows + 1] = {
                key = key,
                guide = guide,
                start = start,
                finish = finish,
                away = month ~= nil and month % 2 == 1,
            }
        end
    end
    table.sort(rows, function(a, b)
        return a.finish < b.finish or (a.finish == b.finish and a.key < b.key)
    end)
    return rows
end

-- When the event begins next, after `at`; nil when the client lists no date.
local function nextStart(key, at)
    if recurring[key] then
        -- A month or a week ahead, a day at a time from the current one.
        for day = 0, 40 do
            local start, finish = recurring[key](at + day * Date.day)
            if start > at then
                return start, finish
            end
        end
        return nil
    end
    local year = Date.parts(Date.toRome(at))
    for candidate = year, year + 1 do
        local start, finish = feasts[key](candidate)
        if start and start > at then
            return start, finish
        end
    end
end

--- The next events that are not running, the first one on top:
--- { key, guide, start, finish }.
function Events.upcoming(at)
    local rows = {}
    for key, guide in pairs(guides) do
        local start, finish = nil, nil
        if not Events.window(key, at) then
            start, finish = nextStart(key, at)
        end
        if start then
            rows[#rows + 1] = { key = key, guide = guide, start = start, finish = finish }
        end
    end
    table.sort(rows, function(a, b)
        return a.start < b.start or (a.start == b.start and a.key < b.key)
    end)
    return rows
end

--- Every guide as if its event had begun yesterday, for the rehearsal.
function Events.sample(at)
    local rows = {}
    for key, guide in pairs(guides) do
        rows[#rows + 1] = { key = key, guide = guide, start = at - Date.day, finish = at + 7 * Date.day }
    end
    table.sort(rows, function(a, b)
        return a.key < b.key
    end)
    return rows
end

--- When a card with `opens` = { month, day } becomes available.
function Events.opens(event, card)
    if not card.opens then
        return event.start
    end
    local year = Date.parts(Date.toRome(event.start))
    return rome(year, card.opens[1], card.opens[2], 6)
end

--- "done", "active", "soon", "level" or "todo" for a quest of the guide.
function Events.status(platform, event, card, level, at)
    local log = platform.api.C_QuestLog
    if type(log) == "table" then
        if platform:read(log.IsQuestFlaggedCompleted, card.quest) == true then
            return "done"
        elseif platform:read(log.IsOnQuest, card.quest) == true then
            return "active"
        end
    end
    if at < Events.opens(event, card) then
        return "soon"
    elseif level and card.level and level < card.level then
        return "level"
    end
    return "todo"
end

local function spot(place)
    return place and { map = place[1], x = place[2], y = place[3] }
end

--- Where a card leads now, { map, x, y }, or nil: to who gives the quest, to
--- where it is done or, once finished, to who takes it back.
function Events.place(platform, card)
    local place = spot(card.place)
    if not card.quest or not place then
        return place
    end
    local start = spot(card.start) or place
    local lead = addon.Navigation.questPlace(platform, card.quest, start, start, card.start and place)
    return lead and lead.map and lead or nil
end

--- How many quests of the event this character can still do, and how many
--- quests the guide has. A quest that asks for a profession rank is optional
--- and does not count.
function Events.remaining(platform, event, level, at)
    local left, total = 0, 0
    for _, section in ipairs(event.guide.sections) do
        for _, block in ipairs(section.blocks) do
            if block.quest and not block.skill then
                total = total + 1
                local status = Events.status(platform, event, block, level, at)
                left = left + ((status == "todo" or status == "active") and 1 or 0)
            end
        end
    end
    return left, total
end

-- Professions every character can learn; the others take one of two places.
local secondary = { [129] = true, [185] = true, [356] = true }

--- The rewards of an event for this character. The first list holds what they
--- can get and use now, { item, state }, with the state of its quest ("done"
--- also for what they own) and what is done last; the second one what waits
--- for a level, { item, level }. Items for other classes and recipes of
--- professions the character does not have are left out. `ranks` maps the
--- professions known to their rank.
function Events.rewards(platform, event, member, ranks, at)
    local items = platform.api.C_Item
    local level = member and member.level
    local now, done, later = {}, {}, {}
    for _, item in ipairs(event.guide.rewards) do
        local quest = event.guide.quests[item.quest]
        local line = item.skill and item.skill[1]
        local suited = (not item.classes or not member or not member.classID or item.classes[member.classID])
            and (not line or secondary[line] or ranks[line] ~= nil)
        if suited then
            -- The level the client reads on the item wins over the guide's.
            local _, _, _, _, asked = platform:read(items and items.GetItemInfo, item[1])
            local needed = math.max(
                item.level or 0,
                quest and quest.level or 0,
                addon.isInteger(asked, 1, 60) and asked or 0
            )
            local state = quest and Events.status(platform, event, quest, level, at) or "todo"
            if
                item.kind ~= "use"
                and addon.SpecialQuests.owned(platform, { item = item[1], kind = item.kind })
            then
                state = "done"
            end
            if state == "done" then
                done[#done + 1] = { item = item, state = state }
            elseif level and level < needed then
                later[#later + 1] = { item = item, level = needed }
            else
                now[#now + 1] = { item = item, state = state }
            end
        end
    end
    for _, row in ipairs(done) do
        now[#now + 1] = row
    end
    return now, later
end
