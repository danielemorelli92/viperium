local _, addon = ...
local L, Theme, Widgets, Parts = addon.L, addon.Theme, addon.Widgets, addon.PageParts
local colors, Detail = Theme.colors, addon.ReputationDetailView
local ui = Detail.ui
local height, joined, standingName, twoColumns = ui.height, ui.joined, ui.standingName, ui.twoColumns

-- "Come salire", the first chapter of a reputation: one road from a standing to
-- the next. The stage of now is open, with the thing to do and what gives
-- points; the others are one line. Beside it what the next standing opens and
-- who to talk to. The facts are in ReputationGuide and ReputationJourney.
local rewardHeight, rewardLimit = 44, 3
local sourceHeight, stagePad, columnGap = 32, 14, 24

local sourceIcons = {
    kill = "INV_Sword_04",
    item = "INV_Misc_Bag_08",
    boss = "INV_Misc_Head_Dragon_01",
    quest = "INV_Misc_Book_08",
    pvp = "INV_BannerPVP_01",
}

local function iconFile(name)
    return "Interface\\Icons\\" .. name
end

local function press(control)
    if control.action then
        control.action()
    end
end

-- Widgets --------------------------------------------------------------------

-- The stages behind, in one line.
local function newPast(parent)
    local line = CreateFrame("Frame", nil, parent)
    line:SetHeight(34)
    line.sign = Theme.icon(line, "check", 14, colors.successText)
    line.sign:SetPoint("LEFT", 6, -1)
    line.title = Theme.text(line, "body", colors.muted)
    line.title:SetPoint("LEFT", 28, -1)
    line.note = Theme.text(line, "meta", colors.successText)
    line.note:SetPoint("RIGHT", -4, -1)
    line.note:SetText(L.reputationStageDone)
    return line
end

local function newStage(parent)
    local card = Theme.plate(parent)
    Theme.setOutline(card.edges, colors.gold)
    card.title = Theme.text(card, "panel", colors.goldTitle)
    card.title:SetPoint("TOPLEFT", stagePad, -12)
    card.title:SetWordWrap(false)
    card.now = Theme.text(card, "meta", colors.goldTitle)
    card.now:SetPoint("TOPRIGHT", -stagePad, -14)
    card.now:SetText(L.reputationStageNow)
    return card
end

-- What to do now, with the gold button of the page.
local function newLead(parent)
    local lead = CreateFrame("Frame", nil, parent)
    lead.text = Theme.text(lead, "body", colors.text)
    lead.text:SetPoint("TOPLEFT")
    lead.text:SetWordWrap(true)
    lead.text:SetSpacing(2)
    lead.meta = Theme.text(lead, "meta", colors.secondary)
    lead.meta:SetWordWrap(true)
    lead.button = Theme.actionButton(lead, "primary", "", 100, press, 30)
    return lead
end

-- One way to earn points: what it gives, how many are left and, opened, how.
local function newSource(parent)
    local row = Theme.surface(parent, press)
    row:SetHeight(sourceHeight)
    Theme.roundSurface(row)
    row.fill:SetColorTexture(0.039, 0.059, 0.051, 0.45)
    row.tile = addon.Art.iconTile(row, 22)
    row.tile:SetPoint("LEFT", 6, 0)
    row.name = Theme.text(row, "body", colors.text)
    row.name:SetPoint("LEFT", 38, 0)
    row.name:SetWordWrap(false)
    row.arrow = Theme.icon(row, "right", 12)
    row.arrow:SetPoint("RIGHT", -8, 0)
    row.left = Theme.text(row, "meta", colors.secondary)
    row.left:SetPoint("RIGHT", -28, 0)
    row.left:SetWordWrap(false)
    row.gain = Theme.text(row, "meta", colors.successText)
    row.gain:SetWordWrap(false)
    return row
end

local function newTip(parent)
    local tip = CreateFrame("Frame", nil, parent)
    tip.dot = Theme.disc(tip, 6, colors.gold, "ARTWORK")
    tip.dot:SetPoint("TOPLEFT", 4, -6)
    tip.title = Theme.text(tip, "body", colors.text)
    tip.title:SetPoint("TOPLEFT", 20, 0)
    tip.title:SetWordWrap(true)
    tip.text = Theme.text(tip, "meta", colors.secondary)
    tip.text:SetWordWrap(true)
    return tip
end

