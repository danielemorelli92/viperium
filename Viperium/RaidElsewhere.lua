local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local Window, Week, Date, Words = addon.GuideWindow, addon.RaidWeek, addon.CalendarDate, addon.CalendarWords
local colors, texts = Theme.colors, L.raidElsewhere
-- At the door of a raid with a group that is not of the guild, in the week of an event
-- of the guild for the same raid: who kills a boss there cannot come any more. Said
-- once for each event, before it happens; it does nothing to the group.
-- Outside the door the client hides nothing; inside, before a boss, is the reserve for
-- who was summoned in. Who the client hides counts as of the guild: better no card.
local Elsewhere = {
    -- Seconds between two looks, and before the event, when its own group gathers.
    every = 2,
    gathers = 3600,
}
Elsewhere.__index = Elsewhere
addon.RaidElsewhere = Elsewhere

local WIDTH, HEIGHT, PAD, SHADE = 446, 190, 20, 150

function Elsewhere.new(ui)
    return setmetatable({ ui = ui, core = ui.core, lookAt = 0, points = {} }, Elsewhere)
end

local function record(self)
    local private = self.core.private
    return private and type(private.record) == "function" and private:record() or nil
end

-- The events already told, by their key, with when each one starts.
local function told(self)
    local kept = record(self)
    if not kept then
        return {}
    end
    kept.raidElsewhere = type(kept.raidElsewhere) == "table" and kept.raidElsewhere or {}
    return kept.raidElsewhere
end

-- Where the player is ----------------------------------------------------------------

