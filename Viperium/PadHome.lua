local _, addon = ...
local L, Theme = addon.L, addon.Theme
local Words = addon.CalendarWords
local Guides, Waiting = addon.Guides, addon.HomeWaiting
local display = addon.Widgets.display

-- Panoramica with the joystick: the same things as Dashboard, from the same
-- sources, on shelves (PadShelves.lua). First what waits for an answer and what
-- is under way, then what can be had, what is worth discovering and the guild.
local Home = {}
Home.__index = Home
addon.PadHome = Home

local rowsShown, discoverCards, findCards = 3, 5, 3

local function goTo(self, page, target)
    return page
        and function()
            if addon.pageAvailable(page) then
                self.open(page, nil, target)
            end
        end
end

-- An event to answer, with the answer at hand.
local function eventEntry(self, record, key, at, came)
    local core, event = self.core, record.current
    local seats = core.calendar:seating(record, at)
    local entry = {
        key = "event:" .. key,
        kind = L.padHome.event,
        label = came and L.calendarOwn.C or L.padHome.waits,
        title = display(event.title),
        text = Words.shortMoment(event.start, at),
        mark = came and L.calendarOwn.C or L.calendarReply,
        subject = addon.Art.eventSubject(event.kind, (event.location or "") .. " " .. event.title),
        lines = {
            L.padHome.eventLine:format(Words.shortMoment(event.start, at), seats.seated, event.capacity),
            Words.missing(event, seats, at),
        },
        verb = not came and L.calendarReply or nil,
        open = goTo(self, "calendar", key),
    }
    entry.primary = not came
            and addon.PadParts.coming(core, record, function(result)
                if result == "calendarResponseSaved" then
                    self.came = key
                else
                    addon.Widgets.printLine(L[result])
                end
                self:refresh(true)
            end)
        or nil
    return entry
end