-- A reward or a person: a name and a line under it, over a rule.
local function newRow(parent)
    local row = Theme.surface(parent, press)
    row:SetHeight(rewardHeight)
    row.fill:SetColorTexture(0, 0, 0, 0)
    row.lip:Hide()
    row.edge:Hide()
    Theme.line(row, "BOTTOM", colors.divider)
    row.name = Theme.text(row, "body", colors.text)
    row.name:SetWordWrap(false)
    row.meta = Theme.text(row, "meta", colors.muted)
    row.meta:SetWordWrap(false)
    return row
end

local function newReward(parent)
    local row = newRow(parent)
    Widgets.itemIcon(row, 30, 2, true)
    row.name:SetPoint("TOPLEFT", 42, -5)
    row.name:SetPoint("RIGHT", -2, 0)
    row.meta:SetPoint("TOPLEFT", 42, -24)
    row.meta:SetPoint("RIGHT", -2, 0)
    return row
end

local function newPerson(parent)
    local row = newRow(parent)
    row.sign = Theme.icon(row, "search", 14, colors.gold)
    row.sign:SetPoint("RIGHT", -6, 0)
    row.name:SetPoint("TOPLEFT", 2, -5)
    row.name:SetPoint("RIGHT", -28, 0)
    row.meta:SetPoint("TOPLEFT", 2, -24)
    row.meta:SetPoint("RIGHT", -28, 0)
    Theme.hint(row, function(control)
        return control.source and L.reputationMap, {}
    end)
    return row
end

local function heading(blocks, text)
    blocks.y = blocks.y + 6
    local title = blocks:block("heading", function(parent)
        return Parts.heading(parent, "")
    end)
    title:SetWidth(blocks.width)
    Theme.setText(title.label, text)
    blocks.y = blocks.y + 28
end

-- The stages -----------------------------------------------------------------

-- "Ancora 30 volte", and the items they take; nil when nothing is counted.
local function remaining(source, status, phase)
    local count, items = addon.ReputationJourney.completions(source, status, phase)
    if not count or count < 1 then
        return nil
    end
    local number = addon.HomeAdvice.number
    return count == 1 and L.reputationTimesShortOne or L.reputationTimesShort:format(number(count)),
        items and source.unit and L.reputationSourceItems:format(
            number(items),
            addon.GameNames.item(source.unit)
        ) or nil
end

