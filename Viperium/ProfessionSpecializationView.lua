local _, addon = ...
-- The chapter "Specializzazione" of a profession. First the paths side by side
-- (ProfessionSpecializationChoice); once one is chosen, its card on top, its
-- steps below, and beside them whom it suits, what it makes, who has it in the
-- guild and what to know. A special quest has a card of its own. It stands under
-- the banner of the page Professioni (ProfessionLayout).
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
            self:choose(key)
        end,
        back = function()
            self:forget()
            self.page.scroll:SetVerticalScroll(0)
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
    return self
end

function View:redraw()
    self.page:layout()
end

--- Where the joystick begins: on the advised path, then on the step to do.
function View:begin()
    if not self.key then
        return self.choice.begin
    end
    local row = self.steps.rows[self.steps.next or 0]
    local button = row and row.buttons[1]
    return button and button:IsShown() and button or nil
end

--- Back to what was chosen: neither comparing nor on a special quest.
function View:forget()
    self.choosing, self.special = nil, nil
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
    self:open(key)
    self.page.scroll:SetVerticalScroll(0)
    self:redraw()
end

function run.leveling(self)
    self.page:openChapter(1)
end

function run.craft(self, profession)
    self.core.recipes:openProfession(profession)
end

function run.gather(self, request)
    if self.page.openGathering then
        self.page.openGathering(request)
    end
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

--- Takes a path to follow: its guide opens, Guidami puts its steps first, and in
--- Panoramica it takes the place of the one followed before.
function View:choose(key)
    local core, guides = self.core, Guides.of(self.core)
    local before = Spec.followed(core, Data.paths[key].profession)
    local old = before and before ~= key and Guides.id("specialization", before)
    Spec.follow(core, key)
    if old and guides:own() and guides:follows(old) then
        guides:follow(old, false)
        guides:follow(Guides.id("specialization", key), true)
    end
    self:forget()
    self.page.scroll:SetVerticalScroll(0)
    self.page:refresh(true)
end

-- Opens the page where a path is: its guide when it is the followed one, else
-- the choice it is in.
function View:open(key)
    local path = Data.paths[key]
    self:forget()
    if path.special then
        self.special = key
    else
        self.choosing = Spec.followed(self.core, path.profession) ~= key or nil
    end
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

