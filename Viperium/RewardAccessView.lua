local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors = Theme.colors
local View = {}
View.__index = View
addon.RewardAccessView = View

local Card, Guides = addon.PictureCard, addon.Guides
local targets = Guides.accesses
local captions = {
    onyxia = "accessOnyxia",
    dalaran = "accessDalaran",
    barrow = "accessBarrow",
    ubrs = "accessUBRS",
    scholomance = "accessScholomance",
}
-- One key opens for everybody: the levels, how the door opens and how else to
-- get in; then where the instance is.
local sharedKeys = {
    ubrs = {
        "accessDungeonLevels",
        "accessUBRSGate",
        "accessUBRSAlternative",
        entrance = "upperBlackrockSpire",
        place = "blackrock",
        map = 1428,
    },
    scholomance = {
        "accessDungeonLevels",
        "accessScholomanceGate",
        "accessScholomanceAlternatives",
        entrance = "scholomance",
        place = "caerDarrow",
        map = 1422,
    },
    barrow = { "accessBarrowLevel", "accessBarrowEntrance", "accessBarrowFinalGate" },
}
-- The level from which each key serves, on the cards of who is below it.
local fromLevel = { dalaran = 28, ubrs = 55, scholomance = 55, onyxia = 60, barrow = 60 }
View.fromLevel = fromLevel
local stateChips = { ready = "green", locked = "grey", active = "sky", verify = "gold" }
local cardHeight, cardGap, headHeight = 104, 12, 44
local sideWidth, columnGap, narrow = 300, 28, 700

-- Dungeon › Accessi da sbloccare: a card for each key on top; below, the steps
-- of the chosen one and what it changes for the group.
function View.new(core, frame, heading)
    local sizes = Theme.sizes
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", -22, 18)
    local self = setmetatable({ core = core, pane = pane, cards = {} }, View)
    local scroll = addon.Widgets.scrollFrame(pane)
    local content = scroll.content
    self.scroll, self.content = scroll, content
    for _, target in ipairs(targets) do
        local card = Card.new(content, core.platform, function()
            self:choose(target)
        end)
        self.cards[target], self[target] = card, card
    end
    self.title = Theme.text(content, "bar", colors.goldTitle)
    self.title:SetWordWrap(false)
    self.meta = Theme.text(content, "body", colors.muted)
    self.meta:SetPoint("LEFT", self.title, "RIGHT", 12, -1)
    self.meta:SetWordWrap(false)
    self.follow = addon.FollowButton.new(content, core, 30)
    self.meta:SetPoint("RIGHT", self.follow, "LEFT", -12, 0)
    self.steps = addon.StepList.new(content)
    -- The group's side: levels, who can open and how else to get in.
    local side = CreateFrame("Frame", nil, content)
    self.side = side
    side.title = Theme.text(side, "panel", colors.goldTitle)
    side.title:SetPoint("TOPLEFT")
    self.chips = { Theme.chip(side, "grey", ""), Theme.chip(side, "grey", "") }
    side.text = Theme.text(side, "body", colors.secondary)
    side.text:SetWordWrap(true)
    side.text:SetSpacing(3)
    side.map = Theme.actionButton(side, "secondary", L.accessShowMap, 158, function()
        local service = addon.WorldMap.entrance
        if not (service and service:lead(self.entrance.key)) then
            self:openPlace(self.entrance)
        end
    end, 30)
    pane:HookScript("OnSizeChanged", function()
        self:refresh(true)
    end)
    return self
end

function View:level()
    local member = self.core.roster and self.core.roster.members[self.core.character]
    return member and type(member.level) == "number" and member.level or nil
end

-- Until one is chosen the page opens on the key of the level: the others serve
-- from level 55 on.
function View:firstTarget()
    if self.target ~= nil then
        return
    end
    local level = self:level()
    self.target = level and level < Guides.accessLevel and "dalaran" or targets[1]
end

--- Shows the way to a key.
function View:choose(target)
    self.target = target
    self.scroll:SetVerticalScroll(0)
    self:select()
    self:showTarget()
end

function View:select()
    for target, card in pairs(self.cards) do
        Card.mark(card, target == self.target)
    end
end

function View:openPlace(place)
    if place then
        -- Where the quest leads now, else the zone of the step.
        local quest, platform = place.quest, self.core.platform
        if quest then
            local zone = { map = place.map }
            addon.Navigation.openQuestPlace(platform, quest, zone, zone)
        else
            addon.WorldMap.open(platform, place.map, place.x, place.y, place.npc, nil, place.reason)
        end
    end
