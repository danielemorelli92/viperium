local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, texts = Theme.colors, L.tours
local words = texts.space
-- The chapter "Fai spazio" of the page Missioni: how full the journal is and what
-- can be left, the one that is worth the least first. One at a time, and never
-- without a question: what is abandoned does not come back as it was.
local Page = {
    -- Seconds before the question can be answered with a yes.
    pause = 0.5,
}
Page.__index = Page
addon.QuestTourSpace = Page

local HEIGHT, GAP, TOP, FOOT = 58, 8, 74, 26
local display = Widgets.display

function Page.new(view, parent)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetAllPoints()
    local self = setmetatable({ view = view, core = view.core, frame = frame, rows = {} }, Page)
    self.title = Theme.text(frame, "panel", colors.goldTitle)
    self.title:SetPoint("TOPLEFT", 0, -4)
    self.bar = Theme.progress(frame, 8, colors.gold)
    self.bar:SetPoint("TOPLEFT", 0, -30)
    self.note = Theme.text(frame, "body", colors.muted)
    self.note:SetPoint("TOPLEFT", 0, -46)
    self.note:SetPoint("RIGHT")
    self.note:SetWordWrap(false)
    local list = CreateFrame("Frame", nil, frame)
    list:SetPoint("TOPLEFT", 0, -TOP)
    list:SetPoint("BOTTOMRIGHT", 0, FOOT)
    self.foot = Theme.text(frame, "meta", colors.muted)
    self.foot:SetPoint("BOTTOMLEFT", 0, 2)
    self.foot:SetPoint("RIGHT")
    self.foot:SetWordWrap(false)
    Theme.setText(self.foot, words.protected)
    self.scroll = Widgets.scrollFrame(list)
    self.message = Theme.text(list, "body", colors.muted)
    self.message:SetPoint("TOPLEFT", 0, -8)
    self.message:SetPoint("RIGHT")
    self.message:SetWordWrap(true)
    self.confirm = addon.PageParts.confirm(frame)
    frame:HookScript("OnHide", function()
        self.confirm:Hide()
    end)
    return self
end

-- Words -------------------------------------------------------------------------

--- What can be left, nil until the quests have been looked at; `ready` is how many
--- wait to be handed in.
function Page:missions()
    local missions
    missions, self.ready = self.core.tours:space()
    return missions
end

--- "34 posti occupati su 40".
function Page:places()
    local taken, limit = self.core.tours:places()
    return words.places:format(taken, limit)
end

--- "34/40", for the name of the chapter.
function Page:badge()
    local taken, limit = self.core.tours:places()
    return taken > 0 and ("%d/%d"):format(taken, limit) or nil
end

--- What frees a place without losing anything, else the order of the list.
function Page:hint()
    local ready = self.ready or 0
    return ready == 1 and words.readyOne or ready > 1 and words.ready:format(ready) or words.about
end

--- Where it is, how much of it is done and what makes it worth little.
function Page:about(mission)
    local zone = mission.zone and addon.NameCatalog.zoneName(self.core.platform, mission.zone)
    local part = mission.part > 0
            and texts.leavePart:format(math.max(1, math.min(99, math.floor(mission.part * 100 + 0.5))))
        or texts.leaveNone
    return addon.joined(
        zone and display(zone),
        part,
        mission.share < 1 and words.reduced:format(math.floor(mission.share * 100 + 0.5)) or nil,
        mission.elite and texts.groupElite or nil,
        (mission.ahead or 0) > 0 and words.leads or nil
    )
end

function Page.worth(mission)
    return words.xp:format(addon.grouped(mission.xp or 0))
end

-- Abandoning ----------------------------------------------------------------------

