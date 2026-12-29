local _, addon = ...
local L, Art = addon.L, addon.Art
local display = addon.Widgets.display
-- The guides a player follows: a reputation, a dungeon key, a profession, a
-- holiday or the preparation of a dungeon. Every kind reads into the same
-- short summary (how far, what comes next, where it opens), which Panoramica
-- shows as a card. Until the player edits the list, the addon picks it with
-- the same rule for everybody.
local Guides = {}
Guides.__index = Guides
addon.Guides = Guides

-- What Panoramica holds without turning into a list.
Guides.limit = 8
local automatic = 4
-- Comparing every recipe of a profession is most of the work here. The answer
-- is kept for a while; what a profession reads (`Guides:stale`: bags, bank,
-- mail, recipes, place), its rank or the level ends it before. Only prices may
-- wait.
local stepKept = 30
-- Below this level a dungeon key is not advised yet.
local accessLevel = 50
Guides.accesses = { "ubrs", "onyxia", "scholomance", "dalaran", "barrow" }
-- The instance each access opens.
Guides.accessInstances = {
    dalaran = "cityOfDalaran",
    scholomance = "scholomance",
    ubrs = "upperBlackrockSpire",
    onyxia = "onyxiasLair",
    barrow = "barrowDeeps",
}

function Guides.id(kind, key)
    return kind .. ":" .. tostring(key)
end

--- The kind and the key of an id, the key as a number when it is one.
function Guides.split(id)
    local kind, key = tostring(id):match("^(%a+):(.+)$")
    return kind, tonumber(key) or key
end

--- The guides of a character: one for each core.
function Guides.of(core)
    if not core.guides then
        core.guides = setmetatable({ core = core, steps = {}, revision = 0 }, Guides)
    end
    return core.guides
end

--- Forgets the choice of the addon: quests, bags, standings or the level are
--- no longer what they were. The advice sees by itself whether it still holds.
function Guides:dirty()
    self.chosen = nil
    if self.owner ~= self.core.character then
        self.owner, self.steps, self.advised = self.core.character, {}, nil
    end
end

--- What the professions read has changed: every step is asked again, over a few
--- frames on a page that nobody has just opened (`patient`).
function Guides:stale()
    for _, kept in pairs(self.steps) do
        kept.til = 0
    end
    if self.patient and self.core.slices then
        self:renew()
    else
        self.chosen, self.advised = nil, nil
    end
end

function Guides:lists(create)
    local settings = self.core.settings
    if type(settings) ~= "table" then
        return {}
    end
    if type(settings.followed) ~= "table" then
        if not create then
            return {}
        end
        settings.followed = {}
    end
    return settings.followed
end

--- The list the player made for this character, nil until they edit it.
function Guides:own()
    local list = self.core.character and self:lists()[self.core.character]
    return type(list) == "table" and list or nil
end

--- The followed guides, chosen by the player or by the addon.
function Guides:ids()
    return self:own() or self:automatic()
end

function Guides:follows(id)
    for index, entry in ipairs(self:ids()) do
        if entry == id then
            return index
        end
    end
    return nil
end

