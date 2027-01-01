local _, addon = ...
-- The chapter "Specializzazione" of a profession: a card for each path on top,
-- the steps of the chosen one below, and beside them whom it suits, what it
-- makes, who has it in the guild and what to know before choosing. It stands
-- under the banner of the page Professioni (ProfessionLayout).
local L, Theme, Art = addon.L, addon.Theme, addon.Art
local Card, Guides, Spec = addon.PictureCard, addon.Guides, addon.Specializations
local Data = addon.SpecializationData
local colors = Theme.colors
local T = L.specialization
local Names = addon.GameNames

local View = {}
View.__index = View
addon.ProfessionSpecializationView = View

local cardHeight, cardGap, headHeight = 104, 12, 44
local sideWidth, columnGap, narrow = 300, 28, 700
local iconSize, iconGap, iconLimit, namesLimit = 38, 8, 10, 4

-- A titled text of the side.
local function newPart(side)
    local part = { title = Theme.blockTitle(side, ""), text = Theme.text(side, "body", colors.secondary) }
    part.text:SetWordWrap(true)
    part.text:SetSpacing(3)
    return part
end

--- `page` is the page Professioni, `parent` the frame of its guide.
function View.new(page, parent)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetAllPoints(parent)
    frame:Hide()
    local self = setmetatable({ page = page, core = page.core, frame = frame, cards = {}, icons = {} }, View)
    self.title = Theme.text(frame, "bar", colors.goldTitle)
    self.title:SetWordWrap(false)
    self.chip = Theme.chip(frame, "grey", "")
    self.follow = addon.FollowButton.new(frame, self.core, 30)
    self.makes = Theme.choices(frame, T.makes, function(index)
        Spec.setMakes(self.core, index == 1)
        self:redraw()
    end, true, 28)
    self.steps = addon.StepList.new(frame)
    self.change = Theme.actionButton(frame, "secondary", T.change, 150, function()
        self.choosing = true
        self.page.scroll:SetVerticalScroll(0)
        self:redraw()
    end, 30)
    self.choice = addon.ProfessionSpecializationChoice.new(frame, self.core, {
        choose = function(key)
            Spec.follow(self.core, key)
            self:choose(key)
        end,
        back = function()
            self.choosing = nil
            self:redraw()
        end,
    })
    self.side = CreateFrame("Frame", nil, frame)
    self.parts = {}
    for _, key in ipairs({ "why", "creates", "guild", "know" }) do
        self.parts[key] = newPart(self.side)
    end
    self.message = Theme.text(frame, "body", colors.secondary)
    self.message:SetWordWrap(true)
    self.back = Theme.actionButton(frame, "secondary", T.levelling, 150, function()
        page:openChapter(1)
    end, 30)
    return self
end

function View:redraw()
    self.page:layout()
end

-- The professions of a row of the page: two of them may be joined.
local function professionsOf(selected)
    local rows = selected.id == "combined" and { selected.fishing, selected.cooking }
        or { selected, selected.farmingSkinning or selected.gathering }
    local ids = {}
    for index, row in ipairs(rows) do
        ids[index] = row.id
    end
    return ids
end

-- Actions ---------------------------------------------------------------------

-- What each action of a step does; the steps name them (Specializations).
local run = {}

function run.quest(self, id)
    addon.Navigation.openQuestPlace(self.core.platform, id)
end

function run.place(self, place)
    addon.WorldMap.open(self.core.platform, place.map, place.x, place.y, place.label)
end

function run.spots(self, target)
    local places = addon.ItemSources.places(target)
    addon.ItemSources.show(self.core, target, places[1] and places[1].map, target.name)
end

function run.path(self, key)
    self:choose(key)
end

function run.leveling(self)
    self.page:openChapter(1)
end

function run.craft(self, profession)
    self.core.recipes:openProfession(profession)
end

function run.order(self)
    if self.page.openCrafting then
        self.page.openCrafting(true)
    end
end

function run.dungeon(self, key)
    if self.page.openDungeon then
        self.page.openDungeon(key)
    end
end

local function buttons(self, step)
    local list, platform = {}, self.core.platform
    for _, action in ipairs(step.actions or {}) do
        local name, target = action and action[1], action and action[2]
        local maps = name == "quest" or name == "place" or name == "spots"
        if name and (not maps or addon.Navigation.canOpenMap(platform) == true) then
            list[#list + 1] = {
                action[3],
                function()
                    run[name](self, target)
                end,
            }
        end
    end
    return list
