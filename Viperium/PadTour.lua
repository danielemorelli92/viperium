local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local Mouse, Parts, Words = addon.QuestTourPage, addon.PadParts, addon.QuestTourWords
local colors, line, display = Theme.colors, Parts.line, Widgets.display
local texts, words = L.tours, L.padQuests

-- The round of a zone with the joystick: the zone as large as the page, and beside
-- it the stop that LT and RT choose, with «Guidami» on X. The zones to choose from
-- are a list with their sheet. What a round holds and its words are of
-- QuestTourPage.lua.
local Tour = setmetatable({}, { __index = Mouse })
Tour.__index = Tour
addon.PadTour = Tour

local between, padding, strip, zoom = 28, 22, 34, addon.PadSheet.zoom
-- Above these the words of a stop are counted by kind.
local MOST = 4

function Tour.new(view, parent, heading)
    local core = view.core
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetAllPoints()
    local self =
        setmetatable({ view = view, core = core, frame = frame, marks = {}, dots = {}, tiles = {} }, Tour)
    self.sheet = addon.PadSheet.new(core, frame, heading, function() end, function()
        return false
    end)
    self.sheet.pane:SetPoint("BOTTOMRIGHT")
    self.sheet:answer(nil)
    self.sheet.scroll:Hide()
    self.sheet.fade:Hide()
    local pane = CreateFrame("Frame", nil, self.sheet.pane)
    pane:SetPoint("BOTTOMRIGHT", 0, 12)
    self.room = pane
    self.map = CreateFrame("Frame", nil, pane)
    self.map:SetScale(zoom)
    self.canvas = CreateFrame("Frame", nil, self.map)
    self.canvas:SetAllPoints()
    self.over = CreateFrame("Frame", nil, self.map)
    self.over:SetAllPoints()
    self.over:SetFrameLevel((self.canvas:GetFrameLevel() or 1) + 2)
    Theme.roundMap(self.canvas, self.over)
    self.foot = line(pane, "padBody", colors.secondary)
    self.foot:SetPoint("BOTTOMLEFT")

    local panel = CreateFrame("Frame", nil, pane)
    Theme.roundGround(panel, colors.surface)
    panel:SetPoint("TOPRIGHT")
    self.panel = panel
    self.bar = Parts.names(panel, core.platform, 46, function(number)
        self.selected = number
        self.view:refresh(true)
    end)
    self.bar:ClearAllPoints()
    self.bar:SetPoint("TOPLEFT", padding, -10)
    self.name = line(panel, "padHead", colors.goldTitle)
    self.name:SetPoint("TOPLEFT", padding, -66)
    self.facts = addon.PadFacts.new(panel)
    self.gold = Parts.signed(panel, "primary", "PAD3", function()
        if self.ended then
            self:choose()
        else
            self:follow()
        end
    end)
    self.gold.inSight = true
    self.gold:SetPoint("BOTTOMLEFT", padding, padding)
    self.change = Theme.actionButton(panel, "secondary", texts.change, 100, function()
        self:choose()
    end, Parts.button)
    Theme.buttonFont(self.change, "padBody")
    self.change.inSight = true
    self.change:SetPoint("BOTTOMRIGHT", -padding, padding)
    self.empty = addon.PageParts.notice(frame, "quest", 90)

    self.zones = addon.PadList.new(core, frame, function() end)
    self.why = line(self.zones.pane, "padNote", colors.goldTitle)
    self.why:SetPoint("BOTTOMLEFT", 0, 4)
    self.pass = Parts.hidden(frame, function()
        self.selected = nil
        core.tours:skip(true)
        self.view:refresh(true)
    end)
    self.halt = Parts.hidden(frame, function()
        core.tours:stop()
        self.view:refresh(true)
    end)
    self.put = {}
    self.postpone = Parts.hidden(frame, function()
        local entry = self.zones.shown
        if entry then
            -- The zone goes to the end, the choice stays where it was.
            for index, zone in ipairs(self.zones.entries) do
                if zone.key == entry.key then
                    local after = self.zones.entries[index + 1] or self.zones.entries[index - 1]
                    self.zones:point(after and after.key)
                end
            end
            self.zone = nil
            core.tours:later(entry.key)
            self.view:refresh(true)
        end
    end)
    return self
end

--- The zones to choose from, or back to the round.
function Tour:choose(back)
    self.picking = not back
    self.without = nil
    self.view:refresh(true)
end