-- What a source asks for before it gives points, and until when it gives them.
local function sourceMeta(source, status, context, items)
    local parts = { items }
    if source.from and source.from > status.rank then
        parts[#parts + 1] = L.reputationSourceFrom:format(standingName(source.from))
    end
    if source.level and source.level > context.level then
        parts[#parts + 1] = L.reputationSourceLevel:format(source.level)
    end
    if source.upTo and source.upTo < 8 then
        parts[#parts + 1] = L.reputationSourceUpTo:format(standingName(source.upTo))
    end
    return joined(parts)
end

function Detail:toggle(kind, key)
    self.opened[kind] = self.opened[kind] ~= key and key or nil
    self:drawChapter()
end

local function drawRow(blocks, icon, name, gain, left, arrow, action)
    local row = blocks:block("source", newSource)
    row.action = action
    row:SetWidth(blocks.width)
    addon.Art.setIconTile(row.tile, iconFile(icon))
    Theme.setIcon(row.arrow, arrow)
    Theme.setText(row.left, left or "")
    Theme.setText(row.gain, gain or "")
    local taken = left and math.ceil(Theme.textWidth(row.left, 6)) + 16 or 0
    row.gain:ClearAllPoints()
    row.gain:SetPoint("RIGHT", -(28 + math.max(taken, blocks.width >= 420 and 110 or 0)), 0)
    local room = blocks.width - 38 - 28 - math.max(taken, blocks.width >= 420 and 110 or 0)
    room = room - (gain and math.ceil(Theme.textWidth(row.gain, 6)) + 10 or 0)
    Theme.fitText(row.name, name, "body", math.max(1, room))
    blocks.y = blocks.y + sourceHeight + 4
    return row
end

function Detail:drawSource(blocks, index, row)
    local status, context = self.status, self.context
    local journey, id = addon.ReputationJourney, status.faction.id
    local source, text = journey.get(id).sources[index], L.reputationJourney[id].sources[index]
    if journey.sourceState(source, status.rank, context) == "done" then
        return
    end
    local left, items = remaining(source, status, row.phase)
    local key = row.index .. ":" .. index
    local open = self.opened.source == key
    drawRow(
        blocks,
        sourceIcons[source.kind],
        text[1],
        source.gain and L.reputationSourceGain:format(addon.HomeAdvice.number(source.gain)),
        left,
        open and "down" or "right",
        function()
            self:toggle("source", key)
        end
    )
    if not open then
        return
    end
    local x, width = blocks.x, blocks.width
    blocks.x, blocks.width, blocks.y = x + 38, width - 46, blocks.y + 4
    blocks:text(text[2])
    local meta = sourceMeta(source, status, context, items)
    if meta then
        blocks.y = blocks.y - 5
        blocks:text(meta, true)
    end
    if self:mapped(source) then
        local link = blocks:block("link", function(parent)
            return Theme.link(parent, L.reputationMap .. " ›", press)
        end)
        link.action = function()
            self.openMap(source)
        end
        blocks.y = blocks.y + 30
    end
    blocks.x, blocks.width = x, width
end

-- What gives points in a stage.
function Detail:drawSources(blocks, row, now)
    local status = self.status
    if now then
        local totals = addon.ReputationJourney.totals(status.faction.id, status.rank, self.context)
        if totals.solo > 0 then
            drawRow(
                blocks,
                sourceIcons.quest,
                L.reputationQuestsNow,
                totals.soloPoints > 0
                    and L.reputationSourceGain:format(addon.HomeAdvice.number(totals.soloPoints)),
                tostring(totals.solo),
                "right",
                function()
                    self:show("quests")
                end
            )
        end
    end
    for _, index in ipairs(row.phase.use) do
        self:drawSource(blocks, index, row)
    end
end

-- The step to do now, with its state in the journal and its place.
function Detail:drawLead(blocks)
    local status = self.status
    local entry = status.step
    if not entry then
        return
    end
    local step = entry.step
    local quest = step.quest or step.questID
    local read = quest and addon.QuestLead.read(self.core.platform, quest, nil, step)
    local lead = blocks:block("lead", newLead)
    local width = blocks.width
    lead:SetWidth(width)
    local mapped = self:mapped(step)
    lead.button:SetShown(mapped ~= nil)
    local side = 0
    if mapped then
        lead.button.action = function()
            self.openMap(step)
        end
        Theme.setText(lead.button.label, read and read.caption or L.reputationMap)
        lead.button:SetWidth(math.ceil(Theme.textWidth(lead.button.label, 7)) + 28)
        side = width >= 420 and lead.button:GetWidth() + 16 or 0
    end
    lead.text:SetWidth(width - side)
    Theme.setText(lead.text, L.reputationGuide[status.faction.id].steps[entry.index])
    local bottom = height(lead.text, 16)
    local once = (step.quest or step.once) and L.reputationOnce or nil
    local meta = joined({ read and read.state or once, read and read.state and once or nil })
    lead.meta:SetShown(meta ~= nil)
    if meta then
        Theme.setText(lead.meta, meta)
        lead.meta:ClearAllPoints()
        lead.meta:SetPoint("TOPLEFT", 0, -bottom - 4)
        lead.meta:SetWidth(width - side)
        bottom = bottom + 4 + height(lead.meta, 12)
    end
    lead.button:ClearAllPoints()
    if side > 0 then
        lead.button:SetPoint("TOPRIGHT")
        bottom = math.max(bottom, 30)
    elseif mapped then
        lead.button:SetPoint("TOPLEFT", 0, -bottom - 8)
        bottom = bottom + 38
    end
    lead:SetHeight(bottom)
    blocks.y = blocks.y + bottom + 10
end

local function range(from, to)
    return L.reputationPhaseRange:format(standingName(from), standingName(to))
end

function Detail:drawNow(blocks, row, text)
    local card = blocks:block("stage", newStage)
    card:SetWidth(blocks.width)
    Theme.setText(card.title, range(math.max(row.phase.from, self.status.rank), row.phase.to))
    local inner = card.blocks or addon.GuideBlocks.new(self.core, card)
    card.blocks = inner
    inner:begin(blocks.width - 2 * stagePad, stagePad)
    inner.y = 38
    self:drawLead(inner)
    inner:text(text[2], true)
    self:drawSources(inner, row, true)
    inner:finish()
    blocks.y = blocks.y + card:GetHeight() + 8
end

-- The stages behind in one line, without those the character never had to do.
function Detail:drawPast(blocks, rows)
    local initial = self.status.faction.initial
    local start, from, to = initial and initial.rank or 4, nil, nil
    for _, row in ipairs(rows) do
        if row.state == "done" and row.phase.to > start then
            from = from or math.max(row.phase.from, start)
            to = row.phase.to
        end
    end
    if from then
        local line = blocks:block("past", newPast)
        line:SetWidth(blocks.width)
        Theme.setText(line.title, range(from, to))
        blocks.y = blocks.y + 38
    end
end

function Detail:drawStages(blocks)
    local id = self.status.faction.id
    local rows, texts = addon.ReputationJourney.phases(self.status), L.reputationJourney[id].phases
    self:drawPast(blocks, rows)
    for _, row in ipairs(rows) do
        local text = texts[row.index]
        if row.state == "now" then
            self:drawNow(blocks, row, text)
        elseif row.state == "ahead" then
            local open = self.opened.stage == row.index
            blocks:fold(range(row.phase.from, row.phase.to), text[1], open, function()
                self:toggle("stage", row.index)
            end)
            if open then
                blocks:text(text[2])
                self:drawSources(blocks, row)
            end
        end
        addon.breathe()
    end
end

function Detail:drawTips(blocks)
    heading(blocks, L.reputationTips)
    for _, entry in ipairs(L.reputationJourney[self.status.faction.id].tips) do
        local tip = blocks:block("tip", newTip)
        tip:SetWidth(blocks.width)
        tip.title:SetWidth(blocks.width - 20)
        tip.text:SetWidth(blocks.width - 20)
        Theme.setText(tip.title, entry[1])
        Theme.setText(tip.text, entry[2])
        local bottom = height(tip.title, 14)
        tip.text:ClearAllPoints()
        tip.text:SetPoint("TOPLEFT", 20, -bottom - 3)
        bottom = bottom + 3 + height(tip.text, 12)
        tip:SetHeight(bottom)
        blocks.y = blocks.y + bottom + 9
    end
    blocks:text(L.reputationBase, true)
end

-- Beside the road ------------------------------------------------------------

-- What the next standing with something for the character opens.
function Detail:drawRewards(blocks)
    local status, context = self.status, self.context
    local target, faction = status.target, status.faction
    heading(blocks, target and L.reputationOpens:format(standingName(target)) or L.reputationRewards)
    self.unnamed = {}
    if not target then
        blocks:text(L.reputationNoRewards, true)
    end
    for index, reward in ipairs(status.rewards) do
        if index > rewardLimit then
            break
        end
        local item, level = addon.ReputationGuide.version(reward, context.level)
        local row = blocks:block("reward", newReward)
        row.action = function()
            self:show("rewards")
            self.rewards:choose(reward)
        end
        row:SetWidth(blocks.width)
        Widgets.setItem(row, item)
        self.rewards:setName(row.name, item)
        if not addon.NameCatalog.itemName(self.core.platform, item) then
            self.unnamed[#self.unnamed + 1] = item
        end
        local entry = { reward = reward, item = item, level = level }
        Theme.setText(
            row.meta,
            joined({ self.rewards:kind(entry), addon.ReputationRewards.missing(entry, context) }) or ""
        )
        blocks.y = blocks.y + rewardHeight
        addon.breathe()
    end
    local link = blocks:block("all", function(parent)
        return Theme.link(parent, "", press)
    end)
    link.action = function()
        self:show("rewards")
    end
    link:SetPoint("TOPLEFT", blocks.x, -blocks.y - 4)
    Theme.setLink(link, L.reputationAllRewards:format(#faction.rewards))
    blocks.y = blocks.y + 36
end

function Detail:drawPeople(blocks)
    local id = self.status.faction.id
    local roles = L.reputationJourney[id].people
    heading(blocks, L.reputationPeople)
    for index, person in ipairs(addon.ReputationJourney.get(id).people) do
        local row = blocks:block("person", newPerson)
        row.source = self:mapped(person)
        row.sign:SetShown(row.source ~= nil)
        row.action = function()
            self.openMap(person)
        end
        row:SetWidth(blocks.width)
        Theme.fitText(row.name, addon.GameNames.npc(person.npc), "body", blocks.width - 30)
        Theme.fitText(row.meta, joined({ roles[index], self:zone(person) }) or "", "meta", blocks.width - 30)
        blocks.y = blocks.y + rewardHeight
    end
end

function Detail:drawRoad(width)
    local blocks = self.road
    blocks:begin(width, 0)
    blocks.y = 0
    local function main()
        self:drawStages(blocks)
        self:drawTips(blocks)
    end
    local function side()
        self:drawRewards(blocks)
        self:drawPeople(blocks)
    end
    if width >= twoColumns then
        blocks:split(0.6, columnGap, main, side)
    else
        main()
        side()
    end
    blocks:finish()
    return blocks.parent:GetHeight()
end