--- Follows or leaves a guide. False when the list is full.
function Guides:follow(id, on)
    local owner = self.core.character
    if not owner or not Guides.split(id) then
        return false
    end
    local list = {}
    for _, entry in ipairs(self:ids()) do
        -- A guide that is over, such as last year's holiday, leaves its place.
        if entry ~= id and self:read(entry) then
            list[#list + 1] = entry
        end
    end
    if on and #list >= Guides.limit then
        return false
    elseif on then
        list[#list + 1] = id
    end
    self:lists(true)[owner] = list
    return true
end

--- Back to the choice of the addon.
function Guides:reset()
    self:lists(true)[self.core.character] = nil
end

-- When a step is asked again.
local function lasts(step, at)
    -- The level of what it crafts may still be on its way from the server.
    return at + (step and step.crafted and not step.requiredLevel and 5 or stepKept)
end

local function sameStep(first, second)
    if not first or not second then
        return first == second
    end
    for key, value in pairs(first) do
        if second[key] ~= value then
            return false
        end
    end
    for key in pairs(second) do
        if first[key] == nil then
            return false
        end
    end
    return true
end

--- What a profession asks for now (ProfessionStep), kept for a while. A page
--- that is not in a hurry gets the last answer while the next one is made.
function Guides:professionStep(id, context)
    local rank = context.skills and context.skills[id]
    local at = self.core.platform:serverTime()
    local kept = self.steps[id]
    if not kept or not self.patient or not self.core.slices then
        if not kept or kept.rank ~= rank or kept.level ~= context.level or at >= kept.til then
            local step = addon.ProfessionStep.read(self.core, id, context.level)
            kept = { rank = rank, level = context.level, step = step, til = lasts(step, at) }
            self.steps[id] = kept
        end
    elseif kept.rank ~= rank or kept.level ~= context.level or at >= kept.til then
        kept.rank, kept.level, kept.til = rank, context.level, 0
        self:renew()
    end
    return kept.step
end

-- Reads the steps that are too old in slices. The page changes only when one
-- says something else (`revision`).
function Guides:renew()
    local core = self.core
    core.slices:run("guides", function()
        local ids, steps = {}, self.steps
        for id in pairs(steps) do
            ids[#ids + 1] = id
        end
        for _, id in ipairs(ids) do
            local kept, at = steps[id], core.platform:serverTime()
            if at >= kept.til then
                -- Before reading: an error leaves the last answer for a while.
                kept.til = at + stepKept
                local step = addon.ProfessionStep.sliced(core, id, kept.level)
                if not sameStep(kept.step, step) then
                    kept.step, self.renewed = step, true
                end
                -- Unless something changed during the reading.
                if kept.til ~= 0 then
                    kept.til = lasts(step, at)
                end
                addon.breathe()
            end
        end
    end, function()
        if self.renewed then
            self.renewed, self.chosen, self.advised = nil, nil, nil
            self.revision = self.revision + 1
        end
    end)
end

--- The suggestions for the character (HomeAdvice), all kinds in turn, kept
--- while nothing they are made from is read again.
function Guides:advice()
    local core = self.core
    local snapshot, loading = core.activities:snapshot()
    local gains = core.reputationGains and core.reputationGains:current()
    local reputations, context = addon.ReputationGuide.read(core)
    if not context then
        return {}
    end
    local kept = self.advised
    if
        kept
        and kept.snapshot == snapshot
        and kept.gains == gains
        and kept.reputations == reputations
        -- A reading under way matters only while there is nothing to advise.
        and (kept.loading == loading or not addon.HomeAdvice.bare(kept.rows))
    then
        return kept.rows
    end
    local members = core.roster and core.roster.members
    local member = members and members[core.character]
    local rows = addon.HomeAdvice.list({
        platform = core.platform,
        level = context.level,
        classID = member and member.classID,
        raceID = member and member.raceID,
        snapshot = snapshot,
        loading = loading,
        skills = context.skills,
        reputations = reputations,
        context = context,
        gains = gains,
        nextStep = function(id)
            return self:professionStep(id, context)
        end,
    }, 10)
    self.advised =
        { snapshot = snapshot, gains = gains, reputations = reputations, loading = loading, rows = rows }
    return rows
end

--- The guide a suggestion belongs to, nil when it has none.
function Guides.adviceID(row)
    local target = type(row.target) == "table" and row.target or {}
    if row.page == "activities" and target.dungeonKey then
        return Guides.id("dungeon", target.dungeonKey)
    elseif row.page == "reputations" and target.faction then
        return Guides.id("reputation", target.faction)
    elseif row.page == "rewardRecipeMaterials" and target.id then
        return Guides.id("profession", target.id)
    end
    return nil
end

--- The first choice, the same rule for everybody: the reputation with the
--- best reward (or the one already going), the profession left behind, the
--- dungeon with most to offer and a key already started.
function Guides:automatic()
    local chosen = self.chosen
    -- Nothing read yet: the choice is made again at the next look.
    if chosen and (chosen[1] or self.chosenAt == self.core.platform:time()) then
        return chosen
    end
    local rows = self:advice()
    local list, seen = {}, {}
    local function add(id)
        local kind = id and Guides.split(id)
        if kind and not seen[kind] and #list < automatic then
            local guide = self:read(id)
            if guide and not guide.finished then
                seen[kind], list[#list + 1] = true, id
            end
        end
    end
    -- A raid the player signed up to comes before any advice.
    local at = self.core.platform:serverTime()
    for _, entry in ipairs(at and addon.Squads.of(self.core):joined(at) or {}) do
        add(Guides.id("raid", entry.raid))
    end
    for _, section in ipairs({ "reputations", "professions", "gear" }) do
        for _, row in ipairs(rows) do
            if row.section == section then
                add(Guides.adviceID(row))
            end
        end
    end
    for _, status in ipairs(addon.ReputationGuide.read(self.core) or {}) do
        if status.state == "now" and addon.ReputationGuide.earned(status) > 0 then
            add(Guides.id("reputation", status.faction.id))
        end
    end
    for _, key in ipairs(Guides.accesses) do
        local guide = self:read(Guides.id("access", key))
        if guide and (guide.started or guide.done > 0) then
            add(guide.id)
        end
    end
    self.chosen, self.chosenAt = list, self.core.platform:time() or false
    return list
end

local readers = {}

function readers.reputation(self, id)
    local rows, context = addon.ReputationGuide.read(self.core)
    for _, status in ipairs(rows or {}) do
        if status.faction.id == id then
            local phases = addon.ReputationJourney.phases(status)
            local texts = L.reputationJourney[id]
            local guide = {
                title = display(status.faction.name),
                subject = { file = Art.reputationFile(id) },
                page = "reputations",
                target = id,
                finished = status.complete,
                done = 0,
                total = #phases,
                level = context.level,
            }
            for _, row in ipairs(phases) do
                guide.done = guide.done + (row.state == "done" and 1 or 0)
                if row.state == "now" and not guide.next then
                    guide.part = row.part
                    guide.next = texts and texts.phases[row.index][1]
                end
            end
            return guide
        end
    end
end

local function onyxiaSteps(self)
    local access = addon.RewardAccess.readOnyxia(self.core.platform, true)
    local platform = self.core.platform
    local faction = platform:read(platform.api.UnitFactionGroup, "player")
    local route = addon.RewardAccessData.routes[faction] or {}
    local start = access.guide and L.accessGuideSteps[access.guide]
    local result = { total = #route, done = access.passed, next = start and start[1] }
    for index, step in ipairs(route) do
        if access.step == step.title then
            result.done, result.started = index - 1, true
            result.next = (access.turnIn and L.accessTurnInStep or L.accessActiveStep):format(step.title)
        end
    end
    result.finished = access.amulets ~= nil and access.amulets > 0
    return result
end

function readers.access(self, key)
    local instance = Guides.accessInstances[key]
    if not instance then
        return nil
    end
    local guide
    if key == "onyxia" then
        guide = onyxiaSteps(self)
    else
        local route = addon.RewardKeys.read(self.core.platform, key)
        guide = { total = #route.steps, done = 0, finished = route.hasKey }
        for _, step in ipairs(route.steps) do
            guide.done = guide.done + (step.state == "done" and 1 or 0)
            guide.started = guide.started or step.state == "current"
        end
        guide.next = route.next and L.accessKeyRoutes[key][route.next][1]
        guide.step = route.next
    end
    if guide.finished then
        guide.done = guide.total
    end
    guide.title = display(addon.DungeonCatalogue.name(self.core.platform, instance) or "")
    guide.subject = Art.dungeonSubject(instance)
    guide.page, guide.target = "rewardAccess", key
    return guide
end

function readers.profession(self, id)
    local core = self.core
    local _, context = addon.ReputationGuide.read(core)
    local profile = core.profiles and core.profiles:localProfile(core.character)
    for _, skill in ipairs(context and profile and profile.professions and profile.professions.values or {}) do
        if skill.id == id then
            local step = self:professionStep(id, context) or {}
            local crafted = step.kind == "next"
                and step.crafted
                and addon.NameCatalog.itemName(core.platform, step.crafted)
            return {
                title = display(skill.name),
                subject = { file = Art.professionPicture(id) },
                page = "rewardRecipeMaterials",
                target = { id = id },
                done = skill.rank,
                total = 300,
                count = L.guideRank:format(skill.rank, 300),
                finished = step.kind == "complete" or skill.rank >= 300,
                next = step.text or crafted and L.guideCraft:format(display(crafted)) or L.homeProfessionNext,
            }
        end
    end
end

function readers.holiday(self, key)
    local core, Events = self.core, addon.WorldEvents
    local at = core.platform:serverTime()
    for _, event in ipairs(at and Events.active(at) or {}) do
        if event.key == key then
            local members = core.roster and core.roster.members
            local member = members and members[core.character]
            local level = member and member.level
            local done, ahead, first = 0, 0, nil
            for _, section in ipairs(event.guide.sections) do
                for _, block in ipairs(section.blocks) do
                    -- A quest that asks for a profession rank is optional.
                    if block.quest and not block.skill then
                        local status = Events.status(core.platform, event, block, level, at)
                        local reached = not (level and block.level) or level >= block.level
                        if status == "done" then
                            done = done + 1
                        elseif status == "active" or reached then
                            -- One that waits for its day is still ahead.
                            ahead = ahead + 1
                            first = first or status ~= "soon" and block or nil
                        end
                    end
                end
            end
            return {
                title = event.guide.name,
                subject = { file = Art.picture(event.guide.cover) },
                page = "worldEvents",
                target = key,
                done = done,
                total = done + ahead,
                finished = done > 0 and ahead == 0,
                next = first and display(addon.GameNames.quest(first.quest, first.card))
                    or event.guide.summary,
            }
        end
    end
end

-- What a dungeon asks for before going: quests to hand in, prequests, quests
-- to take, then the run itself.
local function dungeonNext(plan)
    local function named(text, entry)
        return text:format(display(entry.name))
    end
    if plan.deliver[1] then
        return named(L.guideDeliver, plan.deliver[1])
    end
    for _, group in ipairs(plan.groups) do
        for _, step in ipairs(group.steps) do
            if step.now then
                local text = step.stage == "ready" and L.guideDeliver
                    or step.stage and L.guideComplete
                    or L.guideTake
                return named(text, step)
            end
        end
    end
    if plan.pickup[1] then
        return named(L.guideTake, plan.pickup[1])
    end
    return #plan.inside > 0 and L.guideRunQuests or L.guideRun
end

function readers.dungeon(self, key)
    local core = self.core
    local Catalogue, Plan = addon.DungeonCatalogue, addon.DungeonPlan
    local subject = Art.dungeonSubject(key)
    local _, context = addon.ReputationGuide.read(core)
    if not subject or not context then
        return nil
    end
    local members = core.roster and core.roster.members
    local platform = core.platform
    local faction = platform:read(platform.api.UnitFactionGroup, "player")
    local who = Plan.character(platform, members and members[core.character], context.level, faction)
    local plan = Plan.build(platform, key, who)
    return {
        title = display(Catalogue.name(platform, key)),
        subject = subject,
        page = "activities",
        target = { dungeonKey = key },
        done = plan.taken,
        total = plan.total,
        count = plan.total > 0 and L.guideQuests:format(plan.taken, plan.total) or nil,
        next = dungeonNext(plan),
        quests = plan.total,
    }
end

-- The preparation for a raid of the guild, while it is in the calendar.
function readers.raid(self, key)
    local core = self.core
    local squads, at = addon.Squads.of(core), core.platform:serverTime()
    local planned
    for _, entry in ipairs(at and squads:upcoming(at) or {}) do
        planned = planned or entry.raid == key
    end
    if not planned then
        return nil
    end
    -- Read once here; the page keeps it up to date.
    if squads:fit(core.character).state == "reading" then
        squads:advance({ core.character }, core.platform:time() or 0)
    end
    local fit = squads:fit(core.character).fit
    local gap = fit and fit.gaps[1]
    return {
        title = display(addon.DungeonCatalogue.name(core.platform, key) or ""),
        subject = Art.dungeonSubject(key),
        page = "goals",
        target = "gear",
        done = fit and fit.percent or 0,
        total = fit and 100 or 0,
        count = fit and L.goalsPercent:format(fit.percent) or nil,
        next = gap and L.goalsNext:format(
            L.goalsSlots[gap.slot] or L.equipmentSlots[gap.slot],
            display(addon.NameCatalog.itemName(core.platform, gap.id) or L.pickerUnknownItem)
        ) or nil,
    }
end

function readers.item(self, id)
    local Steps = addon.ItemSteps
    if not addon.Profile.id(id) then
        return nil
    end
    local name = addon.NameCatalog.itemName(self.core.platform, id)
    local guide = Steps.read(self.core, id)
    return {
        title = display(name or L.pickerUnknownItem),
        subject = Steps.subject(self.core, id, guide.way),
        page = "upgrades",
        target = { guide = id },
        done = guide.done,
        total = guide.total,
        finished = guide.finished,
        next = guide.next and guide.next.title,
    }
end

--- The summary of a guide: { id, kind, title, subject, page, target, done,
--- total, part (of the step under way, 0-1), step (when it is not the one
--- after those done), count, next, finished }. Nil when it is not there now.
function Guides:read(id)
    local kind, key = Guides.split(id)
    local guide = readers[kind] and readers[kind](self, key)
    if not guide then
        return nil
    end
    guide.id, guide.kind = id, kind
    guide.fraction = guide.finished and 1
        or guide.total > 0 and math.min(1, (guide.done + (guide.part or 0)) / guide.total)
        or 0
    if guide.finished then
        guide.count = L.guideFinished
        guide.next = nil
    elseif not guide.count and guide.total > 0 then
        -- Some steps may be done before the next one, as the gems of a key.
        guide.count = L.guideStep:format(guide.step or math.min(guide.total, guide.done + 1), guide.total)
    end
    return guide
end

--- The followed guides that are there now.
function Guides:cards()
    local rows = {}
    for _, id in ipairs(self:ids()) do
        rows[#rows + 1] = self:read(id)
    end
    return rows
end

--- What can be followed besides, the most useful first in each kind.
function Guides:others()
    local rows, counts = {}, {}
    local function add(id, limit)
        local kind = id and Guides.split(id)
        if not kind or (counts[kind] or 0) >= limit or self:follows(id) or counts[id] then
            return
        end
        local guide = self:read(id)
        if guide and not guide.finished then
            rows[#rows + 1] = guide
            counts[kind], counts[id] = (counts[kind] or 0) + 1, 1
        end
    end
    local at = self.core.platform:serverTime()
    for _, event in ipairs(addon.WorldEvents.active(at)) do
        add(Guides.id("holiday", event.key), 3)
    end
    for _, entry in ipairs(at and addon.Squads.of(self.core):upcoming(at) or {}) do
        add(Guides.id("raid", entry.raid), 3)
    end
    local statuses, context = addon.ReputationGuide.read(self.core)
    for _, status in ipairs(statuses or {}) do
        if status.state == "now" then
            add(Guides.id("reputation", status.faction.id), 5)
        end
    end
    local snapshot = self.core.activities:snapshot()
    for _, row in ipairs(snapshot and snapshot.dungeons or {}) do
        if row.dungeonKey then
            add(Guides.id("dungeon", row.dungeonKey), 5)
        end
    end
    if context and context.level >= accessLevel then
        for _, key in ipairs(Guides.accesses) do
            add(Guides.id("access", key), 5)
        end
    end
    local ids = {}
    for id in pairs(context and context.skills or {}) do
        ids[#ids + 1] = id
    end
    table.sort(ids)
    for _, id in ipairs(ids) do
        add(Guides.id("profession", id), 6)
    end
    return rows
end
