local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors = Theme.colors
local Rewards = {}
Rewards.__index = Rewards
addon.ReputationRewards = Rewards

-- The rewards of one reputation: the list by reaction, for the character or
-- for everyone, and the chosen reward as the client describes it.
local filterHeight, sectionHeight, rowHeight = 28, 26, 42
local sideBySide = 480

--- What the character still lacks to use a reward, or nil.
function Rewards.missing(row, context)
    local reward = row.reward
    if reward.skill and (context.skills[reward.skill] or 0) < (reward.need or 1) then
        return L.reputationNeedSkill:format(L.reputationSkills[reward.skill], reward.need or 1)
    elseif row.level and context.level < row.level then
        return L.reputationNeedLevel:format(row.level)
    end
    return nil
end

local function listRow(parent, onClick)
    local row = Theme.surface(parent, onClick)
    row:SetHeight(rowHeight)
    row.lip:Hide()
    Theme.divider(row)
    Widgets.itemIcon(row, 28, 6, true)
    row.name = Theme.text(row, "body", colors.text)
    row.name:SetPoint("TOPLEFT", 42, -5)
    row.name:SetPoint("RIGHT", -6, 0)
    row.name:SetWordWrap(false)
    row.meta = Theme.text(row, "meta", colors.muted)
    row.meta:SetPoint("TOPLEFT", 42, -23)
    row.meta:SetPoint("RIGHT", -6, 0)
    row.meta:SetWordWrap(false)
    return row
end

function Rewards.new(core, parent, top, openMap)
    local pane = CreateFrame("Frame", nil, parent)
    pane:SetPoint("TOPLEFT", 0, -top)
    pane:SetPoint("BOTTOMRIGHT")
    pane:Hide()
    local self = setmetatable({
        core = core,
        pane = pane,
        mine = true,
        rows = {},
        strips = {},
        versions = {},
        requested = {},
    }, Rewards)
    self.audience = Theme.segmented(pane, {
        { "mine", L.reputationMine },
        { "all", L.reputationEveryone },
    }, function(key)
        self.mine = key == "mine"
        self.audience.select(key)
        self.scroll:SetVerticalScroll(0)
        self:redraw()
    end, filterHeight)
    self.audience:SetPoint("TOPLEFT")
    self.audience.select("mine")
    self.count = Theme.text(pane, "meta", colors.muted)
    self.count:SetPoint("LEFT", self.audience, "RIGHT", 10, 0)
    self.count:SetWordWrap(false)

    local function scrollFrame(owner)
        local scroll = CreateFrame("ScrollFrame", nil, owner, "UIPanelScrollFrameTemplate")
        local content = CreateFrame("Frame", nil, scroll)
        content:SetSize(1, 1)
        scroll:SetScrollChild(content)
        Theme.styleScrollBar(scroll)
        return scroll, content
    end
    self.scroll, self.content = scrollFrame(pane)
    self.empty = Theme.text(self.content, "body", colors.muted)
    self.empty:SetPoint("TOPLEFT", 0, -8)
    self.empty:SetWordWrap(true)
    self.empty:SetText(L.reputationNothingMine)

    local card = Theme.plate(pane)
    self.card = card
    self.back = Theme.backLink(card, L.reputationBack, function()
        self.open = false
        self:redraw()
    end)
    self.back:SetPoint("TOPLEFT", 10, -6)
    self.cardScroll, self.cardBody = scrollFrame(card)
    local body = self.cardBody
    self.title = CreateFrame("Button", nil, body)
    self.title:SetHeight(40)
    self.title:SetPoint("TOPLEFT")
    Widgets.itemIcon(self.title, 36, 0, true)
    self.name = Theme.text(self.title, "body", colors.text)
    self.name:SetPoint("LEFT", 46, 0)
    self.name:SetPoint("RIGHT")
    self.name:SetWordWrap(true)
    self.state = Theme.text(body, "meta", colors.successText)
    self.need = Theme.text(body, "meta", colors.muted)
    self.versionsLabel = Theme.text(body, "label", colors.muted)
    self.versionsLabel:SetText(L.reputationVersions)
    self.vendor = Theme.text(body, "meta", colors.secondary)
    self.price = Theme.text(body, "meta", colors.goldBright)
    self.map = Theme.actionButton(body, "secondary", L.reputationMap, 150, function()
        openMap(self.source)
    end, 28)
    self.line = Theme.rectangle(body, colors.divider)
    self.line:SetHeight(1)
    self.facts = Theme.text(body, "meta", colors.text)
    for _, text in ipairs({ self.state, self.need, self.vendor, self.price, self.facts }) do
        text:SetWordWrap(true)
    end
    return self
