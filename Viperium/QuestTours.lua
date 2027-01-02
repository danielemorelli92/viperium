local _, addon = ...
-- The round the player follows: which zone, at which stop, what was skipped. It
-- is worked out again only when something happens (a quest taken, an objective
-- done, a quest handed in or abandoned, a level, another scan), never with
-- time, and the stop under way stays until it is done, skipped or gone.
local Stops, Plan, Signals = addon.QuestTourStops, addon.QuestTourPlan, addon.SignalReader
local Journey = addon.Journey
local Tours = {
    owner = "tour",
    -- Seconds the line of a quest that joined the round is shown.
    notice = 8,
    -- Seconds a zone put off stays last.
    rest = 64800,
    -- Seconds a quest done in the round may take to be handed in out of its zone.
    carry = 1200,
}
Tours.__index = Tours
addon.QuestTours = Tours

function Tours.new(core)
    local self = setmetatable({ core = core }, Tours)
    self:reset()
    return self
end

function Tours:reset()
    self.round, self.missions, self.previews, self.added = nil, {}, {}, nil
    self.dirty, self.sign, self.journal, self.source, self.kept = true, nil, nil, nil, nil
    self.led, self.late, self.version = nil, nil, (self.version or 0) + 1
    self.journey, self.passed = Journey.new(self.core), nil
    self.pack = addon.QuestTourPack.new(self.core)
end

function Tours:record()
    local private = self.core.private
    return private and type(private.record) == "function" and private:record() or nil
end

-- What is saved of the round under way: { zone, quests, out, late, under, done,
-- finished, reached, taken, skips, left, choice, prepared }.
function Tours:under()
    local record = self:record()
    local tour = record and record.questTour
    return type(tour) == "table" and addon.isInteger(tour.zone, 1, 100000) and tour or nil
end

-- A list of the character that lasts more than a round.
function Tours:list(name)
    local record = self:record()
    if not record then
        return {}
    end
    if type(record[name]) ~= "table" then
        record[name] = {}
    end
    return record[name]
end

local function touch(self)
    self.version = self.version + 1
    if self.changed then
        self.changed()
    end
end

-- What is known ---------------------------------------------------------------

-- What the last scan found (QuestTourPlan.read).
local function planOf(self)
    local result = self.core.activities.result
    return result and result.tours or nil
end

-- At the last level quests give no experience: there are no rounds.
local function grown(self)
    return (self.core.groups:level() or 0) >= Plan.last
end

