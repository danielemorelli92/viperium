local _, addon = ...
-- The round the player follows: which zone, at which stop, what was skipped. It
-- is worked out again only when something happens (a quest taken, an objective
-- done, a quest handed in or abandoned, a level, another scan), never with
-- time, and the stop under way stays until it is done, skipped or gone.
local Stops, Signals = addon.QuestTourStops, addon.SignalReader
local Tours = {
    owner = "tour",
    -- Seconds the line of a quest that joined the round is shown.
    notice = 8,
    -- Seconds a zone put off stays last.
    rest = 64800,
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
    self.led, self.version = nil, (self.version or 0) + 1
end

function Tours:record()
    local private = self.core.private
    return private and type(private.record) == "function" and private:record() or nil
end

-- What is saved of the round under way: { zone, quests, out, late, under, done,
-- finished, reached, taken, skips }.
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

--- The zones of the last scan, those put off after the others; nil while there
--- is none.
function Tours:zones()
    local result = self.core.activities.result
    local tours = result and result.tours
    if not tours then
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

local function stageOf(platform, id)
    local stage = addon.Navigation.questStage(platform, id)
    if not stage and platform:read(platform.api.C_QuestLog.IsQuestFlaggedCompleted, id) == true then
        return "done"
    end
    return stage
end

-- The quests of the journal, as one text: another one asks for another scan.
local function journalOf(platform)
    local ids = {}
    for index, quest in ipairs(addon.NameCatalog.quests(platform) or {}) do
        ids[index] = quest.id
    end
    table.sort(ids)
    return table.concat(ids, " ")
end

-- Working it out ------------------------------------------------------------------

-- The round of a zone nobody follows yet.
function Tours:preview(zone)
    local source = self.core.activities.result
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
        return Stops.read(platform, row, tasks, meanwhile, { from = standing(platform, zone) })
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
    for _, fact in ipairs(addon.ZoneQuestData[tour.zone] or {}) do
        if fact.id == mission.id then
            for _, list in ipairs({ fact.any or {}, fact.all or {} }) do
                for _, id in ipairs(list) do
                    if tour.quests[id] then
                        return true
                    end
                end
            end
        end
    end
    return false
end

-- Takes what the last scan says into the round under way.
function Tours:gather(tour)
    local result = self.core.activities.result
    if not result or not result.tours or self.source == result then
        return
    end
    self.source = result
    local row = self:row(tour.zone) or self.kept and self.kept.id == tour.zone and self.kept
    if not row then
        local name = addon.NameCatalog.zoneName(self.core.platform, tour.zone)
        row = { id = tour.zone, name = name or "", missions = {}, refused = {} }
    end
    self.kept = row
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

-- The quests still in the round and how they stand.
local function live(self, tour)
    local platform = self.core.platform
    local missions, stages = {}, {}
    local ids = {}
    for id in pairs(self.missions) do
        ids[#ids + 1] = id
    end
    table.sort(ids)
    for _, id in ipairs(ids) do
        local mission = self.missions[id]
        local stage = stageOf(platform, id)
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
        if stage ~= "done" and not gone and (tour.skips[id] or 0) < 2 then
            missions[#missions + 1] = mission
        end
    end
    -- What waits for a quest that is out is out too.
    local more = true
    while more do
        more = false
        for index = #missions, 1, -1 do
            local mission = missions[index]
            if not stages[mission.id] then
                for _, before in ipairs(mission.before or {}) do
                    if stages[before] ~= "done" and (tour.skips[before] or 0) >= 2 then
                        table.remove(missions, index)
                        more = true
                        break
                    end
                end
            end
        end
    end
    return missions, stages
end

-- Moves the round on: the stop under way is done when nothing of it is left.
local function settle(tour, round)
    local left = false
    for _, stop in ipairs(round.stops) do
        for _, task in ipairs(stop.tasks) do
            left = left or tour.under[Stops.key(task)] == true
        end
    end
    if next(tour.under) and not left then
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
    local tasks, meanwhile = Stops.tasks(platform, tour.zone, missions, stages, late)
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
            from = standing(platform, tour.zone) or tour.at,
            under = tour.under,
            done = tour.done,
        })
    end, function(round)
        if self:under() ~= tour then
            return
        end
        settle(tour, round)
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

--- Whether a stop can be skipped: not when it only takes quests back.
function Tours.skippable(stop)
    for _, task in ipairs(stop and stop.tasks or {}) do
        if task.kind ~= "hand" then
            return true
        end
    end
    return false
end

--- Puts the stop under way at the end of the round; the second time, or when
--- nothing else is left, its quests leave the round.
function Tours:skip()
    local tour, round = self:under(), self.round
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
-- chosen before. The number the client has is checked: never another quest.
local function choose(platform, id, act)
    local log = abandoning(platform)
    if not log then
        return false
    end
    return platform:read(function()
        local before = type(log.GetSelectedQuest) == "function" and platform:plain(log.GetSelectedQuest())
        log.SetSelectedQuest(id)
        log.SetAbandonQuest()
        local right = platform:plain(log.GetAbandonQuest()) == id
        local result = right and act(log)
        if type(before) == "number" and before > 0 and before ~= id then
            log.SetSelectedQuest(before)
        end
        return result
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

-- Where the player is ------------------------------------------------------------

local function indoors(platform)
    return platform:read(platform.api.IsInInstance) == true
end

--- Whether the journal has no place for what the stop gives.
function Tours:crowded(stop)
    local platform = self.core.platform
    local log = platform.api.C_QuestLog
    local limit = platform:read(log and log.GetMaxNumQuestsCanAccept)
    local taking = false
    for _, task in ipairs(stop.tasks) do
        taking = taking or task.kind == "take"
    end
    return taking and addon.isInteger(limit, 10, 200) and #(addon.NameCatalog.quests(platform) or {}) >= limit
end

--- What the window shows: nil when it stays away, else { kind = "stop", stop,
--- following } , { kind = "leave", mission, index, count, following }, { kind =
--- "next", row } or { kind = "over" }, with the round.
function Tours:state()
    local tour, round = self:under(), self.round
    if not tour or not round or round.zone ~= tour.zone or indoors(self.core.platform) then
        return nil
    end
    local here = Signals.zone(self.core.platform)
    if here == tour.zone then
        tour.reached = true
    elseif tour.reached and #round.stops > 0 then
        return nil
    end
    local stop = round.stops[1]
    if stop and not self:crowded(stop) then
        return { kind = "stop", round = round, stop = stop, following = round.stops[2] }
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
        return { kind = "stop", round = round, stop = stop, following = round.stops[2] }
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
-- closes the arrow, keeps it until the next stop.
function Tours:point(state)
    local stop = state and state.kind == "stop" and state.stop
    if not stop then
        self:release()
        return
    end
    local key = ("%d:%.1f:%.1f"):format(state.round.zone, stop.x, stop.y)
    if self.led == key or self.core.platform:inCombat() then
        return
    end
    self.led = key
    addon.WorldMap.lead(
        self.core.platform,
        state.round.zone,
        stop.x,
        stop.y,
        stop.title,
        Tours.owner,
        Tours.says(stop)
    )
end

-- Running ------------------------------------------------------------------------

--- Something of the journal changed.
function Tours:journalChanged()
    self.dirty = true
end

-- Whether the scan of the advice is older than the journal: only then, and not
-- at every creature killed, another one is asked for.
function Tours:follow()
    local core = self.core
    local journal = journalOf(core.platform) .. "/" .. tostring(core.groups:level())
    if self.journal ~= journal then
        local result = core.activities.result
        self.journal, self.wanted = journal, result and result.tours or false
    end
    if self.wanted ~= nil then
        local result = core.activities:snapshot()
        if result and result.tours and result.tours ~= self.wanted then
            self.wanted = nil
            self.dirty = true
        end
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
    if not self:under() then
        return nil
    end
    self:follow()
    if self.dirty or self.source ~= self.core.activities.result then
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