end

--- Forgets the chosen reward, for another reputation.
function Rewards:reset()
    self.chosen, self.version, self.open = nil, nil, false
    self.scroll:SetVerticalScroll(0)
end

function Rewards:itemName(id)
    local platform = self.core.platform
    local name = addon.NameCatalog.itemName(platform, id)
    if not name and not self.requested[id] then
        self.requested[id] = true
        local items = platform.api.C_Item
        platform:read(items and items.RequestLoadItemDataByID, id)
    end
    return name
end

function Rewards:setName(region, id)
    local name = self:itemName(id)
    Theme.setText(region, name and Widgets.display(name) or L.reputationItemLoading)
    region:SetTextColor(unpack(name and Theme.qualityColor(Theme.itemQuality(id)) or colors.muted))
end

-- "Vita · Pelle" as the client classifies the item.
function Rewards:kind(row)
    local reward = row.reward
    if reward.skill then
        return L.reputationRecipe
    end
    local facts = addon.DungeonCatalogue.itemFacts(self.core.platform, row.item)
    local slot = facts and facts.invType and addon.DungeonLootModel.slot(facts)
    if not slot or slot == "other" then
        return nil
    end
    local parts = { L.dungeonLootSlots[slot] }
    -- The armor or weapon type; "Miscellaneous" says nothing.
    if facts.subtype and (facts.class == 2 or facts.class == 4 and (facts.subclass or 0) > 0) then
        parts[2] = slot ~= "back" and Widgets.display(facts.subtype) or nil
    end
    return table.concat(parts, " · ")
end

function Rewards:choose(reward)
    self.chosen, self.version, self.open = reward, nil, true
    self.cardScroll:SetVerticalScroll(0)
    self:redraw()
end