-- Who starts a round, or goes on with it, plays: the page leaves the screen to the
-- game. To stop is in «Altro».
function Tour:follow()
    local under = self.core.tours:under()
    if not (under and under.zone == self:current()) then
        Mouse.follow(self)
    end
    addon.WorldMap.makeRoom()
end

-- The zones ------------------------------------------------------------------------

local function zoneEntry(self, zone, index)
    return {
        key = zone.id,
        name = display(zone.name),
        text = self:reason(zone, index),
        icon = "quest",
        verb = words.see,
        open = function()
            self.zone, self.picking, self.selected = zone.id, false, nil
            self.view:refresh(true)
        end,
        primary = {
            words.start,
            function()
                self.zone, self.picking, self.selected = zone.id, false, nil
                self:follow()
            end,
        },
        sheet = function()
            local rows = {}
            for _, mission in ipairs(zone.missions) do
                local kind = mission.offered and "offer" or mission.ready and "turnIn" or "active"
                rows[#rows + 1] = mission.name
                        and {
                            addon.RewardExperienceView.ui.signs[kind][1],
                            display(mission.name),
                            addon.joined(
                                words.lists[kind],
                                mission.xp and L.experienceXP:format(addon.grouped(mission.xp))
                            ),
                        }
                    or nil
            end
            return {
                title = display(zone.name),
                text = Words.counts(zone),
                subject = { map = zone.id, icon = "quest" },
                note = self:reason(zone, index) .. ".",
                parts = rows[1] and { { words.quests, rows } } or nil,
            }
        end,
    }
end

local function drawZones(self, zones)
    local entries = {}
    for index, zone in ipairs(zones) do
        entries[index] = zoneEntry(self, zone, index)
    end
    self.zones:set({ { "zones", texts.zones, #zones } }, "zones", entries)
    local without = self.without and addon.NameCatalog.zoneName(self.core.platform, self.without)
    Theme.setText(self.why, without and texts.noTour:format(display(without)) or "")
end

-- The round ------------------------------------------------------------------------

-- What to do at the stop, then why, what it leads to and what to leave there.
function Tour:stopParts(round, stop)
    local rows = {}
    for _, word in ipairs(Words.words(stop, MOST)) do
        local text = word.count and word.text .. " " .. Theme.colored(word.count, colors.successText)
            or word.text
        rows[#rows + 1] = { word.sign or "activities", text, word.lead }
    end
    local piece, number = Words.prize(round, stop)
    if piece then
        local slot = L.equipmentSlots[piece.slot] or ""
        local color = Theme.qualityColor(Theme.itemQuality(piece.id))
        rows[#rows + 1] = { piece.id, display(piece.name), texts.improves:format(slot, number), color }
    end
    for _, reason in ipairs(self:reasons(stop)) do
        rows[#rows + 1] = { "check", reason.text, nil, reason.color }
    end
    local refused, names = Words.refusedAt(round, stop), {}
    for index, mission in ipairs(refused) do
        if index <= 2 then
            names[index] = display(mission.name)
        end
    end
    if names[1] then
        names[#names + 1] = #refused > 2 and texts.others:format(#refused - 2) or nil
        local why = #refused == 1 and Words.reason(self.core.platform, refused[1])
        rows[#rows + 1] = {
            "close",
            table.concat(names, ", "),
            why and words.notTake .. ": " .. why or words.notTake,
            colors.dangerText,
        }
    end
    local way = stop == round.stops[1] and self.core.tours:approach(round)
    if not way then
        return { { nil, rows } }
    end
    local road = {}
    for _, row in ipairs(Words.way(self.core.platform, way)) do
        if row.muted then
            road[#road][3] = road[#road][3] .. " " .. row.text
        else
            road[#road + 1] = { "activities", row.text, row.lead or "" }
        end
    end
    return { { texts.reach:format(display(round.name)), road }, { stop.title, rows } }
end

-- What gets done on the way and how much the round is worth, under the map.
local function footOf(self, round)
    local platform, parts = self.core.platform, {}
    parts[1] = #round.stops > 1 and words.stops:format(#round.stops) or nil
    local row = round.meanwhile[1]
    if row then
        local count = addon.QuestTourStops.progress(row.objective)
        local target = row.target and addon.GameNames.npc(row.target, true)
        parts[#parts + 1] = Theme.colored(texts.meanwhile, colors.goldTitle)
            .. " "
            .. display(target or row.mission.name)
            .. (count and " " .. Theme.colored(count, colors.successText) or "")
    end
    local maximum = platform:read(platform.api.UnitXPMax, "player")
    if addon.isInteger(maximum, 1, 100000000) and round.xp > 0 then
        parts[#parts + 1] = Mouse.share(round.xp / maximum)
    end
    if round.done > 0 then
        parts[#parts + 1] = round.done == 1 and texts.doneOne or texts.done:format(round.done)
    end
    return table.concat(parts, "  ·  ")
end

local function drawRound(self, round, zones, zone)
    local sheet, position, tours = self.sheet, 2, self.core.tours
    for index, row in ipairs(zones or {}) do
        position = row.id == zone and index or position
    end
    local top = sheet:head({
        title = display(round.name),
        text = self:reason(round.row, position),
        subject = { map = zone, icon = "quest" },
    })
    self.shown = round.stops[1]
    local names, at = {}, 1
    for index, stop in ipairs(round.stops) do
        names[index] = { stop.number, words.stop:format(stop.number) }
        if stop.number == self.selected then
            self.shown, at = stop, index
        end
    end
    self.round = round
    self.room:SetPoint("TOPLEFT", 0, -top)
    local width, height = sheet.width, sheet.height - top - 12
    local across = math.floor(math.min(width * 0.6, (height - strip) * 1.5))
    self.map:SetPoint("TOPLEFT")
    self:drawMap(round, math.floor(across / zoom), math.floor(across / 1.5 / zoom))
    -- LT and RT go from one to the next.
    for _, mark in ipairs(self.marks) do
        mark:EnableMouse(false)
    end
    Theme.setText(self.foot, footOf(self, round))
    addon.PadFacts.fit(self.foot, self.foot:GetText(), across)
    local side = width - across - between
    local inner = side - 2 * padding
    self.panel:SetSize(side, height)
    self.bar:set(names, at, inner)
    addon.PadFacts.fit(self.name, self.shown and display(self.shown.title) or texts.over, inner)
    local floor = height - padding - Parts.button - 10
    self.facts:write(
        { parts = self.shown and self:stopParts(round, self.shown) or nil },
        padding,
        100,
        inner,
        floor
    )
    local under = tours:under()
    self.guided = under ~= nil and under.zone == zone
    -- Once every stop is done there is only another zone to go to.
    self.ended = self.shown == nil
    local half = math.floor((inner - 10) * 0.6)
    local caption = self.ended and texts.change or self.guided and words.goOn or words.start
    Parts.write(self.core.platform, self.gold, caption)
    self.gold:SetWidth(self.ended and inner or half)
    self.change:SetShown(not self.ended)
    self.change:SetWidth(inner - 10 - half)
end

function Tour:draw()
    local tours = self.core.tours
    tours:look()
    self.sheet:measure()
    if not self.sheet.width then
        return
    end
    local zones, zone = tours:zones(), self:current()
    self.picking = self.picking and zones ~= nil and zones[1] ~= nil
    local round = not self.picking and zone and tours:read(zone) or nil
    local none = not self.picking and (not round or #round.stops == 0 and round.done == 0)
    self.zones.pane:SetShown(self.picking)
    self.sheet.pane:SetShown(not self.picking and not none)
    self.round, self.guided = nil, false
    local message
    if self.picking then
        drawZones(self, zones)
    elseif none then
        message = (not zones or zone and not round) and texts.reading or texts.empty
    else
        drawRound(self, round, zones, zone)
    end
    self.empty:say(message)
end

--- Where the choice begins: on the zone of the round, or on «Guidami».
function Tour:begin()
    return self.picking and self.zones.table.rows[1] or self.gold:IsShown() and self.gold or nil
end

--- What «Altro» offers here.
function Tour:more()
    local more, round = {}, self.round
    if self.picking then
        return { { texts.later, self.postpone, own = true } }
    elseif not round then
        return more
    end
    if self.guided and self.shown == round.stops[1] and addon.QuestTours.skippable(self.shown) then
        more[1] = { words.skip, self.pass }
    end
    if self.guided then
        more[#more + 1] = { texts.stop, self.halt }
    end
    for index, mission in ipairs(round.out or {}) do
        self.put[index] = self.put[index]
            or Parts.hidden(self.frame, function(control)
                self.core.tours:restore(control.quest)
                self.view:refresh(true)
            end)
        self.put[index].quest = mission.id
        more[#more + 1] = { words.restore:format(display(mission.name)), self.put[index] }
    end
    return more
end
