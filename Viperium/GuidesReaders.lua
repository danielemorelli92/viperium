local _, addon = ...
local L, Art, Guides = addon.L, addon.Art, addon.Guides
local display = addon.Widgets.display

-- How far each kind of guide is: a reader for each, which gives the summary
-- described at `Guides:read`, or nil when the guide is not there now.
local readers = {}
Guides.readers = readers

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
                title = display(addon.GameNames.profession(skill.name)),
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
-- The second value is the chapter of the page of the dungeon that has it.
local function dungeonNext(plan)
    local function named(text, entry)
        return text:format(display(entry.name)), "quests"
    end
    if plan.deliver[1] then
        return named(L.guideDeliver, plan.deliver[1])
    end
    for _, group in ipairs(plan.groups) do
        for _, step in ipairs(group.steps) do
            if step.now and step.needs then
                return step.needs[1].title, "quests"
            elseif step.now then
                local text = step.stage == "ready" and L.guideDeliver
                    or step.stage and L.guideComplete
                    or L.guideTake
                return named(text, step)
            end
        end
    end
    for _, entry in ipairs(plan.pickup) do
        if not entry.needs then
            return named(L.guideTake, entry)
        end
    end
    if plan.pickup[1] then
        return plan.pickup[1].needs[1].title, "quests"
    end
    return #plan.inside > 0 and L.guideRunQuests or L.guideRun, nil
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
    local step, chapter = dungeonNext(plan)
    return {
        title = display(Catalogue.name(platform, key)),
        subject = subject,
        page = "activities",
        target = { dungeonKey = key, chapter = chapter },
        done = plan.taken,
        total = plan.total,
        count = plan.total > 0 and L.guideQuests:format(plan.taken, plan.total) or nil,
        next = step,
        quests = plan.total,
    }
end

-- The preparation for a raid of the guild, while it is in the calendar: a part
-- of Percorso BIS, so only for who has it.
function readers.raid(self, key)
    local core = self.core
    if not addon.BisRoad.open(core) then
        return nil
    end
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
        page = "bisRoad",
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

-- A specialization of a profession, or the special quest of one without.
function readers.specialization(self, key)
    local Specializations = addon.Specializations
    local path = addon.SpecializationData.paths[key]
    if not path or not addon.WorldGear.profession(self.core, path.profession) then
        return nil
    end
    local guide = Specializations.read(self.core, key)
    -- Another way was taken: nothing of this one is to do.
    if guide.state == "closed" then
        return nil
    end
    return {
        title = guide.name,
        subject = { file = Art.specializationPicture(key, path.profession) },
        page = "rewardRecipeMaterials",
        target = { id = path.profession, specialization = key },
        done = guide.done,
        total = guide.total,
        finished = guide.finished,
        next = guide.next and guide.next.title,
    }
end
