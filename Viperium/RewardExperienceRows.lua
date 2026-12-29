local _, addon = ...
local L, Theme = addon.L, addon.Theme
local View = addon.RewardExperienceView
local ui = View.ui
local number, questCount, questState = ui.number, ui.questCount, ui.questState

-- What the cards and the rows of the page Missioni say: the next steps, a zone
-- with its quests, and the same list as text.

-- What the quests of a zone amount to: "3 in corso · 5 da accettare".
local function zoneCounts(rows)
    local counts, parts = {}, {}
    for _, row in ipairs(rows or {}) do
        local key = (row.evidence == "suggested" or row.evidence == "catalogued") and "offer" or row.evidence
        counts[key] = (counts[key] or 0) + 1
    end
    for _, evidence in ipairs({ "active", "turnIn", "offer" }) do
        if counts[evidence] then
            local format = L.experienceZoneCount[evidence] or L.experienceZoneOffers
            parts[#parts + 1] = format:format(counts[evidence])
        end
    end
    return table.concat(parts, " · ")
end

-- The content of the cards; arrange() draws them once they have a size.
function View:refreshCards(groups, selected, quests)
    self.steps:SetShown(#quests > 0)
    local ready = 0
    for _, row in ipairs(quests) do
        ready = ready + (row.ready and 1 or 0)
    end
    self.steps.content = {
        title = L.experienceSteps,
        kind = questCount(#quests),
        info = ready > 0 and L.experienceZoneCount.turnIn:format(ready) or nil,
        subject = { file = addon.Art.picture("BannerProgression") },
        selected = not self.zoneMode and self.mode == "quests",
    }
    for index, card in ipairs(self.zones) do
        local zone = groups[index]
        card.zoneID = zone and zone.id
        card:SetShown(zone ~= nil)
        if zone then
            card.content = {
                kind = zone.low and L.experienceRange:format(zone.low, zone.high),
                title = addon.Widgets.display(zone.name),
                info = zoneCounts(addon.RewardExperience.details(self.projected, zone.id)),
                subject = { map = zone.id, icon = "quest" },
                selected = selected ~= nil and zone.id == selected.id,
            }
        end
    end
end

local function zoneEntries(self, rows, destination, zoneName)
    local entries, lines = {}, {}
    local snapshot = self.snapshot
    local byID = {}
    for _, quest in ipairs(snapshot and snapshot.quests or {}) do
        byID[quest.id] = quest
    end
    for _, row in ipairs(rows or {}) do
        local name = addon.Widgets.display(row.name)
        local evidence = row.evidence
        local state = (evidence == "suggested" or evidence == "catalogued") and L.experienceOffer
            or L.rewardQuestEvidence[evidence]
        local meta = {}
        if row.elite then
            meta[#meta + 1] = L.rewardQuestEliteOptional
        end
        local pickup
        if destination and row.start and row.start ~= destination then
            pickup = addon.NameCatalog.zoneName(self.core.platform, row.start)
        end
        if pickup then
            meta[#meta + 1] = L.rewardQuestPickupZone:format(addon.Widgets.display(pickup))
        end
        -- The published quest when there is one, else a minimal quest row.
        local quest = row.id and byID[row.id]
        if not quest and row.id then
            local offer = evidence == "suggested" or evidence == "catalogued"
            -- Who gives it and where: "Portami qui" leads there.
            local giver = offer and addon.QuestPlaces and addon.QuestPlaces.start(row.id)
            quest = {
                id = row.id,
                name = row.name,
                kind = "quest",
                ready = evidence == "turnIn",
                source = offer and "zone" or nil,
                map = giver and giver.map or row.start or destination,
                npc = giver and giver.npc,
                area = not (giver and giver.map) and zoneName or nil,
                xp = row.xp,
            }
        end
        entries[#entries + 1] = {
            name = name,
            state = state,
            evidence = evidence,
            xp = row.xp and L.experienceXP:format(number(row.xp)),
            meta = #meta > 0 and table.concat(meta, " · ") or quest and quest.npc and addon.Widgets.display(
                addon.GameNames.npc(quest.npc)
            ) or destination and "" or L.rewardZoneNoMap,
            quest = quest,
        }
        lines[#lines + 1] = ("%s · %s%s%s%s"):format(
            name,
            L.rewardQuestEvidence[evidence] or state,
            row.elite and (" · " .. L.rewardQuestEliteOptional) or "",
            row.xp and (" · " .. L.activityXP:format(number(row.xp))) or "",
            pickup and (" · " .. L.rewardQuestPickupZone:format(addon.Widgets.display(pickup))) or ""
        )
    end
    return entries, lines
end

local function questEntries(self, rows)
    local entries, lines, platform = {}, {}, self.core.platform
    for _, row in ipairs(rows) do
        local name = addon.Widgets.display(row.name)
        local state = questState(row)
        local area = row.area and addon.Widgets.display(row.area)
            or row.map and addon.NameCatalog.zoneName(platform, row.map)
        local meta = {}
        if area then
            meta[#meta + 1] = addon.Widgets.display(area)
        end
        if row.dungeon then
            meta[#meta + 1] = addon.Widgets.display(row.dungeon.name)
        elseif row.npc then
            meta[#meta + 1] = addon.Widgets.display(addon.GameNames.npc(row.npc))
        end
        if row.class and self.mode ~= "class" then
            meta[#meta + 1] = L.experienceModes.class
        end
        local benefit = row.reward and addon.ComparisonPresentation.brief(row.reward)
            or row.xp and L.experienceXP:format(number(row.xp))
        entries[#entries + 1] = {
            name = name,
            state = state == "offer" and L.experienceOffer or L.rewardQuestEvidence[state],
            evidence = state,
            xp = benefit,
            meta = table.concat(meta, " · "),
            quest = row,
        }
        lines[#lines + 1] = table.concat({ name, entries[#entries].state, benefit or "" }, " · ")
    end
    return entries, lines
end

--- The list of a zone, after the quests without a known place: the entries,
--- the same as text and, when there are none, what to say instead.
function View:zoneList(groups, zone)
    local entries, lines, message = {}, {}, nil
    local unlocated = self.projected and self.projected.unlocatedQuests
    if unlocated then
        entries, lines = zoneEntries(self, unlocated)
    end
    if zone then
        local rows = addon.RewardExperience.details(self.projected, zone.id)
        local more, moreLines = zoneEntries(self, rows, zone.id, addon.Widgets.display(zone.name))
        for index, entry in ipairs(more) do
            entries[#entries + 1], lines[#lines + 1] = entry, moreLines[index]
        end
    end
    Theme.setText(self.heading, zone and addon.Widgets.display(zone.name) or L.experienceSteps)
    if #entries == 0 then
        message = zone and L.rewardZoneNoQuests
            or #groups == 0 and L.rewardZoneUnavailable
            or L.rewardZoneChoose
    end
    return entries, lines, message
end

--- The list of the next steps, or of the class quests: as zoneList.
function View:questList(groups, snapshot)
    local entries, lines = questEntries(self, snapshot and snapshot[self.mode] or {})
    Theme.setText(self.heading, self.mode == "class" and L.experienceModes.class or L.experienceSteps)
    local message
    if #entries == 0 then
        -- Without quests to list, the zones above are the way in.
        message = #groups > 0 and L.rewardZoneChoose or snapshot and L.activityEmpty or L.activityUnavailable
    end
    return entries, lines, message
end
