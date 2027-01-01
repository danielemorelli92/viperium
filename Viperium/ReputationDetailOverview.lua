local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors, Detail = Theme.colors, addon.ReputationDetailView
local ui = Detail.ui
local height, joined, standingName, twoColumns = ui.height, ui.joined, ui.standingName, ui.twoColumns

-- The first chapter of a reputation: the steps and the next rewards, side by
-- side where there is room.
local rewardHeight, rewardLimit, columnGap = 40, 6, 24

-- One of the next rewards, with its standing; a click shows it among all of them.
local function rewardRow(parent, onClick)
    local row = Theme.surface(parent, onClick)
    row:SetHeight(rewardHeight)
    row.fill:SetColorTexture(0, 0, 0, 0)
    row.lip:Hide()
    row.edge:Hide()
    Theme.line(row, "BOTTOM", colors.divider)
    addon.Widgets.itemIcon(row, 28, 2, true)
    row.name = Theme.text(row, "body", colors.text)
    row.name:SetPoint("TOPLEFT", 40, -4)
    row.name:SetPoint("RIGHT", -2, 0)
    row.name:SetWordWrap(false)
    row.right = Theme.text(row, "meta", colors.muted)
    row.right:SetPoint("TOPLEFT", 40, -21)
    row.right:SetPoint("RIGHT", -2, 0)
    row.right:SetWordWrap(false)
    return row
end

-- What a step still asks for, then what it gives.
local function stepMeta(entry, status, context)
    local step, parts = entry.step, {}
    if entry.state == "locked" then
        if step.from and status.rank < step.from then
            parts[#parts + 1] = L.reputationStepFrom:format(standingName(step.from))
        end
        if step.level and context.level < step.level then
            parts[#parts + 1] = L.reputationStepLevel:format(step.level)
        end
    end
    if entry.gain then
        parts[#parts + 1] = L.reputationGainPoints:format(addon.HomeAdvice.number(entry.gain))
    end
    if step.quest or step.once or step.quests then
        parts[#parts + 1] = L.reputationOnce
    elseif entry.count and entry.count > 1 then
        parts[#parts + 1] = L.reputationTimes:format(entry.count)
    end
    return joined(parts)
end

-- The steps, each with its place; the open one that is worth doing now leads.
function Detail:drawSteps(width)
    local status, steps, chosen, done = self.status, {}, nil, 0
    local texts = L.reputationGuide[status.faction.id].steps
    for index, entry in ipairs(status.steps) do
        local now = status.step == entry
        chosen = now and index or chosen
        local quest = now and (entry.step.quest or entry.step.questID)
        local lead = quest and addon.QuestLead.read(self.core.platform, quest, nil, entry.step)
        done = done + (entry.state == "done" and 1 or 0)
        steps[index] = {
            title = texts[index],
            meta = stepMeta(entry, status, self.context),
            state = entry.state == "done" and "done" or now and "current" or "todo",
            note = entry.state == "locked" and L.reputationLater or lead and lead.state or nil,
            waiting = entry.state == "locked",
            buttons = now and self:mapped(entry.step) and {
                {
                    lead and lead.caption or L.reputationMap,
                    function()
                        self.openMap(entry.step)
                    end,
                },
            } or nil,
        }
    end
    self.stepsTitle:ClearAllPoints()
    self.stepsTitle:SetPoint("TOPLEFT")
    local totals = addon.ReputationJourney.totals(status.faction.id, status.rank, self.context)
    Theme.setText(
        self.stepsMeta,
        totals.count == 0 and ""
            or totals.points > 0 and L.reputationQuestsLeft:format(
                totals.done,
                totals.count,
                addon.HomeAdvice.number(totals.points)
            )
            or L.reputationQuestsAll
    )
    self.stepsMeta:SetWidth(math.max(1, width - Theme.textWidth(self.stepsTitle, 9) - 14))
    self.stepsMeta:SetWordWrap(false)
    return self.steps:draw(steps, width, 0, 26, chosen or #steps + 1)
end

-- The next rewards for the character, the closest standing first; without any,
-- the ones already earned.
function Detail:drawRewards(left, top, width)
    local status, context = self.status, self.context
    local sections = addon.ReputationGuide.rewardSections(status.faction, context, true)
    local rows, coming = {}, false
    for _, ahead in ipairs({ true, false }) do
        for _, section in ipairs(sections) do
            for _, row in ipairs(section.rows) do
                local earned = status.known and status.rank >= row.reward.rank
                if earned ~= ahead and section.rank and #rows < rewardLimit then
                    rows[#rows + 1] = row
                    coming = coming or ahead
                end
            end
        end
    end
    self.rewardsTitle:ClearAllPoints()
    self.rewardsTitle:SetPoint("TOPLEFT", left, -top)
    self.rewardsTitle:SetWidth(width)
    Theme.setText(self.rewardsTitle, coming and L.reputationNextRewards or L.reputationRewards)
    self.unnamed = {}
    local y = top + 24
    for index, entry in ipairs(rows) do
        local reward, row = entry.reward, self.rewardRows[index]
        if not row then
            row = rewardRow(self.overview, function(control)
                self:show("rewards")
                self.rewards:choose(control.reward)
            end)
            self.rewardRows[index] = row
        end
        row.reward = reward
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", left, -y)
        row:SetWidth(width)
        row:Show()
        y = y + rewardHeight
        addon.Widgets.setItem(row, entry.item)
        self.rewards:setName(row.name, entry.item)
        if not addon.NameCatalog.itemName(self.core.platform, entry.item) then
            self.unnamed[#self.unnamed + 1] = entry.item
        end
        local parts = { addon.ReputationRewards.missing(entry, context) }
        parts[#parts + 1] = standingName(reward.rank)
        Theme.setText(row.right, table.concat(parts, " · "))
        local earned = status.known and status.rank >= reward.rank
        row.right:SetTextColor(unpack(earned and colors.successText or colors.muted))
        addon.breathe()
    end
    for index = #rows + 1, #self.rewardRows do
        self.rewardRows[index]:Hide()
    end
    self.allRewards:ClearAllPoints()
    self.allRewards:SetPoint("TOPLEFT", left, -y - 8)
    Theme.setLink(self.allRewards, L.reputationAllRewards:format(#status.faction.rewards))
    local vendor = status.faction.vendor
    y = y + 34
    self.vendor:ClearAllPoints()
    self.vendor:SetPoint("TOPLEFT", left, -y)
    self.vendor:SetWidth(width)
    Theme.setText(self.vendor, L.reputationVendor:format(addon.GameNames.npc(vendor.npc)))
    y = y + height(self.vendor, 14) + 8
    self.vendorMap:SetShown(self:mapped(vendor) ~= nil)
    if self.vendorMap:IsShown() then
        self.vendorMap:ClearAllPoints()
        self.vendorMap:SetPoint("TOPLEFT", left, -y)
        y = y + 36
    end
    return y
end

function Detail:drawOverview(width)
    local across = width >= twoColumns
    local main = across and math.floor((width - columnGap) * 0.6) or width
    self.overview:SetWidth(width)
    local bottom = self:drawSteps(main)
    local left, top = across and main + columnGap or 0, across and 0 or bottom + 18
    bottom = math.max(bottom, self:drawRewards(left, top, across and width - left or width))
    self.overview:SetHeight(bottom)
    return bottom
end