function Rewards:drawList(sections, width)
    local status, context = self.status, self.context
    local y, used = 0, 0
    for index, section in ipairs(sections) do
        local strip = self.strips[index]
        if not strip then
            strip = Theme.section(self.content, "")
            self.strips[index] = strip
        end
        strip:ClearAllPoints()
        strip:SetPoint("TOPLEFT", 0, -y)
        strip:SetWidth(width)
        strip:Show()
        local rank = section.rank
        local earned = rank and status.known and status.rank >= rank
        Theme.setText(strip.label, (rank and addon.HomeAdvice.standingName(rank) or L.reputationConsumables))
        Theme.setText(strip.meta, earned and L.reputationReached or "")
        strip.meta:SetTextColor(unpack(colors.successText))
        y = y + sectionHeight
        for _, entry in ipairs(section.rows) do
            used = used + 1
            local row = self.rows[used]
            if not row then
                row = listRow(self.content, function(control)
                    self:choose(control.reward)
                end)
                self.rows[used] = row
            end
            row.reward = entry.reward
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -y)
            row:SetWidth(width)
            row:Show()
            y = y + rowHeight
            Widgets.setItem(row, entry.item)
            self:setName(row.name, entry.item)
            row.itemIcon:SetAlpha(entry.use == "no" and 0.5 or 1)
            local parts = { rank and self:kind(entry) or addon.HomeAdvice.standingName(entry.reward.rank) }
            parts[#parts + 1] = Rewards.missing(entry, context)
            Theme.setText(row.meta, table.concat(parts, " · "))
            local chosen = self.wide and entry.reward == self.chosen
            row.fill:SetColorTexture(unpack(chosen and colors.selected or { 0, 0, 0, 0 }))
        end
    end
    for index = #sections + 1, #self.strips do
        self.strips[index]:Hide()
    end
    for index = used + 1, #self.rows do
        self.rows[index]:Hide()
    end
    self.empty:SetShown(used == 0)
    self.empty:SetWidth(width)
    self.content:SetSize(width, math.max(1, y, used == 0 and 60 or 0))
end

local function hex(color)
    local function part(value)
        return math.floor(math.max(0, math.min(1, tonumber(value) or 1)) * 255 + 0.5)
    end
    return ("|cff%02x%02x%02x"):format(part(color.r), part(color.g), part(color.b))
end

-- What the vendor asks or the quest that gives it, or nil without a source.
function Rewards:priceText(faction, reward, item)
    local prices = self.core.prices
    local copper, seen = addon.ReputationPrices.money(prices, item)
    local token, count = addon.ReputationPrices.token(faction, reward)
    local quest = addon.ReputationPrices.quest(item)
    if quest then
        return L.reputationPriceQuest:format(Widgets.display(addon.GameNames.quest(quest.id, quest.name)))
    elseif token and not seen then
        local name = type(token) == "string" and token or self:itemName(token)
        return name and L.reputationPriceToken:format(count, Widgets.display(name)) or nil
    elseif copper and prices then
        local text = prices:money(copper)
        text = reward.minor and L.reputationPriceEach:format(text) or text
        return (seen and L.reputationPriceSeen or L.reputationPrice):format(text)
    end
end

-- The client's tooltip as text, without the name already shown above.
function Rewards:describe(item)
    local lines = addon.ReputationGuide.tooltip(self.core.platform, item) or {}
    local result = {}
    for index = 2, #lines do
        local line = lines[index]
        local text = line.right and line.left .. "   " .. line.right or line.left
        result[#result + 1] = line.color and hex(line.color) .. text .. "|r" or text
    end
    return table.concat(result, "\n")
end

function Rewards:drawVersions(reward, item, width, y)
    local versions = reward.versions or {}
    self.versionsLabel:SetShown(#versions > 0)
    if #versions > 0 then
        self.versionsLabel:ClearAllPoints()
        self.versionsLabel:SetPoint("TOPLEFT", 0, -y)
        y = y + 18
    end
    local x = 0
    for index = 1, #versions do
        local version = versions[#versions + 1 - index]
        local chip = self.versions[index]
        if not chip then
            chip = Theme.filterChip(self.cardBody, "", 38, function(control)
                self.version = control.item
                self:redraw()
            end, 24)
            self.versions[index] = chip
        end
        if x + 38 > width and x > 0 then
            x, y = 0, y + 28
        end
        chip.item = version[2]
        chip:SetText(tostring(version[1]))
        chip:ClearAllPoints()
        chip:SetPoint("TOPLEFT", x, -y)
        chip:Show()
        Theme.selectFilterChip(chip, version[2] == item)
        x = x + 42
    end
    for index = #versions + 1, #self.versions do
        self.versions[index]:Hide()
    end
    return #versions > 0 and y + 32 or y
end

function Rewards:drawCard(entry, width)
    local reward, status, context = entry.reward, self.status, self.context
    local faction, advice = status.faction, addon.HomeAdvice
    local item = self.version or entry.item
    local shown = { reward = reward, level = entry.level }
    for _, version in ipairs(reward.versions or {}) do
        shown.level = version[2] == item and version[1] or shown.level
    end
    local y = 0
    local function place(text, value, color)
        text:SetShown(value ~= nil)
        if value then
            text:ClearAllPoints()
            text:SetPoint("TOPLEFT", 0, -y)
            text:SetWidth(width)
            Theme.setText(text, value)
            if color then
                text:SetTextColor(unpack(color))
            end
            y = y + (text:GetStringHeight() or 12) + 6
        end
    end
    self.title:SetWidth(width)
    Widgets.setItem(self.title, item)
    self:setName(self.name, item)
    y = 48
    local floor = addon.ReputationGuide.floors[reward.rank]
    local earned = status.known and status.rank >= reward.rank
    local standing = advice.standingName(reward.rank)
    place(
        self.state,
        earned and standing .. " · " .. L.reputationReached
            or L.reputationMissing:format(advice.number(math.max(0, floor - status.standing)), standing),
        earned and colors.successText or colors.goldBright
    )
    local other = entry.use == "no"
            and (reward.skill and L.reputationOtherSkill:format(
                L.reputationNeedSkill:format(L.reputationSkills[reward.skill], reward.need or 1)
            ) or L.reputationOtherClass)
        or nil
    -- Of the version on show, which may be for a higher level than the usual one.
    local lacking = Rewards.missing(shown, context)
    local usable = entry.use ~= "no" and not lacking and L.reputationUsable or nil
    place(
        self.need,
        other or lacking and L.reputationOtherSkill:format(lacking) or usable,
        usable and colors.successText or colors.muted
    )
    y = self:drawVersions(reward, item, width, y + 4)
    local npc = reward.npc or faction.vendor.npc
    place(self.vendor, L.reputationVendor:format(addon.GameNames.npc(npc)))
    place(self.price, self:priceText(faction, reward, item))
    -- Only the faction's own vendor has a published position: the others are
    -- where somebody of the guild bought from them.
    self.source = npc == faction.vendor.npc and faction.vendor or nil
    if not (self.source and self.source.map) then
        local field = self.core.fieldData
        local seen = field and field:seen("P", item)
        local seller = seen and field:npc(seen.npc)
        self.source = seller
                and seller.x
                and { npc = seller.name, map = seller.map, x = seller.x, y = seller.y }
            or self.source
    end
    local world = addon.WorldMap
    local mapped = self.source and self.source.map and world and world.available(self.core.platform)
    self.map:SetShown(mapped == true)
    if mapped then
        self.map:ClearAllPoints()
        self.map:SetPoint("TOPLEFT", 0, -y)
        self.map:SetWidth(math.min(width, 170))
        y = y + 36
    end
    local facts = self:describe(item)
    self.line:SetShown(facts ~= "")
    if facts ~= "" then
        self.line:ClearAllPoints()
        self.line:SetPoint("TOPLEFT", 0, -y)
        self.line:SetWidth(width)
        y = y + 8
    end
    place(self.facts, facts ~= "" and facts or nil)
    self.cardBody:SetSize(width, math.max(1, y))
end

function Rewards:draw(status, context)
    self.status, self.context = status, context
    self:redraw()
end

function Rewards:redraw()
    local status, context = self.status, self.context
    if not status then
        return
    end
    local guide = addon.ReputationGuide
    local width = math.floor(self.pane:GetWidth() or 0)
    self.wide = width >= sideBySide
    local sections, total = guide.rewardSections(status.faction, context, self.mine)
    local rewards = #status.faction.rewards
    Theme.setText(
        self.count,
        self.mine and L.reputationMineCount:format(total, rewards)
            or rewards == 1 and L.reputationAllCountOne
            or L.reputationAllCount:format(rewards)
    )
    local chosen
    for _, section in ipairs(sections) do
        for _, entry in ipairs(section.rows) do
            chosen = entry.reward == self.chosen and entry or chosen
        end
    end
    -- Beside the list something is always shown: the next reward to earn.
    if not chosen then
        self.version, self.open = nil, false
        for _, section in ipairs(sections) do
            for _, entry in ipairs(section.rows) do
                local ahead = not status.known or entry.reward.rank > status.rank
                if section.rank and (not chosen or ahead and chosen.reward.rank <= status.rank) then
                    chosen = entry
                end
            end
        end
        chosen = chosen or sections[1] and sections[1].rows[1]
        self.chosen = chosen and chosen.reward
    end
    local card = chosen ~= nil and (self.wide or self.open)
    local list = self.wide or not card
    self.audience:SetShown(list)
    self.count:SetShown(list and self.wide)
    self.scroll:SetShown(list)
    self.card:SetShown(card)
    local top = -(filterHeight + 8)
    local listWidth = self.wide and card and math.floor(width * 0.54) or width
    if list then
        self.scroll:ClearAllPoints()
        self.scroll:SetPoint("TOPLEFT", 0, top)
        self.scroll:SetPoint("BOTTOMLEFT", 0, 0)
        self.scroll:SetWidth(math.max(1, listWidth - 20))
        self:drawList(sections, math.max(1, listWidth - 20))
    end
    if card then
        self.back:SetShown(not self.wide)
        self.card:ClearAllPoints()
        self.card:SetPoint("TOPLEFT", self.wide and listWidth + 8 or 0, self.wide and top or 0)
        self.card:SetPoint("BOTTOMRIGHT")
        local inner = (self.wide and width - listWidth - 8 or width) - 40
        self.cardScroll:ClearAllPoints()
        self.cardScroll:SetPoint("TOPLEFT", 12, self.wide and -10 or -38)
        self.cardScroll:SetPoint("BOTTOMRIGHT", -28, 8)
        self:drawCard(chosen, math.max(1, inner))
    end
end