-- What waits for the player (HomeWaiting), without the lines that only say
-- something: those are low, on the next shelf.
local function waiting(self, at)
    local core, cards, tiles = self.core, {}, {}
    local record, key = Waiting.event(core, at)
    local came = self.came and self.came ~= key and core.calendar:get(self.came)
    if came then
        -- The one just answered stays until the page is left, as the answer seen.
        cards[1] = eventEntry(self, came, self.came, at, true)
    end
    for _, row in ipairs(Waiting.list(core, at)) do
        if record and row.page == "calendar" and row.target == key then
            cards[#cards + 1] = eventEntry(self, record, key, at)
        else
            local open = goTo(self, row.page, row.target)
            tiles[#tiles + 1] = {
                key = "waits:" .. row.icon .. (row.page or ""),
                label = L.padHome.now,
                subject = self.treasury,
                icon = row.icon,
                title = row.title,
                text = row.meta or L.padHome.now,
                lines = { row.meta },
                verb = not row.run and row.button or L.homeSee,
                primary = row.run and {
                    row.button,
                    function()
                        row.run()
                        self:refresh(true)
                    end,
                } or nil,
                open = open and function()
                    if row.open then
                        row.open()
                    end
                    open()
                end,
            }
        end
    end
    return cards, tiles
end

-- A followed guide, or the first card of Panoramica.
local function guideEntry(self, key, card)
    return {
        key = key,
        kind = type(card.kind) == "string" and (L.guideKinds[card.kind] or card.kind) or nil,
        title = card.title,
        count = card.count,
        text = card.next or card.text,
        fraction = card.fraction,
        finished = card.finished,
        subject = card.subject,
        lines = { card.next or card.text or card.count, card.next and card.count or card.info },
        open = goTo(self, card.page, card.target),
    }
end

local function underWay(self, cards, snapshot)
    local model = self.model
    local lead = model:leadCard(snapshot)
    if lead then
        cards[#cards + 1] = guideEntry(self, "lead", lead)
    end
    for _, guide in ipairs(model.cards) do
        cards[#cards + 1] = guideEntry(self, guide.id, guide)
    end
    return cards
end

local function finds(self, tiles, snapshot)
    local shown = {}
    for _, find in ipairs(addon.HomeFinds.current(self.core, snapshot, findCards)) do
        shown[find.id] = true
        local gain = addon.ComparisonPresentation.percent(find.percent) or find.gain
        local detail = gain and find.detail and find.detail .. " · " .. gain or gain or find.detail
        tiles[#tiles + 1] = {
            key = "find:" .. find.id,
            label = L.homeFinds,
            subject = self.treasury,
            item = find.id,
            title = find.name,
            color = Theme.qualityColor(Theme.itemQuality(find.link or find.id)),
            text = detail or find.source,
            lines = { detail, find.source },
            open = goTo(self, find.page, find.target),
        }
    end
    return tiles, shown
end

local function discoveries(self, at, shown)
    local model, cards = self.model, {}
    for index, row in ipairs(model:discoveries(at, discoverCards, shown)) do
        cards[index] = {
            key = "discover:" .. (row.follow or row.title),
            label = L.homeDiscover,
            title = row.title,
            text = row.info,
            subject = row.subject,
            open = goTo(self, row.page, row.target),
            primary = row.follow and #model.cards < Guides.limit and {
                L.guideKeep,
                function()
                    model.guides:follow(row.follow, true)
                    self:refresh(true)
                end,
            } or nil,
        }
    end
    return cards
end

-- The guild: who looks for company, who needs a hand, the next events.
local function guild(self, at)
    local model, tiles = self.model, {}
    local data = model:gather(at)
    local parts = {
        { "groups", L.homeInGuild, model:guildRows(data, at) },
        { "help", L.homeLendHand, model:helpRows(data, at) },
        { "calendar", L.homeUpcomingEvents, addon.Dashboard.eventRows(data, at) },
    }
    -- In columns: the first of each, then the second of each.
    for place = 1, rowsShown + parts[1][3].more do
        for _, part in ipairs(parts) do
            local row = part[3][place]
            if row and place <= rowsShown + (part[3].more or 0) then
                tiles[#tiles + 1] = {
                    key = part[1] .. place .. row.title,
                    label = part[2],
                    subject = self.hearth,
                    icon = part[1],
                    title = row.title,
                    color = row.color,
                    text = row.meta,
                    open = goTo(self, row.page, row.target),
                    primary = row.button and { row.button, row.run } or nil,
                }
            end
        end
    end
    return tiles
end

-- The first steps of a new character, or what is still to read.
local function steps(self, missing, loading)
    local model = self.model
    local entries, first = model:steps(missing, loading), true
    if not entries[1] then
        entries, first = missing, false
    end
    local tiles = {}
    for index, entry in ipairs(entries) do
        tiles[index] = {
            key = "step:" .. entry.id,
            label = first and L.homeSteps or L.homeDataTitle,
            icon = "check",
            subject = self.hearth,
            title = entry.title,
            text = entry.meta,
            verb = entry.button,
            open = first and entry.run or nil,
        }
    end
    return tiles, first
end

function Home:refresh(force)
    local core, model = self.core, self.model
    local at = core.platform:serverTime()
    if not at or not core:ready() then
        return
    end
    local draw, snapshot, missing, loading = model:look(at, self.frame:GetWidth(), force)
    if not draw then
        return
    end
    local cards, tiles = waiting(self, at)
    local todo, first = steps(self, missing, loading)
    -- Who begins finds the first steps on top, unless somebody waits for an answer.
    local begins = first and not cards[1]
    underWay(self, cards, snapshot)
    local shown
    tiles, shown = finds(self, tiles, snapshot)
    self.shelves:set({
        { title = L.homeSteps, tiles = true, entries = begins and todo or {} },
        { title = L.padHome.underWay, entries = cards },
        { title = L.homeSteps, tiles = true, entries = first and not begins and todo or {} },
        { title = L.homeFinds, tiles = true, entries = tiles },
        { title = L.homeDiscover, entries = discoveries(self, at, shown) },
        { title = L.padHome.guild, tiles = true, entries = guild(self, at) },
        { title = L.homeDataTitle, tiles = true, entries = first and {} or todo },
    })
end

--- The choice of the followed guides, over the page.
function Home:openSettings()
    self.settings = self.settings
        or addon.GuidePicker.new(self.pane, self.frame, self.model.guides, function()
            self:refresh(true)
        end)
    self.settings:open()
end

function Home.new(core, frame, title, open, openLink)
    local shelves = addon.PadShelves.new(core, frame, title)
    local self = setmetatable({
        core = core,
        frame = frame,
        shelves = shelves,
        pane = shelves.pane,
        open = open,
        signed = true,
        -- Behind the large part, for what has no picture of its own.
        treasury = { file = addon.Art.picture("BannerTreasury") },
        hearth = { file = addon.Art.picture("GuildFire") },
    }, Home)
    self.model = addon.Dashboard.model(core)
    self.model.openLink = openLink
    self.model.openSettings = function()
        self:openSettings()
    end
    self.model.refresh = function()
        self:refresh(true)
    end
    self.pane:HookScript("OnHide", function()
        self.came = nil
    end)
    -- In «Altro» (GamepadSheet.lua).
    local choose = CreateFrame("Button", nil, frame)
    choose:Hide()
    choose:SetScript("OnClick", function()
        self:openSettings()
    end)
    self.more = { { L.homeFollowingChoose, choose } }
    return self
end