-- The card of the followed path and those of the special quests, in a row.
function View:drawCards(keys, width, top)
    local wide = math.floor((width - (#keys - 1) * cardGap) / math.max(1, #keys))
    for index = 1, math.max(#keys, #self.cards) do
        local key, card = keys[index], self.cards[index]
        if key and not card then
            card = Card.new(self.frame, self.core.platform, function(own)
                self:open(own.key)
                self:redraw()
            end)
            self.cards[index] = card
        end
        card:SetShown(key ~= nil)
        if key then
            local guide = Spec.read(self.core, key)
            local followed = not guide.path.special
            card.key = key
            card:SetSize(followed and wide or math.min(wide, 480), cardHeight)
            card:ClearAllPoints()
            card:SetPoint("TOPLEFT", (index - 1) * (wide + cardGap), -top)
            local kind, tone = standing(self.core, guide, self.advised[key] and key)
            if followed and guide.state ~= "learned" then
                kind, tone = addon.joined(T.following, kind), colors.successText
            end
            Card.set(card, {
                kind = kind,
                tone = tone,
                title = guide.name,
                info = T.paths[key],
                subject = { file = Art.specializationPicture(key, guide.path.profession) },
                fraction = guide.state ~= "closed" and guide.done / math.max(1, guide.total) or nil,
                count = guide.state ~= "closed" and L.guideRank:format(guide.done, guide.total) or nil,
                finished = guide.finished,
                selected = key == self.key,
            })
        end
    end
    return top + (#keys > 0 and cardHeight + cardGap or 0)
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
    if not path.special and (guide.state == "open" or guide.state == "started") then
        table.insert(notes, 1, T.freeNow)
    end
    y = placePart(parts.know, T.know, Names.prose(table.concat(notes, "\n\n")), y, width)
    side:SetHeight(math.max(1, y))
    return top + y
end

-- "In Panoramica", the way back to the choice, and who makes the things asked.
function View:drawHead(guide, top, width)
    local right = self.across
    self.change:SetShown(self.chooses)
    if self.chooses then
        local followed = not guide.path.special
        Theme.setText(
            self.change.label,
            guide.state == "learned" and followed and T.compare
                or (followed or self.followed) and T.change
                or T.chooseTitle
        )
        self.change:SetWidth(math.max(150, math.ceil(Theme.textWidth(self.change.label, 7)) + 28))
        self.change:ClearAllPoints()
        self.change:SetPoint("TOPRIGHT", self.frame, "TOPLEFT", right, -top - 3)
        right = right - self.change:GetWidth() - 10
    end
    addon.FollowButton.set(
        self.follow,
        not guide.finished and guide.state ~= "closed" and Guides.id("specialization", guide.key) or nil
    )
    self.follow:ClearAllPoints()
    self.follow:SetPoint("TOPRIGHT", self.frame, "TOPLEFT", right, -top - 3)
    local making = (guide.state == "open" or guide.state == "started") and Spec.crafts(guide.key)
    self.makes:SetShown(making)
    if making then
        Theme.selectChoice(self.makes, Spec.makes(self.core) and 1 or 2)
        self.makes:ClearAllPoints()
        self.makes:SetPoint("TOPLEFT", 0, -top - 4)
        Theme.layoutChoices(self.makes, width)
    end
    -- A row of buttons on the steps, or nothing above them.
    return top + (making and 38 or headHeight)
end

-- The first moment: the paths side by side and, under them, the special quests.
function View:drawChoice(owner, specials, width, top)
    local core, followed = self.core, self.followed
    for _, widget in ipairs({ self.follow, self.change }) do
        widget:Hide()
    end
    self.steps:draw({}, width, 0, top)
    top = self.choice:draw({
        keys = Spec.options(core, owner, followed ~= nil),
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
    return self:drawCards(specials, width, top)
end

--- Draws the chapter for a row of the page from `top`, where the path `wanted`
--- is when one is asked for; the height reached.
function View:draw(selected, width, top, wanted)
    local core = self.core
    local professions = Spec.professions(selected)
    local specials, owner = Spec.specials(core, professions), nil
    if self.owner ~= professions[1] or self.character ~= core.character then
        self.owner, self.character = professions[1], core.character
        self:forget()
    end
    self.advised = {}
    for _, profession in ipairs(professions) do
        owner = owner or Spec.options(core, profession)[1] and profession or nil
        local key, reason = Spec.advised(core, profession)
        if key then
            self.advised[key] = reason
        end
    end
    if wanted and Spec.shown(core, wanted) then
        self:open(wanted)
    end
    self.followed = owner and Spec.followed(core, owner)
    self.chooses, self.across = owner ~= nil, width
    for _, widget in ipairs({ self.makes, self.message, self.side }) do
        widget:Hide()
    end
    self.choice.frame:Hide()
    local special = self.special
    special = special and Spec.shown(core, special) and special or not owner and specials[1] or nil
    self.key = special or not self.choosing and self.followed or nil
    if not self.key then
        return self:drawChoice(owner, specials, width, top)
    end
    local cards = { self.followed }
    for _, key in ipairs(specials) do
        cards[#cards + 1] = key
    end
    top = self:drawCards(cards, width, top)
    local guide = Spec.read(core, self.key)
    local across = width >= narrow
    local main = across and width - sideWidth - columnGap or width
    local after = top
    top = self:drawHead(guide, top, main)
    for _, step in ipairs(guide.steps) do
        step.buttons = step.state ~= "done" and buttons(self, step) or nil
    end
    local now, page = guide.next, self.page
    if now and now.buttons and now.buttons[1] and page.guideToggle:IsShown() and not page.farmingEnabled then
        -- One golden button on a page: «Guidami», until it is started.
        now.buttons[1].quiet = true
    end
    for _, step in ipairs(guide.steps) do
        -- The next step has its buttons under it, the others one on the side.
        if step ~= now and step.buttons then
            step.side, step.buttons = step.buttons[1], nil
        end
    end
    local bottom = self.steps:draw(guide.steps, main, 0, top, guide.at)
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
