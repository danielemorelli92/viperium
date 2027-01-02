local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, display = Theme.colors, addon.Widgets.display
local Index = addon.SearchIndex

-- Cerca: one field for the whole addon, opened from the bar (SearchIndex).
local View = {}
View.__index = View
addon.SearchView = View

local rowHeight, headHeight, fieldHeight = 48, 34, 42
local perKind, columnGap = 6, 28
-- The rows of a kind once opened: more letters find what is beyond them.
local mostRows = 60
-- The names that arrive are added to the page a few times a second.
local drawEvery = 0.2

local line = Theme.textLine

--- go = { pages(), page(key), dungeon(key, group, item), faction(id),
--- feast(key), special(key), item(id), recipe(row), member(guid), typed() }; the
--- places with a `go` of their own call it with their `target` (SearchIndex).
--- typed() gives once the words written in chat, nil without any.
function View.new(core, frame, heading, go)
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -Theme.sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", -22, 18)
    local self = setmetatable({ core = core, pane = pane, go = go, sections = {}, open = {} }, View)
    self.index = Index.new(core)
    local field = Theme.textField(pane, 300, L.searchHint, 80)
    field:SetHeight(fieldHeight)
    field:SetPoint("TOPLEFT")
    field:SetPoint("TOPRIGHT", -14, 0)
    if field.SetTextInsets then
        field:SetTextInsets(42, 150, 0, 0)
    end
    field.placeholder:ClearAllPoints()
    field.placeholder:SetPoint("LEFT", 42, 0)
    Theme.icon(field, "search", 20, colors.gold):SetPoint("LEFT", 12, 0)
    field:HookScript("OnTextChanged", function()
        self.open = {}
        self:draw()
        self.scroll:SetVerticalScroll(0)
    end)
    field:SetScript("OnEnterPressed", function()
        field:ClearFocus()
        if self.first then
            self:choose(self.first)
        end
    end)
    field.letterTitle = L.search
    field.letters = function(text)
        return self:letters(text)
    end
    self.field = field
    self.count = line(field, "body", colors.muted)
    self.count:SetPoint("RIGHT", -14, 0)
    self.count:SetJustifyH("RIGHT")
    self.scroll = Widgets.scrollFrame(pane)
    self.scroll:ClearAllPoints()
    self.scroll:SetPoint("TOPLEFT", 0, -fieldHeight - 12)
    self.scroll:SetPoint("BOTTOMRIGHT", -14, 0)
    self.note = Theme.text(self.scroll.content, "body", colors.secondary)
    self.note:SetWordWrap(true)
    self.scroll:HookScript("OnSizeChanged", function()
        if pane:IsVisible() then
            self:arrange()
        end
    end)
    pane:SetScript("OnUpdate", function()
        self:step()
    end)
    return self
end

-- A frame with words in the field: reads the next names, and draws the page
-- again only for those that carry the words, and at the end.
function View:step()
    local typed = self.go.typed()
    if typed then
        self:begin(typed)
    end
    local index, now = self.index, self.core.platform:time() or 0
    if not self.result then
        return
    end
    if now >= (self.nextStep or 0) and index:pending() then
        self.fresh = index:advance() or self.fresh or not index:pending()
        self.nextStep = now + index:wait()
    end
    if self.fresh and (now >= self.nextDraw or not index:pending()) then
        self:draw()
    end
end

-- The pages open to the player now: everything is looked for from the start.
function View:readPages()
    self.index:reset()
    self.pages, self.member = self.go.pages(), self.core:ready()
    self.nextStep = nil
end

--- Opened by the button of the bar, where the words may be typed at once, or
--- from chat with the words already there.
function View:start()
    self:begin(self.go.typed())
end

function View:begin(typed)
    self:readPages()
    if typed then
        self.field:SetText(typed)
    end
    Theme.focus(self.field)
    if self.field.HighlightText and not typed then
        self.field:HighlightText()
    end
    self:draw()
end

function View:choose(entry)
    local go = self.go
    if entry.go then
        go[entry.go](entry.target)
    elseif entry.member then
        go.member(entry.member.guid)
    elseif entry.spell then
        go.recipe(entry)
    elseif entry.kind == "dungeon" then
        go.dungeon(entry.key, entry.group, entry.id)
    elseif entry.kind == "special" then
        go.special(entry.key)
    elseif entry.kind == "craft" then
        go.recipe(entry.recipe)
    elseif entry.kind then
        go.item(entry.id)
    elseif entry.dungeon then
        go.dungeon(entry.dungeon, entry.group)
    elseif entry.faction then
        go.faction(entry.faction)
    elseif entry.feast then
        go.feast(entry.feast)
    else
        go.page(entry.page)
    end