--- The zones of the last scan, those put off after the others; nil while there
--- is none, and at the last level.
function Tours:zones()
    local tours = planOf(self)
    if not tours or grown(self) then
        return nil
    end
    local now, off = self.core.platform:serverTime() or 0, self:list("questTourLater")
    local first, last = {}, {}
    for _, row in ipairs(tours.zones) do
        local at = off[row.id]
        local rests = type(at) == "number" and now - at < Tours.rest and at <= now + 60
        table.insert(rests and last or first, row)
    end
    for _, row in ipairs(last) do
        first[#first + 1] = row
    end
    return first
end

function Tours:row(zone)
    for _, row in ipairs(self:zones() or {}) do
        if row.id == zone then
            return row
        end
    end
end

-- Where the player is on the map of a zone, in hundredths.
local function standing(platform, zone)
    local maps = platform.api.C_Map
    local position = maps and platform:read(maps.GetPlayerMapPosition, zone, "player")
    return position
            and platform:read(function()
                local x, y = position:GetXY()
                x, y = platform:plain(x), platform:plain(y)
                return (x > 0 or y > 0) and { x = x * 100, y = y * 100 } or nil
            end)
        or nil
end

-- Where a round begins: where the player is, or where they will come to the zone.
local function begins(self, zone)
    local platform = self.core.platform
    local at = standing(platform, zone)
    if at or Signals.zone(platform) == zone then
        return at
    end
    return self.journey:entrance(self.journey:way({ map = zone, x = 50, y = 50 }), zone)
end

local function stageOf(platform, id)
    local stage = addon.Navigation.questStage(platform, id)
    if not stage and platform:read(platform.api.C_QuestLog.IsQuestFlaggedCompleted, id) == true then
        return "done"
    end
    return stage
end

-- Working it out ------------------------------------------------------------------

-- The round of a zone nobody follows yet.
function Tours:preview(zone)
    local source = planOf(self)
    local known = self.previews[zone]
    if known and known.source == source then
        return known.round, known.round == nil
    end
    local row = self:row(zone)
    if not row then
        return nil, false
    end
    -- The one before stays while the new one is made.
    self.previews[zone] = { source = source, round = known and known.round }
    local platform = self.core.platform
    self.core.slices:run("tour" .. zone, function()
        local stages = {}
        for _, mission in ipairs(row.missions) do
            stages[mission.id] = stageOf(platform, mission.id)
        end
        local tasks, meanwhile = Stops.tasks(platform, zone, row.missions, stages, {})
        return Stops.read(platform, row, tasks, meanwhile, { from = begins(self, zone) })
    end, function(round)
        local entry = self.previews[zone]
        if entry and entry.source == source then
            entry.round = round
            touch(self)
        end
    end)
    return self.previews[zone].round, self.previews[zone].round == nil
end

--- The round of a zone; the second result tells that it is being made.
function Tours:read(zone)
    local tour = self:under()
    if tour and tour.zone == zone then
        return self.round, self.round == nil
    end
    return self:preview(zone)
end

-- Whether a quest of the last scan belongs to the round: one of it, one of the
-- journal, or what follows one of it.
local function belongs(tour, mission)
    if tour.quests[mission.id] or not mission.offered then
        return true
    end
    for _, list in ipairs({ mission.fact.any or {}, mission.fact.all or {} }) do
        for _, id in ipairs(list) do
            if tour.quests[id] then
                return true
            end
        end
    end
    return false
end

-- Takes what the last scan says into the round under way.
function Tours:gather(tour)
    local tours = planOf(self)
    if not tours or self.source == tours then
        return
    end
    self.source = tours
    local row = self:row(tour.zone)
    if not row then
        if not self.kept or self.kept.id ~= tour.zone then
            local name = addon.NameCatalog.zoneName(self.core.platform, tour.zone)
            self.kept = { id = tour.zone, name = name or "", missions = {}, refused = {} }
        end
        return
    end
    self.kept = row
    for _, refused in ipairs(row.refused or {}) do
        local mission = self.missions[refused.id]
        -- One in the journal stays: only what is still to be taken is left.
        if mission and mission.offered and not stageOf(self.core.platform, refused.id) then
            self.missions[refused.id] = nil
        end
    end
    for _, mission in ipairs(row.missions) do
        if belongs(tour, mission) then
            if not tour.quests[mission.id] then
                tour.quests[mission.id] = true
                if self.round and self.round.zone == tour.zone then
                    self.added = { name = mission.name, at = self.core.platform:time() or 0 }
                end
            end
            self.missions[mission.id] = mission
        end
    end
end

-- Takes out the quests that the character can no longer take: what they follow
-- was abandoned, skipped or is for a group.
local function forgo(core, missions, stages)
    local member = core.roster.members[core.character]
    local asker = {
        platform = core.platform,
        member = member,
        level = core.groups:level(),
        faction = core.platform:read(core.platform.api.UnitFactionGroup, "player"),
    }
    local expected, more = {}, member ~= nil and asker.level ~= nil
    for _, mission in ipairs(missions) do
        expected[mission.id] = true
    end
    while more do
        more = false
        for index = #missions, 1, -1 do
            local mission = missions[index]
            if
                mission.fact
                and not stages[mission.id]
                and not Plan.possible(asker, mission.fact, expected)
            then
                table.remove(missions, index)
                expected[mission.id], more = nil, true
            end
        end
    end
end

-- The quests still in the round and how they stand.
local function live(self, tour)
    local platform = self.core.platform
    local missions, stages = {}, {}
    local ids = {}
    for id in pairs(self.missions) do
        ids[#ids + 1] = id
    end
    table.sort(ids)
    local grouped = platform:read(platform.api.IsInGroup) == true
    for _, id in ipairs(ids) do
        local mission = self.missions[id]
        local stage = stageOf(platform, id)
        -- What was skipped is who gives it, or its work: who takes it all the same, or
        -- finishes it, has it in the round as the others.
        if stage == "ready" or stage and not tour.taken[id] then
            tour.skips[id] = nil
        end
        -- Once taken and no more there, it was abandoned.
        if stage and stage ~= "done" then
            tour.taken[id] = true
        end
        local gone = tour.taken[id] and not stage
        if stage == "done" then
            if tour.taken[id] and not addon.contains(tour.finished, id) then
                tour.finished[#tour.finished + 1] = id
            end
        elseif gone then
            self.missions[id] = nil
        end
        stages[id] = stage
        -- Alone again, a quest for a group waits for the next one.
        local hard = mission.elite and not grouped and stage ~= "ready"
        if stage ~= "done" and not gone and not hard and (tour.skips[id] or 0) < 2 then
            missions[#missions + 1] = mission
        end
    end
    forgo(self.core, missions, stages)
    return missions, stages
end

-- Whether some of the stop under way was done: its quests may also have left the
-- round, abandoned or for a group.
local function moved(platform, tour, missions)
    local inside = {}
    for _, mission in ipairs(missions) do
        inside[mission.id] = true
    end
    for key in pairs(tour.under) do
        local kind, id = key:match("^(%a+):(%d+)")
        id = tonumber(id)
        local stage = id and stageOf(platform, id)
        if
            stage == "done"
            or kind == "take" and stage ~= nil
            or kind == "work" and (stage == "ready" or stage ~= nil and inside[id] == true)
        then
            return true
        end
    end
    return false
end

-- Moves the round on: the stop under way is over when nothing of it is left.
local function settle(platform, tour, round, missions)
    local left = false
    for _, stop in ipairs(round.stops) do
        for _, task in ipairs(stop.tasks) do
            left = left or tour.under[Stops.key(task)] == true
        end
    end
    if not left and moved(platform, tour, missions) then
        tour.done = tour.done + 1
        for _, stop in ipairs(round.stops) do
            stop.number = stop.number + 1
        end
        round.done, round.total = round.done + 1, round.total + 1
    end
    tour.under = {}
    for _, task in ipairs(round.stops[1] and round.stops[1].tasks or {}) do
        tour.under[Stops.key(task)] = true
    end
end

function Tours:work()
    local tour = self:under()
    if not tour then
        return
    end
    self:gather(tour)
    if not self.kept or self.kept.id ~= tour.zone then
        return
    end
    self.dirty = false
    local platform, row = self.core.platform, self.kept
    local missions, stages = live(self, tour)
    local late, out = {}, {}
    for id, count in pairs(tour.skips) do
        late[id] = count == 1 or nil
        local mission = self.missions[id]
        if count >= 2 and mission and stages[id] ~= "done" then
            out[#out + 1] = mission
        end
    end
    table.sort(out, function(a, b)
        return a.id < b.id
    end)
    local tasks, meanwhile = Stops.tasks(platform, tour.zone, missions, stages, late, tour.under)
    local sign = Stops.sign(tasks, meanwhile)
    if self.round and self.sign == sign then
        -- Only the counts changed, if anything: the way stays as it is.
        Stops.recount(self.round, tasks, meanwhile)
        self.round.out = out
        touch(self)
        return
    end
    self.core.slices:run("tour", function()
        return Stops.read(platform, row, tasks, meanwhile, {
            from = standing(platform, tour.zone) or tour.at or begins(self, tour.zone),
            under = tour.under,
            done = tour.done,
        })
    end, function(round)
        if self:under() ~= tour then
            return
        end
        settle(platform, tour, round, missions)
        round.out = out
        self.round, self.sign = round, sign
        local stop = round.stops[1]
        tour.at = stop and { x = stop.x, y = stop.y } or tour.at
        touch(self)
    end)
end

-- What the player does -----------------------------------------------------------

--- From the first time somebody looks at a round the rewards of its quests are
--- asked to the client too: at login Equipaggiamento has its own to ask for.
function Tours:look()
    if not self.looked then
        self.looked = true
        self.core.activities:invalidate()
    end
end

--- Follows the round of a zone.
function Tours:start(zone)
    local record = self:record()
    local row = self:row(zone)
    if not record or not row then
        return false
    end
    local quests = {}
    for _, mission in ipairs(row.missions) do
        quests[mission.id] = true
    end
    record.questTour =
        { zone = zone, quests = quests, taken = {}, skips = {}, under = {}, done = 0, finished = {} }
    self:list("questTourLater")[zone] = nil
    self.round, self.missions, self.added, self.source, self.kept = nil, {}, nil, nil, nil
    self.led, self.sign = nil, nil
    self:work()
    touch(self)
    return true
end

function Tours:stop()
    local record = self:record()
    if record then
        record.questTour = nil
    end
    self.round, self.missions, self.added, self.source, self.kept = nil, {}, nil, nil, nil
    self:release()
    touch(self)
end

--- Whether a stop can be skipped: not when it only takes quests back in the zone.
function Tours.skippable(stop)
    if stop and stop.zone then
        return true
    end
    for _, task in ipairs(stop and stop.tasks or {}) do
        if task.kind ~= "hand" then
            return true
        end
    end
    return false
end

--- Puts the stop under way at the end of the round; the second time, or when
--- nothing else is left, its quests leave the round. Before leaving for the zone it
--- is the preparation that goes away, unless the stop was `listed` on the page.
function Tours:skip(listed)
    local tour, round = self:under(), self.round
    local pack = tour and not listed and self:packing(tour)
    if pack then
        tour.prepared = tour.prepared or not pack.passing or nil
        addon.QuestTourPack.leave(tour, pack)
        touch(self)
        return true
    end
    local carried = tour and round and not round.stops[1] and self:carried(tour)
    if carried then
        tour.left = tour.left or {}
        for _, task in ipairs(carried.tasks) do
            tour.left[task.quest] = true
        end
        self.led = nil
        touch(self)
        return true
    end
    local stop = round and round.stops[1]
    if not tour or not Tours.skippable(stop) then
        return false
    end
    for _, task in ipairs(stop.tasks) do
        if task.kind ~= "hand" then
            local count = tour.skips[task.quest] or 0
            tour.skips[task.quest] = (#round.stops == 1 or count > 0) and 2 or 1
        end
    end
    tour.under, self.led, self.sign = {}, nil, nil
    self:work()
    return true
end

--- Puts a quest that left the round back in it.
function Tours:restore(id)
    local tour = self:under()
    if tour then
        tour.skips[id] = nil
        self:work()
    end
end

--- "Non ora": the zone comes after the others until tomorrow.
function Tours:later(zone)
    self:list("questTourLater")[zone] = self.core.platform:serverTime() or 0
    touch(self)
end

-- Too little to keep ----------------------------------------------------------

--- The quests of the journal that give too little, without those to keep.
function Tours:leaves()
    local result = self.core.activities.result
    local kept, rows = self:list("questTourKept"), {}
    for _, mission in ipairs(result and result.tours and result.tours.leave or {}) do
        if
            not kept[mission.id]
            and addon.Navigation.questStage(self.core.platform, mission.id) == "active"
        then
            rows[#rows + 1] = mission
        end
    end
    return rows
end

function Tours:keep(id)
    self:list("questTourKept")[id] = true
    touch(self)
end

--- The places of the journal: how many are taken and how many there are.
function Tours:places()
    local platform = self.core.platform
    local log = platform.api.C_QuestLog
    local limit = platform:read(log and log.GetMaxNumQuestsCanAccept)
    -- The number the journal itself shows; the quests read when it is not told.
    local taken = log
        and platform:read(function()
            return select(2, log.GetNumQuestLogEntries())
        end)
    return addon.isInteger(taken, 0, 500) and taken or #(addon.NameCatalog.quests(platform) or {}),
        addon.isInteger(limit, 10, 200) and limit or Plan.places
end

-- What is lost by leaving a quest: its experience, more when part of it is done,
-- less when it takes a group, and that of the quests it leads to.
local function cost(mission)
    return ((mission.xp or 0) * (1 + mission.part) + (mission.ahead or 0)) * (mission.elite and 0.5 or 1)
end

--- What can be left to make room, the one that is worth the least first, without
--- those of the round under way and those to keep; then how many wait to be handed
--- in. Nil until the quests have been looked at.
function Tours:space()
    local platform = self.core.platform
    local result = self.core.activities.result
    local plan = result and result.tours
    if not plan then
        return nil, 0
    end
    local kept, under, rows, ready = self:list("questTourKept"), self:under(), {}, 0
    for _, mission in ipairs(plan.space) do
        if
            not kept[mission.id]
            and not (under and under.quests[mission.id])
            and addon.Navigation.questStage(platform, mission.id) == "active"
        then
            mission.part = Plan.part(platform, mission)
            rows[#rows + 1] = mission
        end
    end
    table.sort(rows, function(a, b)
        local first, second = cost(a), cost(b)
        if first ~= second then
            return first < second
        end
        return a.id < b.id
    end)
    for _, quest in ipairs(addon.NameCatalog.quests(platform) or {}) do
        ready = ready + (addon.Navigation.questStage(platform, quest.id) == "ready" and 1 or 0)
    end
    return rows, ready
end

-- What the client needs to abandon a quest.
local function abandoning(platform)
    local log = platform.api.C_QuestLog
    return type(log) == "table"
            and type(log.SetSelectedQuest) == "function"
            and type(log.SetAbandonQuest) == "function"
            and type(log.GetAbandonQuest) == "function"
            and type(log.AbandonQuest) == "function"
            and log
        or nil
end

--- Whether the client lets the addon abandon a quest.
function Tours:canAbandon(id)
    local log = abandoning(self.core.platform)
    return log ~= nil
        and (
            type(log.CanAbandonQuest) ~= "function"
            or self.core.platform:read(log.CanAbandonQuest, id) == true
        )
end

-- Chooses the quest to abandon, gives its number to `act` and puts back the one
-- chosen before, and the one that the question of the client is about: its
-- "Yes" would abandon ours. The number the client has is checked: never another
-- quest.
local function choose(platform, id, act)
    local log = abandoning(platform)
    if not log then
        return false
    end
    return platform:read(function()
        local before = type(log.GetSelectedQuest) == "function" and platform:plain(log.GetSelectedQuest())
        local asked = platform:plain(log.GetAbandonQuest())
        log.SetSelectedQuest(id)
        log.SetAbandonQuest()
        local right = platform:plain(log.GetAbandonQuest()) == id
        -- Whatever happens, what was chosen before is put back.
        local ok, result
        if right then
            ok, result = pcall(act, log)
        end
        if addon.Profile.id(asked) and asked ~= id and platform:plain(log.IsOnQuest(asked)) == true then
            log.SetSelectedQuest(asked)
            log.SetAbandonQuest()
        end
        if type(before) == "number" and before > 0 and before ~= id then
            log.SetSelectedQuest(before)
        end
        return ok and result or nil
    end)
end

--- The names of the items lost with a quest.
function Tours:lost(id)
    local platform, names = self.core.platform, {}
    local items = choose(platform, id, function(log)
        return type(log.GetAbandonQuestItems) == "function" and log.GetAbandonQuestItems() or nil
    end)
    for index = 1, type(items) == "table" and math.min(#items, 8) or 0 do
        local item = platform:plain(items[index])
        names[#names + 1] = addon.Profile.id(item) and addon.NameCatalog.itemName(platform, item) or nil
    end
    return names
end

--- Abandons a quest; asked and confirmed by the player in the window.
function Tours:abandon(id)
    return choose(self.core.platform, id, function(log)
        log.AbandonQuest()
        return true
    end) == true
end

--- Abandons a quest the player confirmed: whether it was, and what to say of it.
function Tours:drop(mission)
    local texts, platform = addon.L.tours, self.core.platform
    local name = addon.Widgets.display(mission.name)
    if platform:inCombat() then
        return false, addon.L.why.combat
    end
    local stage = addon.Navigation.questStage(platform, mission.id)
    local done = stage == "active" and self:canAbandon(mission.id) and self:abandon(mission.id)
    local said = done and texts.abandoned
        or stage == "ready" and texts.abandonReady
        or not stage and texts.abandonGone
        or texts.abandonFailed
    touch(self)
    return done, said:format(name)
end

-- Where the player is ------------------------------------------------------------

local function indoors(platform)
    return platform:read(platform.api.IsInInstance) == true
end

--- Whether the journal has no place for what the stop gives.
function Tours:crowded(stop)
    local taken, limit = self:places()
    local taking = false
    for _, task in ipairs(stop.tasks) do
        taking = taking or task.kind == "take"
    end
    return taking and taken >= limit
end

-- The quests done in the round that are handed in out of its zone: a stop where
-- the nearest one is, nil without any. Worked out again when the journal, the
-- round or the zone of the player changes.
function Tours:carried(tour)
    local platform = self.core.platform
    local sign = ("%s|%d|%d"):format(tostring(self.journal), self.version, Signals.zone(platform))
    if self.carrying and self.carrying.sign == sign then
        return self.carrying.stop
    end
    local best, places = nil, {}
    for id in pairs(tour.taken) do
        local mission = self.missions[id]
        if mission and not (tour.left and tour.left[id]) and stageOf(platform, id) == "ready" then
            local place = Plan.person(id, "finish", tour.zone)
            if place and place.map and place.x and place.map ~= tour.zone and not Plan.indoors(id, place) then
                local way = self.journey:way({ map = place.map, x = place.x, y = place.y })
                local entry =
                    { mission = mission, map = place.map, x = place.x, y = place.y, npc = place.npc }
                entry.cost = way.cost
                places[#places + 1] = entry
                if
                    way.cost
                    and way.cost <= Tours.carry
                    and (not best or way.cost < best.cost or way.cost == best.cost and id < best.mission.id)
                then
                    best = entry
                end
            end
        end
    end
    local near = { best }
    for _, entry in ipairs(places) do
        if
            best
            and entry ~= best
            and entry.map == best.map
            and addon.QuestRoute.distance(entry, best) <= addon.QuestRoute.people
        then
            near[#near + 1] = entry
        end
    end
    -- The ways just worked out may be new: the sign is the one of before.
    self.carrying = { sign = sign, stop = best and Stops.away(platform, best.map, near) or nil }
    return self.carrying.stop
end

--- The way to the zone of a round, for who is not there: nil in it, and where the
--- client does not say where the player is.
function Tours:approach(round)
    local stop = round.stops[1]
    local here = Signals.zone(self.core.platform)
    if not stop or here == 0 or here == round.zone or indoors(self.core.platform) then
        return nil
    end
    return self.journey:way({ map = round.zone, x = stop.x, y = stop.y })
end

-- A stop to do now: where it is, or the way there from another zone.
function Tours:lead(round, stop, following)
    local zone, here = stop.zone or round.zone, Signals.zone(self.core.platform)
    if here == zone or here == 0 then
        return { kind = "stop", round = round, stop = stop, following = following }
    end
    return {
        kind = "travel",
        round = round,
        stop = stop,
        zone = zone,
        way = self.journey:way({ map = zone, x = stop.x, y = stop.y }),
    }
end

--- What to prepare before the first journey to the zone, nil when there is nothing:
--- who is there already is not sent back. Later, what to take from a bank they pass by.
function Tours:packing(tour)
    local round = self.round
    if not round or not round.stops[1] or Journey.airborne(self.core.platform) then
        return nil
    end
    local first = not tour.reached and not tour.prepared and self:approach(round)
    return first and self.pack:read(tour, round) or self.pack:passing(tour, round)
end

--- To buy an item or to have it in another way.
function Tours:choose(item, way)
    local tour = self:under()
    if tour then
        self.pack:choose(tour, item, way)
        -- Who wants to buy asks for the arrow, also when another guide has it.
        self.led = way ~= "buy" and self.led or nil
        touch(self)
    end
end

--- What the window shows: nil when it stays away, else { kind = "stop", stop,
--- following }, { kind = "prepare", stop, pack, zone, way? } before the first journey
--- to the zone and beside a bank that has something for it, { kind = "travel", stop, zone, way } out of the zone of the stop,
--- { kind = "wait" } while it is not known yet what comes next,
--- { kind = "leave", mission, index, count, following }, { kind = "next", row } or
--- { kind = "over" }, with the round.
function Tours:state()
    local tour, round = self:under(), self.round
    if not tour or not round or round.zone ~= tour.zone or indoors(self.core.platform) then
        return nil
    end
    local stop = round.stops[1]
    local pack = self:packing(tour)
    if pack then
        return {
            kind = "prepare",
            round = round,
            stop = stop,
            pack = pack,
            zone = round.zone,
            way = self:approach(round),
        }
    elseif stop and not self:crowded(stop) then
        return self:lead(round, stop, round.stops[2])
    elseif not stop and self.late then
        return { kind = "wait", round = round }
    end
    local leaves = self:leaves()
    if leaves[1] then
        return {
            kind = "leave",
            round = round,
            mission = leaves[1],
            count = #leaves,
            following = leaves[2],
        }
    elseif stop then
        return self:lead(round, stop, round.stops[2])
    end
    local carried = self:carried(tour)
    if carried then
        return self:lead(round, carried)
    end
    local zones = self:zones() or {}
    return { kind = zones[1] and "next" or "over", round = round, row = zones[1] }
end

-- The arrow -----------------------------------------------------------------------

-- Takes the arrow away, when it is the one of the round.
function Tours:release()
    local pointer = addon.WorldMap.pointer
    if pointer and pointer.owner == Tours.owner and not self.core.platform:inCombat() then
        addon.WorldMap.dropPin(self.core.platform)
        pointer:clear()
    end
    self.led = nil
end

--- What to do at a stop, in a line.
function Tours.says(stop)
    local L, parts = addon.L.tours, {}
    for _, line in ipairs(stop.lines) do
        parts[#parts + 1] = (L.does[line.kind]):format(line.name or "")
        if #parts == 2 then
            break
        end
    end
    return table.concat(parts, ", ")
end

-- Points at the stop under way, once for each: who chooses another place, or
-- closes the arrow, keeps it until the next stop. On the way to the zone they keep
-- it until they are there, whatever zones and flights they pass: «Portami qui» of a
-- dungeon gives up when another guide takes the arrow.
function Tours:point(state)
    local stop = state and state.stop
    local pointer = addon.WorldMap.pointer
    if
        stop
        and (state.kind == "travel" or state.kind == "prepare")
        and self.led
        and pointer
        and pointer:enabled()
        and pointer.owner ~= Tours.owner
    then
        return
    end
    if not stop or state.way and state.way.flying then
        self:release()
        return
    end
    local map, x, y, label, detail =
        stop.zone or state.round.zone, stop.x, stop.y, stop.title, Tours.says(stop)
    local place = state.pack and state.pack.place
    if place then
        map, x, y, label, detail = place.map, place.x, place.y, place.npc, place.place
    elseif state.way then
        local leg = state.way.legs and state.way.legs[1]
        local name = addon.NameCatalog.zoneName(self.core.platform, map) or ""
        label, detail = addon.L.tours.reach:format(name), nil
        if leg and leg.kind ~= "walk" then
            map, x, y = leg.from.map, leg.from.x, leg.from.y
            label = leg.from.npc or leg.from.place
            detail = addon.L.tours.by[leg.kind] .. " " .. (leg.to.town or leg.to.place)
        end
    end
    local key = ("%d:%.1f:%.1f"):format(map, x, y)
    if self.led == key or self.core.platform:inCombat() then
        return
    end
    self.led = key
    addon.WorldMap.lead(self.core.platform, map, x, y, label, Tours.owner, detail)
end

-- Running ------------------------------------------------------------------------

--- Something of the journal changed.
function Tours:journalChanged()
    self.dirty = true
end

-- Whether the last rounds were made for the journal, the level and the group of
-- now: only when they were not, and not at every creature killed, others are
-- asked for, and the scan that makes them does not wait for its turn.
function Tours:follow()
    local core, tours = self.core, planOf(self)
    local activities = core.activities
    local sign = Plan.sign(core.platform, addon.NameCatalog.quests(core.platform), core.groups:level())
    if self.journal ~= sign then
        self.journal, self.dirty = sign, true
    end
    self.late = not tours or tours.sign ~= sign
    if self.late then
        activities:snapshot()
        activities:hurry()
    elseif tours.loading then
        -- The client is still loading names and rewards: each asks for another scan.
        activities:snapshot()
    end
end

-- The first time in the zone, before anything is done, the round begins from where
-- the player came in. A change of zone draws the page again.
function Tours:arrive()
    local platform, tour = self.core.platform, self:under()
    local here = Signals.zone(platform)
    if here == tour.zone and not tour.reached and not Journey.airborne(platform) then
        tour.reached = true
        if tour.done == 0 and next(tour.skips) == nil and standing(platform, tour.zone) then
            tour.under, tour.at, self.sign, self.dirty = {}, nil, nil, true
        end
    end
    if self.passed ~= here then
        self.passed = here
        touch(self)
    end
end

--- Every half second while Viperium runs: nothing to do without a round.
function Tours:tick()
    if not self.core:ready() then
        return nil
    end
    if self.owner ~= self.core.character then
        self:reset()
        self.owner = self.core.character
    end
    if self:under() and grown(self) then
        self:stop()
    end
    if not self:under() then
        -- A round closed in a fight left its arrow.
        self:release()
        if self.looked and not planOf(self) and not grown(self) then
            self:follow()
        end
        return nil
    end
    self:arrive()
    self:follow()
    if self.dirty or self.source ~= planOf(self) then
        self:work()
    end
    local state = self:state()
    self:point(state)
    return state
end

--- The line about a quest that joined the round by itself, for a few seconds.
function Tours:news()
    local now = self.core.platform:time() or 0
    return self.added and now - self.added.at < Tours.notice and self.added.name or nil
end