end

-- Drawing -----------------------------------------------------------------------

function View:choose(key)
    Spec.choose(self.core, key)
    self.key, self.choosing = key, nil
    self.page.scroll:SetVerticalScroll(0)
    self:redraw()
end

-- The word above the name of a path: how it stands, or that it is the advised
-- one.
local function standing(core, guide, advised)
    if guide.state == "learned" and guide.path.special then
        return T.done, colors.successText
    elseif guide.state == "learned" then
        return T.states.learned, colors.successText
    elseif guide.key == advised and guide.state ~= "closed" then
        return T.advised, colors.goldBright
    elseif guide.state ~= "open" then
        return T.states[guide.state], colors.railText
    elseif guide.path.special then
        return T.special, colors.railText
    elseif guide.path.parent and not Spec.has(core, guide.path.parent) then
        return T.states.after:format(Spec.name(Data.paths[guide.path.parent])), colors.railText
    end
end

function View:drawCards(keys, width, top)
    local columns = math.min(#keys, width >= 860 and 5 or 3)
    -- A row of its own for what does not fill it: no card alone at the end.
    if #keys > columns then
        columns = math.ceil(#keys / 2)
    end
    local wide = math.min(
        self.single and width or 420,
        math.floor((width - (columns - 1) * cardGap) / math.max(1, columns))
    )
    for index = 1, math.max(#keys, #self.cards) do
        local key, card = keys[index], self.cards[index]
        if key and not card then
            card = Card.new(self.frame, self.core.platform, function(own)
                self:choose(own.key)
            end)
            self.cards[index] = card
        end
        card:SetShown(key ~= nil)
        if key then
            local guide = Spec.read(self.core, key)
            local column, row = (index - 1) % columns, math.floor((index - 1) / columns)
            card.key = key
            card:SetSize(wide, cardHeight)
            card:ClearAllPoints()
            card:SetPoint("TOPLEFT", column * (wide + cardGap), -top - row * (cardHeight + cardGap))
            local kind, tone = standing(self.core, guide, self.advised[key] and key)
            Card.set(card, {
                kind = self.single and guide.state ~= "learned" and addon.joined(T.following, kind) or kind,
                tone = self.single and colors.successText or tone,
                title = guide.name,
                info = T.paths[key],
                subject = { file = Art.professionPicture(guide.path.profession) },
                fraction = guide.state ~= "closed" and guide.done / math.max(1, guide.total) or nil,
                count = guide.state ~= "closed" and L.guideRank:format(guide.done, guide.total) or nil,
                finished = guide.finished,
                selected = key == self.key,
            })
        end
    end
    return top + math.ceil(#keys / math.max(1, columns)) * (cardHeight + cardGap)
end

-- A part of the side at `y`; the height it reaches.
local function placePart(part, title, text, y, width)
    local shown = text ~= nil and text ~= ""
    part.title:SetShown(shown)
    part.text:SetShown(shown)
    if not shown then
        return y
    end
    Theme.setText(part.title, title)
    part.title:ClearAllPoints()
    part.title:SetPoint("TOPLEFT", 0, -y)
    part.text:ClearAllPoints()
    part.text:SetPoint("TOPLEFT", 0, -y - 22)
    part.text:SetWidth(width)
    Theme.setText(part.text, text)
    return y + 22 + math.ceil(part.text:GetStringHeight() or 16) + 18
end

-- The items a path makes, as icons with their tooltip.
function View:drawIcons(products, y, width)
    local columns = math.max(1, math.floor((width + iconGap) / (iconSize + iconGap)))
    local count = math.min(#products, iconLimit)
    for index = 1, math.max(count, #self.icons) do
        local id, icon = index <= count and products[index] or nil, self.icons[index]
        if id and not icon then
            icon = Theme.itemSlot(self.side, iconSize)
            self.icons[index] = icon
        end
        icon:SetShown(id ~= nil)
        if id then
            Theme.setItemSlot(icon, id)
            icon:ClearAllPoints()
            icon:SetPoint(
                "TOPLEFT",
                (index - 1) % columns * (iconSize + iconGap),
                -y - math.floor((index - 1) / columns) * (iconSize + iconGap)
            )
        end
    end
    return y + math.ceil(count / columns) * (iconSize + iconGap)
end

local function guildText(core, path)
    local names = path.spell and Spec.holders(core, path.spell)
    if not names then
        return nil
    elseif #names == 0 then
        return T.guildNone
    end
    local more = #names - namesLimit
    for index = #names, namesLimit + 1, -1 do
        names[index] = nil
    end
    return table.concat(names, ", ") .. (more > 0 and " " .. T.guildMore:format(more) or "")
end

function View:drawSide(guide, x, top, width)
    local side, path, parts = self.side, guide.path, self.parts
    side:Show()
    side:ClearAllPoints()
    side:SetPoint("TOPLEFT", x, -top)
    side:SetWidth(width)
    local reason = self.advised[guide.key]
    local why = reason and guide.state ~= "closed" and T.reasons[reason]
    local y =
        placePart(parts.why, why and T.advised or T.why, Names.prose(why or T.suits[guide.key]), 0, width)
    parts.creates.text:Hide()
    parts.creates.title:Show()
    Theme.setText(parts.creates.title, path.special and T.createsSpecial or T.creates)
    parts.creates.title:ClearAllPoints()
    parts.creates.title:SetPoint("TOPLEFT", 0, -y)
    y = self:drawIcons(path.products, y + 24, width) + 12
    y = placePart(parts.guild, T.guild, guildText(self.core, path), y, width)
    local notes = {
        path.parent and T.notes.masters or not path.special and T.notes[path.profession] or nil,
    }
    notes[#notes + 1] = T.notes[guide.key]
    if guide.state ~= "learned" and self.single then
        table.insert(notes, 1, T.freeNow)
    end
    y = placePart(parts.know, T.know, Names.prose(table.concat(notes, "\n\n")), y, width)
    side:SetHeight(math.max(1, y))
    return top + y
end

-- A profession with nothing to choose says so, and where to go on.
function View:drawNone(professions, special, top, width)
    local names = {}
    for index, id in ipairs(professions) do
        names[index] = L.professionNames[id]
    end
    local name = names[2] and T.both:format(names[1], names[2]) or names[1]
    Theme.setText(self.message, special and T.noneSpecial:format(name) or T.noneText)
    self.message:Show()
    self.message:ClearAllPoints()
    self.message:SetWidth(math.min(width, 620))
    if special then
        self.message:SetPoint("TOPLEFT", 0, -top)
        return top + math.ceil(self.message:GetStringHeight() or 16) + 12
    end
    Theme.setText(self.title, T.none:format(name))
    self.title:Show()
    self.title:ClearAllPoints()
    self.title:SetPoint("TOPLEFT", 0, -top - 4)
    self.message:SetPoint("TOPLEFT", 0, -top - 34)
    local y = top + 34 + math.ceil(self.message:GetStringHeight() or 16) + 14
    self.back:Show()
    self.back:ClearAllPoints()
    self.back:SetPoint("TOPLEFT", 0, -y)
    return y + 30
end

-- The name of the chosen path, how it stands and "In Panoramica".
function View:drawHead(guide, top, width)
    self.title:SetShown(not self.single)
    Theme.setText(self.title, guide.name)
    self.title:ClearAllPoints()
    self.title:SetPoint("TOPLEFT", 0, -top - 8)
    local kind = standing(self.core, guide, self.advised[guide.key] and guide.key)
    self.chip:SetShown(kind ~= nil)
    if kind then
        Theme.setChip(
            self.chip,
            guide.finished and "green" or self.advised[guide.key] and "gold" or "grey",
            kind
        )
        self.chip:ClearAllPoints()
        self.chip:SetPoint("LEFT", self.title, "RIGHT", 12, 0)
        -- On a narrow page only the card says it.
        local taken = Theme.textWidth(self.title, 9) + 12 + self.chip:GetWidth() + 12 + self.follow:GetWidth()
        self.chip:SetShown(not self.single and taken <= width)
    end
    addon.FollowButton.set(
        self.follow,
        not guide.finished and guide.state ~= "closed" and Guides.id("specialization", guide.key) or nil
    )
    self.follow:ClearAllPoints()
    self.follow:SetPoint("TOPRIGHT", self.frame, "TOPLEFT", width, -top - 3)
    if self.single then
        self.change:Show()
        Theme.setText(self.change.label, guide.state == "learned" and T.compare or T.change)
        self.change:ClearAllPoints()
        self.change:SetPoint("TOPRIGHT", self.frame, "TOPLEFT", self.across, -top - 3)
        self.follow:ClearAllPoints()
        self.follow:SetPoint("TOPRIGHT", self.change, "TOPLEFT", -10, 0)
    end
    top = top + (self.single and 0 or headHeight)
    local making = (guide.state == "open" or guide.state == "started") and Spec.crafts(guide.key)
    self.makes:SetShown(making)
    if making then
        Theme.selectChoice(self.makes, Spec.makes(self.core) and 1 or 2)
        self.makes:ClearAllPoints()
        self.makes:SetPoint("TOPLEFT", 0, -top - (self.single and 4 or 0))
        top = top + Theme.layoutChoices(self.makes, width) + 10
    end
    return top
end

--- Draws the chapter for a row of the page from `top`, at the path `wanted` when
--- one is asked for; the height reached.
function View:draw(selected, width, top, wanted)
    local core = self.core
    local professions = professionsOf(selected)
    local keys = Spec.keys(professions)
    local owner = professions[1]
    if self.owner ~= owner or self.character ~= core.character then
        self.owner, self.character, self.key = owner, core.character, nil
    end
    self.key = wanted or self.key
    local present, real = false, false
    for _, key in ipairs(keys) do
        present = present or key == self.key
        real = real or not Data.paths[key].special
    end
    if not present then
        self.key = Spec.first(core, professions)
    end
    self.advised = {}
    for _, profession in ipairs(professions) do
        local key, reason = Spec.advised(core, profession)
        if key then
            self.advised[key] = reason
        end
    end
    for _, widget in ipairs({ self.title, self.chip, self.makes, self.message, self.back, self.side }) do
        widget:Hide()
    end
    if not real then
        top = self:drawNone(professions, #keys > 0, top, width)
    end
    local options = Spec.options(core, owner)
    local followed = Spec.followed(core, owner)
    self.single, self.across = #options > 0, width
    self.choice.frame:Hide()
    self.change:Hide()
    if #options > 0 and (not followed or self.choosing) then
        self.follow:Hide()
        self.steps:draw({}, width, 0, top)
        for _, card in ipairs(self.cards) do
            card:Hide()
        end
        return self.choice:draw({
            keys = options,
            advised = self.advised,
            following = followed,
            profession = owner,
            standing = function(row)
                if row.key == followed and row.state ~= "learned" then
                    return T.following, colors.successText
                end
                return standing(core, row, self.advised[row.key] and row.key)
            end,
        }, width, top)
    end
    if followed then
        self.key = followed
    end
    local after = self:drawCards(#options > 0 and { followed } or keys, width, top)
    if #keys == 0 then
        addon.FollowButton.set(self.follow, nil)
        self.steps:draw({}, width, 0, top)
        return top
    end
    local guide = Spec.read(core, self.key)
    local across = width >= narrow
    local main = across and width - sideWidth - columnGap or width
    top = self:drawHead(guide, after, main)
    for _, step in ipairs(guide.steps) do
        step.buttons = step.state ~= "done" and buttons(self, step) or nil
    end
    local now = guide.next
    for _, step in ipairs(guide.steps) do
        -- The next step has its buttons under it, the others one on the side.
        if step ~= now and step.buttons then
            step.side, step.buttons = step.buttons[1], nil
        end
    end
    local bottom = self.steps:draw(guide.steps, main, 0, top)
    if guide.text then
        Theme.setText(self.message, Names.prose(guide.text))
        self.message:Show()
        self.message:ClearAllPoints()
        self.message:SetPoint("TOPLEFT", 0, -bottom - 4)
        self.message:SetWidth(math.min(main, 620))
        bottom = bottom + 4 + math.ceil(self.message:GetStringHeight() or 16) + 12
    end
    self.guide = guide
    if across then
        return math.max(bottom, self:drawSide(guide, main + columnGap, after + headHeight, sideWidth))
    end
    return self:drawSide(guide, 0, bottom + 18, width)
end