end

local memberName = Widgets.memberName

local function knownBy(recipe)
    local others = #recipe.members
    local who = recipe.artisan or recipe.members[1]
    if recipe.own then
        return others > 1 and L.searchKnownOwnMore:format(others)
            or others == 1 and L.searchKnownOwnMoreOne
            or L.searchKnownOwn
    elseif others == 1 then
        return L.searchKnownOne:format(memberName(who))
    elseif others == 2 then
        return L.searchKnownMoreOne:format(memberName(who))
    end
    return L.searchKnownMore:format(memberName(who), others - 1)
end

--- The second line of a result.
function View:detail(entry)
    if entry.member then
        local level, class = entry.member.level, entry.member.className
        return level and class and L.searchMember:format(level, display(class)) or L.navigationNames.guild
    elseif entry.spell then
        return L.searchRecipe:format(display(entry.professionName), knownBy(entry))
    elseif entry.kind == "dungeon" then
        local dungeon = addon.DungeonCatalogue.name(self.core.platform, entry.key) or ""
        return L.searchRecipe:format(
            display(addon.DungeonCatalogue.sourceName(entry.group) or ""),
            display(dungeon)
        )
    elseif entry.kind == "special" then
        return L.navigationTabs.collection
    elseif entry.kind == "craft" then
        return L.searchRecipe:format(display(entry.recipe.professionName), knownBy(entry.recipe))
    elseif entry.kind then
        return L.searchWorld
    end
    return display(entry.detail)
end

-- The picture of a result: of its item, else a sign.
function View.itemOf(entry)
    return entry.kind and entry.id or entry.spell and entry.item or nil
end

function View.signOf(entry)
    return entry.icon or entry.member and "members" or entry.spell and "crafting" or "overview"
end

local itemOf, signOf = View.itemOf, View.signOf

-- For who searches with the joystick (Letters.lua): the letters that lead to
-- something, and the first results in one list, the places before the items.
function View:letters(text)
    if not self.pages then
        self:readPages()
    end
    local result = self.index:find(text, self.pages)
    local lists, rows = { self.index:shortcuts(self.pages) }, {}
    if result then
        lists = { result.pages, result.members, result.items, result.recipes }
    end
    for rank = 0, 3 do
        for _, list in ipairs(lists) do
            for _, entry in ipairs(list) do
                if #rows < addon.Letters.results and (entry.rank or result and 1 or 0) == rank then
                    rows[#rows + 1] = {
                        key = entry,
                        name = display(entry.name),
                        item = itemOf(entry),
                        icon = signOf(entry),
                        detail = self:detail(entry),
                        color = entry.member and Theme.classColor(entry.member.classID) or nil,
                        open = function()
                            self:choose(entry)
                        end,
                    }
                end
            end
        end
    end
    return self.index:continues(text, self.pages),
        rows,
        result and (rows[1] and L.letters.found or self.index:pending() and L.searchWait or L.searchNothing)
            or L.letters.start
end

function View:section(kind)
    local section = self.sections[kind]
    if not section then
        local content = self.scroll.content
        section = { rows = {} }
        section.title = line(content, "bar", colors.goldTitle)
        section.title:SetText(L.searchKinds[kind])
        section.more = Theme.actionButton(content, "secondary", "", 150, function()
            self.open[kind] = true
            self:draw()
        end, 26)
        self.sections[kind] = section
    end
    return section
end

function View:row(section, index)
    local row = section.rows[index]
    if row then
        return row
    end
    row = CreateFrame("Button", nil, self.scroll.content)
    row:SetHeight(rowHeight)
    Theme.line(row, "BOTTOM", colors.divider)
    Theme.roundHover(row)
    row.item = Theme.itemSlot(row, 34)
    row.item:SetPoint("LEFT", 4, 0)
    row.sign = Theme.icon(row, "search", 28, colors.gold)
    row.sign:SetPoint("LEFT", 7, 0)
    row.name = line(row, "body", colors.text)
    row.name:SetPoint("TOPLEFT", 50, -6)
    row.name:SetPoint("RIGHT", -6, 0)
    row.detail = line(row, "meta", colors.muted)
    row.detail:SetPoint("TOPLEFT", 50, -26)
    row.detail:SetPoint("RIGHT", -6, 0)
    row:SetScript("OnClick", function()
        self:choose(row.entry)
    end)
    section.rows[index] = row
    return row
end