end

-- What the map button of a step shows: where the quest is taken, done or handed
-- in, else the name of the place.
function View:caption(stop)
    local zone = { map = stop.map }
    local lead = stop.quest and addon.QuestLead.read(self.core.platform, stop.quest, nil, zone)
    return lead and lead.caption or stop.place and L.accessMapOf:format(stop.place) or L.accessShowMap
end

function View:mapped(place)
    return place ~= nil
        and place.map ~= nil
        and addon.Navigation ~= nil
        and addon.Navigation.canOpenMap(self.core.platform) == true
end

-- The cards across the page, with how far each key is.
function View:drawCards(width)
    local columns = width >= 860 and #targets or 3
    local wide = math.floor((width - (columns - 1) * cardGap) / columns)
    local level = self:level()
    for index, target in ipairs(targets) do
        local card = self.cards[target]
        local column, row = (index - 1) % columns, math.floor((index - 1) / columns)
        local guide = Guides.of(self.core):read(Guides.id("access", target)) or {}
        card:SetSize(wide, cardHeight)
        card:ClearAllPoints()
        card:SetPoint("TOPLEFT", column * (wide + cardGap), -row * (cardHeight + cardGap))
        Card.set(card, {
            title = guide.title or L[captions[target]],
            subject = guide.subject,
            info = level and level < fromLevel[target] and L.accessFromLevel:format(fromLevel[target]) or nil,
            fraction = guide.fraction,
            finished = guide.finished,
            count = guide.finished and L.accessKeyChip
                or (guide.total or 0) > 0 and L.guideRank:format(guide.done, guide.total)
                or nil,
            selected = target == self.target,
        })
    end
    return math.ceil(#targets / columns) * (cardHeight + cardGap)
end

--- The steps of the chosen key. `items` holds what is true for the group
--- (state "info") and the steps; `stop` is where the next one is done and
--- `entrance` where the instance is.
function View:render(chips, items, stop, entrance)
    local width = self.width
    local across = width >= narrow
    local main = across and width - sideWidth - columnGap or width
    local parts, steps, notes = {}, {}, {}
    for _, chip in ipairs(chips) do
        parts[#parts + 1] = chip[2]
    end
    for _, item in ipairs(items) do
        parts[#parts + 1] = item.text or item.title
        if item.meta and item.text == nil then
            parts[#parts] = parts[#parts] .. " · " .. item.meta
        end
        if item.state == "info" then
            notes[#notes + 1] = item.text
        else
            steps[#steps + 1] =
                { title = item.title or item.text, meta = item.meta, state = item.state, note = item.note }
        end
    end
    self.text = table.concat(parts, "\n")
    self.entrance = self:mapped(entrance) and entrance or nil
    if stop and self:mapped(stop) then
        for _, step in ipairs(steps) do
            if step.state ~= "done" then
                step.buttons = {
                    {
                        self:caption(stop),
                        function()
                            self:openPlace(stop)
                        end,
                    },
                }
                break
            end
        end
    end
    local top = self.cardsHeight + 8
    Theme.setText(self.title, self.cards[self.target].data.title)
    self.title:ClearAllPoints()
    self.title:SetPoint("TOPLEFT", 0, -top - 8)
    Theme.setText(self.meta, L.accessCardMeta[self.target])
    addon.FollowButton.set(self.follow, #steps > 0 and Guides.id("access", self.target) or nil)
    self.follow:ClearAllPoints()
    self.follow:SetPoint("TOPRIGHT", self.content, "TOPLEFT", main, -top - 3)
    top = top + headHeight
    local bottom = self.steps:draw(steps, main, 0, top)
    local side = self.side
    side:ClearAllPoints()
    side:SetPoint("TOPLEFT", across and main + columnGap or 0, -(across and top or bottom + 16))
    side:SetWidth(across and sideWidth or width)
    Theme.setText(side.title, L.accessGroupTitle)
    local x, y = 0, 26
    for index, chip in ipairs(self.chips) do
        local data = chips[index]
        chip:SetShown(data ~= nil)
        if data then
            Theme.setChip(chip, data[1], data[2])
            chip:ClearAllPoints()
            chip:SetPoint("TOPLEFT", x, -y)
            x = x + (chip:GetWidth() or 60) + 6
        end
    end
    y = y + (#chips > 0 and 30 or 0)
    side.text:ClearAllPoints()
    side.text:SetPoint("TOPLEFT", 0, -y)
    side.text:SetWidth(across and sideWidth or width)
    Theme.setText(side.text, table.concat(notes, "\n\n"))
    y = y + (#notes > 0 and math.ceil(side.text:GetStringHeight() or 16) + 14 or 0)
    side.map:SetShown(self.entrance ~= nil)
    if self.entrance then
        Theme.setText(side.map.label, L.accessEntrance:format(self.entrance.place))
        side.map:SetWidth(math.ceil(Theme.textWidth(side.map.label, 7)) + 30)
        side.map:ClearAllPoints()
        side.map:SetPoint("TOPLEFT", 0, -y)
        y = y + 40
    end
    side:SetHeight(y)
    addon.Widgets.fitScroll(self.scroll, math.max(bottom, across and top + y or bottom + 16 + y))
end

-- A guide key as a step: title and meta from accessGuideSteps.
local function guideStep(key, state)
    local split = L.accessGuideSteps[key]
    return { text = L[key], title = split and split[1], meta = split and split[2], state = state }
end

-- Every step of the key's route with this character's progress. `notes` replaces a step's text and state (Dalaran).
local function addRoute(platform, items, route, target, notes)
    for index, step in ipairs(route.steps) do
        local copy, note = L.accessKeyRoutes[target][index], notes and notes[index]
        local state = note and step.state ~= "done" and note.state or step.state
        -- Of the next step, whether its quest is to take, to do or to hand in.
        local quest = index == route.next and (step.quest or step.offer)
        local stage = quest and (addon.Navigation.questStage(platform, quest) or "offer")
        local meta = not stage and (note and note.meta or state == "current" and L.accessStepMeta.active)
        items[#items + 1] = {
            text = note and note.text,
            title = copy[1],
            meta = state ~= "done" and meta and meta .. " · " .. copy[2] or copy[2],
            state = state,
            note = stage and L.dungeonQuestStates[stage] or nil,
        }
    end
    if #route.steps == 0 then
        items[#items + 1] = { text = L.accessHordeOnly, state = "info" }
    end
end

local function nextStop(route, target)
    local step = route.next and route.steps[route.next]
    if step and step.map then
        return {
            place = L.accessKeyRoutes[target][route.next][3],
            map = step.map,
            quest = step.quest or step.offer,
        }
    end
end

--- The detail panel's visible text: chips, then steps.
function View:detailText()
    return self.text or ""
end

function View:refresh(force)
    local core, owner = self.core, self.core.character
    self:firstTarget()
    if not force and self.fresh and self.owner == owner and self.guild == core.guild then
        return
    end
    if self.owner ~= owner or self.guild ~= core.guild then
        self.lastDalaran = nil
    end
    self.fresh, self.owner, self.guild = true, owner, core.guild
    self.width = math.max(320, math.floor((self.pane:GetWidth() or 0) - 22))
    self.content:SetWidth(self.width)
    self.cardsHeight = self:drawCards(self.width)
    self:showTarget()
end

-- Reads the chosen key and draws its steps.
function View:showTarget()
    if not self.core:verified() then
        self.lastDalaran = nil
        self:render({}, { { text = L.unavailable, state = "info" } })
    elseif sharedKeys[self.target] then
        self:showShared(self.target)
    elseif self.target == "dalaran" then
        self:showDalaran()
    else
        self:showOnyxia()
    end
end

function View:showShared(target)
    local shared = sharedKeys[target]
    local route = addon.RewardKeys.read(self.core.platform, target)
    local chip = route.hasKey and { "green", L.accessKeyChip } or nil
    local items = { { text = L[shared[2]], state = "info" }, { text = L[shared[3]], state = "info" } }
    addRoute(self.core.platform, items, route, target)
    local entrance = shared.entrance
        and { key = shared.entrance, place = L.accessPlaces[shared.place], map = shared.map }
    self:render({ { "gold", L[shared[1]] }, chip }, items, nextStop(route, target), entrance)
end

-- The quests for Dalaran in the log, and those seen there until a moment ago.
-- Horde: one that belongs to a step of the route is its note, by step; the
-- others go in `items`. Also says whether there is any.
local function dalaranQuests(self, data, route, items)
    local observed, notes = {}, {}
    local function add(quest, item)
        observed[#observed + 1] = quest
        for index, step in ipairs(addon.RewardKeys.routes.dalaran.steps) do
            for _, id in ipairs(#route.steps > 0 and step.quests or {}) do
                if id == quest.id then
                    local other = notes[index]
                    if other then
                        item.text = other.text .. "\n" .. item.text
                    end
                    notes[index] = item
                    return
                end
            end
        end
        items[#items + 1] = item
    end
    for _, quest in ipairs(data.activeQuests) do
        add(quest, {
            text = (quest.turnIn and L.accessTurnInStep or L.accessActiveStep):format(quest.title),
            title = quest.title,
            meta = quest.turnIn and L.accessStepMeta.turnIn or L.accessStepMeta.active,
            state = "current",
        })
    end
    local last = self.lastDalaran
    if data.faction and last and data.faction == last.faction then
        for _, quest in ipairs(last.quests) do
            if not data.journal or data.journal[quest.id] == nil then
                add(quest, {
                    text = L.accessDalaranLastQuest:format(quest.title),
                    title = quest.title,
                    meta = L.accessStepMeta.last,
                    state = "todo",
                })
            end
        end
    end
    self.lastDalaran = { faction = data.faction, quests = observed }
    return notes, #observed > 0
end

function View:showDalaran()
    local platform = self.core.platform
    local data = addon.RewardDalaran.read(platform)
    local route = addon.RewardKeys.read(platform, "dalaran")
    local hasKey = data.keyCount and data.keyCount > 0
    local items = {
        { text = L.accessDalaranGate, state = "info" },
        { text = L.accessDalaranGateAlternatives, state = "info" },
    }
    local notes, any = dalaranQuests(self, data, route, items)
    if data.guide and not any and not hasKey then
        items[#items + 1] = guideStep(data.guide, "todo")
    end
    if #route.steps > 0 then
        addRoute(platform, items, route, "dalaran", notes)
    end
    local keyChip = hasKey and { "green", L.accessDalaranKeyFound }
        or {
            data.keyCount and "grey" or "gold",
            data.keyCount and L.accessDalaranKeyMissing or L.accessDalaranKeyUnknown,
        }
    -- Tarren Mill and Southshore, where both routes start, are in Hillsbrad.
    self:render(
        { keyChip },
        items,
        not hasKey and data.keyCount ~= nil and (nextStop(route, "dalaran") or { map = 1424 })
    )
end

function View:showOnyxia()
    local access = addon.RewardAccess.readOnyxia(self.core.platform, true)
    local chips = { { stateChips[access.status] or "grey", L.accessState[access.status] } }
    -- No amulet and a starting direction: the chain is still to begin.
    if access.status == "verify" and access.amulets == 0 and access.guide and access.passed == 0 then
        chips[1] = { "grey", L.accessStateStart }
    end
    if access.level then
        chips[2] = {
            access.level >= access.minimum and "green" or "gold",
            L.accessLevel:format(access.level, access.minimum),
        }
    end
    local items = {
        {
            text = access.amulets == nil and L.accessAmuletUnknown
                or access.amulets > 0 and L.accessAmuletFound
                or L.accessAmuletMissing,
            title = L.accessAmuletTitle,
            meta = L.accessStepMeta[access.amulets == nil and "unknown" or access.amulets > 0 and "found" or "missing"],
            state = access.amulets and access.amulets > 0 and "done"
                or access.amulets == nil and "info"
                or "todo",
        },
    }
    if not access.level then
        items[#items + 1] = { text = L.accessLevelUnknown, state = "info" }
    end
    if access.step then
        items[#items + 1] = {
            text = (access.turnIn and L.accessTurnInStep or L.accessActiveStep):format(access.step),
            title = access.step,
            meta = access.turnIn and L.accessStepMeta.turnIn or L.accessStepMeta.active,
            state = "current",
        }
    elseif access.guide then
        items[#items + 1] = guideStep(access.guide, "todo")
    end
    -- Where the next step starts: Kargath (Badlands) or Blackrock Mountain
    -- and Morgan's Vigil (Burning Steppes). No map for the bank reminder.
    local places =
        { accessOnyxiaHordeStart = 1418, accessOnyxiaAllianceStart = 1428, accessOnyxiaHordeNext = 1428 }
    local callout = access.amulets == 0 and not access.step and { map = places[access.guide] }
    self:render(chips, items, callout)
end