--- Asks before abandoning a quest, and says what goes with it.
function Page:ask(mission)
    local platform, tours = self.core.platform, self.core.tours
    if platform:inCombat() then
        Widgets.printLine(L.why.combat)
        return
    end
    local items, lines = tours:lost(mission.id), { words.lose:format(addon.grouped(mission.xp or 0)) }
    if mission.part > 0 then
        lines[#lines + 1] = words.part:format(math.max(1, math.min(99, math.floor(mission.part * 100 + 0.5))))
    end
    if items[1] then
        lines[#lines + 1] = texts.confirmItems:format(display(table.concat(items, ", ")))
    end
    if mission.gift then
        lines[#lines + 1] = words.gift:format(display(mission.gift))
    end
    if (mission.ahead or 0) > 0 then
        local after = addon.NameCatalog.questName(platform, mission.after)
        lines[#lines + 1] = after and words.after:format(display(after)) or words.leads .. "."
    end
    lines[#lines + 1] = texts.confirmNone
    local at = platform:time() or 0
    self.confirm:ask({
        title = words.title:format(display(mission.name)),
        text = table.concat(lines, "\n"),
        back = texts.keep,
        actions = {
            {
                texts.abandon,
                "red",
                function()
                    -- The second half of a double click is not an answer.
                    if (platform:time() or 0) - at < self.pause then
                        self:ask(mission)
                        return
                    end
                    local _, message = tours:drop(mission)
                    Widgets.printLine(message)
                    self.view:refresh(true)
                end,
            },
        },
    })
end

-- Drawing ---------------------------------------------------------------------------

local function rowOf(self, index)
    local row = self.rows[index]
    if row then
        return row
    end
    row = Theme.plate(self.scroll.content)
    row:SetHeight(HEIGHT)
    row.name = Theme.text(row, "body", colors.text)
    row.name:SetPoint("TOPLEFT", 14, -11)
    row.name:SetWordWrap(false)
    row.text = Theme.text(row, "meta", colors.muted)
    row.text:SetPoint("TOPLEFT", 14, -32)
    row.text:SetWordWrap(false)
    row.drop = Theme.actionButton(row, "secondary", texts.abandon, 110, function()
        self:ask(row.mission)
    end, Theme.sizes.compactButton)
    row.drop:SetPoint("RIGHT", -12, 0)
    row.xp = Theme.text(row, "body", colors.successText)
    row.xp:SetPoint("RIGHT", row.drop, "LEFT", -16, 0)
    row.xp:SetJustifyH("RIGHT")
    self.rows[index] = row
    return row
end

function Page:draw()
    local missions = self:missions()
    local taken, limit = self.core.tours:places()
    local wide = self.frame:GetWidth() or 0
    wide = wide > 1 and wide or 800
    Theme.setText(self.title, self:places())
    local across = math.min(360, wide)
    self.bar:SetWidth(across)
    Theme.setProgress(
        self.bar,
        math.min(1, taken / limit),
        across,
        taken >= limit and colors.danger or colors.gold
    )
    self.note:SetWidth(wide)
    Theme.fitText(self.note, self:hint(), "body", wide)
    Theme.setText(self.message, missions and words.empty or L.activityReading)
    missions = missions or {}
    self.message:SetShown(#missions == 0)
    self.scroll:SetShown(#missions > 0)
    local fighting = self.core.platform:inCombat()
    local width = Widgets.layScroll(self.scroll) or 800
    for index = 1, math.max(#missions, #self.rows) do
        local mission = missions[index]
        local row = mission and rowOf(self, index) or self.rows[index]
        row:SetShown(mission ~= nil)
        if mission then
            row.mission = mission
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -(index - 1) * (HEIGHT + GAP))
            row:SetWidth(width - 2)
            Theme.setText(row.xp, Page.worth(mission))
            local room = width - row.drop:GetWidth() - math.ceil(Theme.textWidth(row.xp, 7)) - 58
            row.name:SetWidth(room)
            row.text:SetWidth(room)
            Theme.fitText(row.name, display(mission.name), "body", room)
            Theme.fitText(row.text, self:about(mission), "meta", room)
            Theme.allow(row.drop, not fighting, L.why.combat)
        end
    end
    Widgets.fitScroll(self.scroll, #missions * (HEIGHT + GAP))
end