local function near(self, raid, player, reach)
    local Entrance = addon.DungeonEntrance
    local data = Entrance.data(raid)
    local function away(point)
        local known = self.points[point]
        if not known then
            known = addon.Pointer.worldPoint(self.core.platform, point.map, point.x, point.y)
            self.points[point] = known
        end
        return Entrance.gap(known, player)
    end
    for _, door in ipairs(data and data.doors or {}) do
        local last = door[#door]
        for _, point in ipairs({ last, last["or"] }) do
            local gap = away(point)
            if gap and gap <= reach then
                return true
            end
        end
    end
    return false
end

--- Whether the group is a raid of others: of the guild, those hidden included, less
--- than half.
function Elsewhere.strangers(core)
    local Group = addon.LootGroup
    local platform = core.platform
    if not Group.together(platform) or Group.channel(platform) ~= "RAID" then
        return nil
    end
    local members = Group.members(platform)
    local ours = members.hidden
    for _, member in ipairs(members) do
        ours = ours + (core.roster.members[member.guid] and 1 or 0)
    end
    return ours * 2 < #members + members.hidden and members or nil
end

--- The event of the guild that a boss killed now, with this group, would take away from
--- the player (an entry of Squads:upcoming), or nil.
function Elsewhere:threatened(at)
    local core = self.core
    local member = core.roster.members[core.character]
    local entries = core.calendar:ready() and addon.Squads.of(core):upcoming(at) or {}
    local stop, known, found = nil, told(self), nil
    for _, entry in ipairs(entries) do
        local event = entry.event
        local own = entry.record.responses[core.character]
        stop = stop or Week.ends(core.platform, at)
        if
            event.start > at + Elsewhere.gathers
            and event.start < stop
            and not known[entry.key]
            and not (own and own.status == "N")
            and addon.CalendarEvent.eligible(event, member and member.level)
        then
            found = found or {}
            found[#found + 1] = entry
        end
    end
    local members = found and Elsewhere.strangers(core)
    if not members then
        return nil
    end
    local said = addon.EntryShare.of(core, core.character)
    local weeks = Week.own(core, said and said.weeks, at) or {}
    local inside = addon.DungeonLootModel.current(core.platform)
    local player = not inside and addon.Pointer.playerPoint(core.platform)
    for _, entry in ipairs(found) do
        local same = self.entry and self.entry.key == entry.key
        local reach = same and addon.DungeonEntrance.far or addon.DungeonEntrance.near
        if
            -- Already begun this week: there is nothing left to warn about.
            not weeks[entry.raid]
            and not members.byGuid[entry.event.owner]
            and (inside == entry.raid or player and near(self, entry.raid, player, reach))
        then
            return entry
        end
    end
end

-- The card ------------------------------------------------------------------------------

local function build(self)
    local card = CreateFrame("Frame", nil, UIParent)
    card:SetFrameStrata("HIGH")
    Theme.solid(card)
    card:SetSize(WIDTH, HEIGHT)
    Window.ground(card, 1)
    card.picture = card:CreateTexture(nil, "BORDER")
    card.picture:SetPoint("TOPLEFT", 1, -1)
    card.picture:SetPoint("BOTTOMRIGHT", -1, 1)
    -- Dark under the words, the subject stays in sight on the right.
    local dark = colors.railSolid
    local full = { dark[1], dark[2], dark[3], 0.93 }
    local calm = card:CreateTexture(nil, "ARTWORK")
    calm:SetPoint("TOPLEFT", 1, -1)
    calm:SetPoint("BOTTOMLEFT", 1, 1)
    calm:SetWidth(SHADE)
    calm:SetColorTexture(unpack(full))
    local fade = card:CreateTexture(nil, "ARTWORK")
    fade:SetPoint("TOPLEFT", calm, "TOPRIGHT")
    fade:SetPoint("BOTTOMRIGHT", -1, 1)
    Theme.gradient(fade, full, { dark[1], dark[2], dark[3], 0.05 }, "HORIZONTAL")
    local handle = CreateFrame("Button", nil, card)
    handle:SetAllPoints()
    handle:EnableMouse(true)
    Theme.hint(handle, L.dungeonWalk.move)
    card.raid = Theme.text(handle, "body", colors.mint)
    card.raid:SetPoint("TOPLEFT", PAD, -14)
    card.title = Theme.text(handle, "page", colors.goldTitle)
    card.title:SetPoint("TOPLEFT", PAD, -33)
    card.title:SetPoint("RIGHT", -PAD, 0)
    card.title:SetWordWrap(false)
    card.text = Theme.text(handle, "body", colors.text)
    card.text:SetPoint("TOPLEFT", PAD, -70)
    card.text:SetWidth(310)
    card.text:SetWordWrap(true)
    card.state = Theme.text(handle, "meta", colors.railText)
    card.state:SetPoint("TOPLEFT", PAD, -114)
    card.state:SetPoint("RIGHT", -PAD, 0)
    card.state:SetWordWrap(false)
    card.done = Theme.actionButton(handle, "primary", texts.done, 116, function()
        self:answer()
    end, 30)
    card.done:SetPoint("BOTTOMLEFT", PAD, 15)
    card.see = Theme.actionButton(handle, "secondary", texts.see, 124, function()
        self:answer(true)
    end, 30)
    card.see:SetPoint("LEFT", card.done, "RIGHT", 11, 0)
    card.place = Window.movable(card, handle, {
        saved = function(create)
            local kept = record(self)
            if kept and create and type(kept.raidElsewhereCard) ~= "table" then
                kept.raidElsewhereCard = {}
            end
            return kept and kept.raidElsewhereCard
        end,
        x = 0,
        y = 0.3,
    })
    card:Hide()
    self.card = card
    return card
end

local function weekday(at)
    local _, _, day, _, _, name = Date.parts(Date.toRome(at))
    return ("%s %d"):format(L.calendarWeekdayNames[name], day)
end

-- "Mancano 3 giorni · sei tra chi viene".
local function stateOf(core, entry, at)
    local start, own = entry.event.start, entry.record.responses[core.character]
    local days = (Date.midnight(Date.toRome(start)) - Date.midnight(Date.toRome(at))) / Date.day
    local answer = texts.answers[own and own.status or "none"]
    return addon.joined(
        days > 0 and Widgets.counted(texts.days, days) or Words.sentence(Words.nearMoment(start, at)),
        answer
    )
end

function Elsewhere:shown()
    return self.card ~= nil and self.card:IsShown()
end

--- Shows the card of an event. In a rehearsal (`sample`) it stays until it is answered.
function Elsewhere:show(entry, at, sample)
    local card, core = self.card or build(self), self.core
    local again = self.entry ~= nil and self.entry.key == entry.key
    self.entry, self.sample = entry, sample
    Theme.setText(card.raid, Widgets.display(addon.DungeonCatalogue.name(core.platform, entry.raid)))
    Theme.setText(
        card.title,
        Words.sentence(texts.title:format(addon.GoalsEntry.evening(entry.event.start, at)))
    )
    Theme.setText(card.text, texts.text:format(weekday(entry.event.start)))
    Theme.setText(card.state, stateOf(core, entry, at))
    local file =
        addon.Art.setFirst(card.picture, addon.Art.dungeonFiles(core.platform, entry.raid, nil, "wide"))
    if file then
        addon.Art.coverFile(card.picture, file, WIDTH - 2, HEIGHT - 2)
    end
    card.picture:SetShown(file ~= nil)
    if not card:IsShown() then
        card.place()
        card:Show()
        -- After a fight it comes back in silence.
        if not again then
            addon.Sounds.play(core, "calendar")
            addon.GamepadKeys.shake(core)
        end
    end
end

--- The card goes and, for this event, does not come back. `see` opens the event.
function Elsewhere:answer(see)
    local entry = self.entry
    self.entry, self.sample = nil, nil
    if self.card then
        self.card:Hide()
    end
    if entry then
        told(self)[entry.key] = entry.event.start
        if see then
            self.ui:openFromOutside("calendar", entry.key)
        end
    end
end

function Elsewhere:close()
    self.entry, self.sample = nil, nil
    if self.card then
        self.card:Hide()
    end
end

--- Every half second while Viperium runs.
function Elsewhere:tick()
    local core = self.core
    local now, at = core.platform:time(), core.platform:serverTime()
    if now < self.lookAt or self.sample then
        return
    end
    self.lookAt = now + Elsewhere.every
    if not core:ready() or not at then
        return self:close()
    elseif core.platform:inCombat() then
        -- It comes back after the fight, if it still says something.
        if self.card then
            self.card:Hide()
        end
        return
    elseif core.calendar:reminderMode() == "off" then
        return
    end
    local entry = self:threatened(at)
    if entry then
        self:show(entry, at)
    elseif self.entry then
        self:answer()
    end
    local known = told(self)
    for key, start in pairs(known) do
        if type(start) ~= "number" or start < at then
            known[key] = nil
        end
    end
end