function View:draw()
    if not self.pages then
        self:readPages()
    end
    local result = self.index:find(self.field:GetText(), self.pages)
    self.result, self.first = result, nil
    -- Before typing, the shortcuts take the place of the results.
    local shown = result or { shortcuts = self.index:shortcuts(self.pages), order = { "shortcuts" } }
    self.order = shown.order
    self.fresh, self.nextDraw = nil, (self.core.platform:time() or 0) + drawEvery
    for kind, section in pairs(self.sections) do
        if not shown[kind] then
            section.shown = 0
            section.title:Hide()
            section.more:Hide()
            for _, row in ipairs(section.rows) do
                row:Hide()
            end
        end
    end
    for _, kind in ipairs(shown.order) do
        local section, list = self:section(kind), shown[kind]
        section.shown = math.min(#list, self.open[kind] and mostRows or perKind)
        for index = 1, section.shown do
            local row, entry = self:row(section, index), list[index]
            self.first = self.first or result and entry
            row.entry = entry
            local item = itemOf(entry)
            row.item:SetShown(item ~= nil)
            row.sign:SetShown(item == nil)
            if item then
                Theme.setItemSlot(row.item, item)
            else
                Theme.setIcon(row.sign, signOf(entry), colors.gold)
            end
            Theme.setText(row.name, display(entry.name))
            row.name:SetTextColor(
                unpack(entry.member and Theme.classColor(entry.member.classID) or colors.text)
            )
            Theme.setText(row.detail, self:detail(entry))
            row:Show()
        end
        for index = section.shown + 1, #section.rows do
            section.rows[index]:Hide()
        end
        section.title:SetShown(section.shown > 0)
        section.more:SetShown(#list > perKind and not self.open[kind])
        Theme.setText(
            section.more,
            #list > mostRows and L.searchFirst:format(mostRows, #list) or L.searchAll:format(#list)
        )
    end
    self.drawn = true
    local loading = self.index:pending()
    Theme.setText(
        self.count,
        result
                and (loading and L.searchLoading or L.searchCount[result.count == 1 and 1 or 2]:format(
                    result.count
                ))
            or ""
    )
    Theme.setText(
        self.note,
        result and result.count == 0 and (loading and L.searchWait or L.searchNothing) or ""
    )
    self:arrange()
    addon.Letters.refresh(self.field)
end

-- The shortcuts stand beside one another under their title. Returns the height.
local function placeShortcuts(section, columns, size)
    section.title:ClearAllPoints()
    section.title:SetPoint("TOPLEFT", 0, -4)
    for index = 1, section.shown do
        local row, column = section.rows[index], (index - 1) % columns
        row:ClearAllPoints()
        row:SetPoint(
            "TOPLEFT",
            column * (size + columnGap),
            -headHeight - math.floor((index - 1) / columns) * rowHeight
        )
        row:SetWidth(size)
    end
    return headHeight + math.ceil(section.shown / columns) * rowHeight + 16
end

function View:arrange()
    local width = self.scroll:GetWidth() or 0
    if width <= 0 then
        return
    end
    local content = self.scroll.content
    content:SetWidth(width)
    self.note:ClearAllPoints()
    self.note:SetPoint("TOPLEFT", 0, -6)
    self.note:SetWidth(width)
    -- Two columns when there is room: a section goes under the shorter one.
    local columns = width >= 760 and 2 or 1
    local size = columns == 1 and width or math.floor((width - columnGap) / 2)
    local heights = { 0, columns == 2 and 0 or math.huge }
    for _, kind in ipairs(self.order or {}) do
        local section = self.sections[kind]
        if kind == "shortcuts" then
            heights = { placeShortcuts(section, columns, size), 0 }
        elseif section.shown > 0 then
            local column = heights[2] < heights[1] and 2 or 1
            local x, y = (column - 1) * (size + columnGap), heights[column]
            section.title:ClearAllPoints()
            section.title:SetPoint("TOPLEFT", x, -y - 4)
            section.more:ClearAllPoints()
            section.more:SetPoint("TOPRIGHT", content, "TOPLEFT", x + size, -y - 2)
            y = y + headHeight
            for index = 1, section.shown do
                local row = section.rows[index]
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", x, -y)
                row:SetWidth(size)
                y = y + rowHeight
            end
            heights[column] = y + 16
        end
    end
    Widgets.fitScroll(self.scroll, math.max(heights[1], columns == 2 and heights[2] or 0, 60))
end

-- The results change with the words and the names that arrive, both drawn at
-- once: the refresh of the window only sees to the first look, and to the pages
-- that open when the addon has read the guild.
function View:refresh()
    if not self.core:verified() then
        return
    end
    if self.pages and self.member ~= self.core:ready() then
        self:readPages()
        self.drawn = nil
    end
    if not self.drawn then
        self:draw()
    end
end
