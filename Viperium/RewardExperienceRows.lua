local _, addon = ...
local L, Theme = addon.L, addon.Theme
local View = addon.RewardExperienceView
local ui = View.ui
local number, questState = ui.number, ui.questState

-- What the rows of all the quests say on the page Missioni, and the same list as
-- text.

local function questEntries(self, rows)
    local entries, lines, platform = {}, {}, self.core.platform
    local poor = {}
    for _, mission in ipairs(self.core.tours:leaves()) do
        poor[mission.id] = true
    end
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
        if row.class then
            meta[#meta + 1] = L.experienceClass
        end
        if poor[row.id] then
            meta[#meta + 1] = Theme.colored(L.tours.leaveOne, Theme.colors.dangerText)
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

View.ui.questEntries = questEntries

--- The list of all the quests: the entries, the same as text and, when there are
--- none, what to say instead.
function View:questList(snapshot)
    local entries, lines = questEntries(self, snapshot and snapshot.quests or {})
    local message
    if #entries == 0 then
        message = snapshot and L.activityEmpty or L.activityUnavailable
    end
    return entries, lines, message
end
