local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors, texts = Theme.colors, L.tours
-- The window of a round while playing: the stop to do now, what to do
-- meanwhile, what comes after and, at the end, what gives too little and where
-- to go next. QuestTours decides what it shows; the arrow goes on by itself, so
-- its only button is "Salta".
local Card = {}
Card.__index = Card
addon.QuestTourCard = Card

local Window, Words, Deeds = addon.GuideWindow, addon.QuestTourWords, addon.QuestTourDeeds
local Details, Sheet = addon.QuestDetails, addon.QuestTourSheet
local PAD, LINE, MAP = 12, 20, 158
-- Below this height a map says nothing.
local LEAST_MAP = 96
-- The width and the height the player may give it, and the width from which it has
-- the map, what comes after and where to hand in. Without a height of the player it is
-- as tall as what it says, up to `tall` and to this share of the screen.
local SIZE = { default = 348, least = 264, most = 680, low = 120, high = 900, wide = 440 }
SIZE.tall, SIZE.share = 600, 0.72
-- In a window lower than what there is to say the parts go in this order, each from
-- its level on; what to do stays.
local LEVELS =
    { later = 1, same = 2, map = 3, how = 4, rows = 5, short = 6, face = 7, quest = 8, foot = 8, last = 8 }
-- From this width on, inside the margins, the figure is at its largest.
local ROOMY = 280
-- What the line of the things that wait and the last one of the preparation take.
local BELOW = 66
local RIDES = {
    flight = "Interface\\Icons\\Ability_Mount_Wyvern_01",
    ship = "Interface\\Icons\\INV_Misc_Spyglass_02",
    zeppelin = "Interface\\Icons\\INV_Misc_Spyglass_02",
    walk = "Interface\\Icons\\INV_Misc_Map_01",
}
-- Quests better left named at most, before "e altre N".
local NAMED = 2
-- Seconds before "Abbandona" takes its confirmation: a second press in a row is
-- not an answer.
Card.pause = 0.5
local display = addon.Widgets.display

function Card.new(ui)
    return setmetatable({ ui = ui, core = ui.core, lines = {} }, Card)
end

function Card:saved()
    local record = self.core.tours:record()
    if not record then
        return nil
    end
    if type(record.questTourCard) ~= "table" then
        record.questTourCard = {}
    end
    return record.questTourCard
end

local function bounded(value, least, most, default)
    return type(value) == "number" and value == value and math.max(least, math.min(most, value)) or default
end

--- The width and the height the player chose; without a height the window is as tall
--- as what it says.
function Card:measures()
    local saved = self:saved() or {}
    return bounded(saved.width, SIZE.least, SIZE.most, SIZE.default),
        bounded(saved.height, SIZE.low, SIZE.high, nil)
end

--- Gives it another size, the one by default without numbers. The left side and the
--- top stay where they are.
function Card:resize(width, height)
    local saved, frame = self:saved(), self.frame
    if not saved then
        return
    end
    local before, tall = self:measures()
    saved.width = width and bounded(math.floor(width + 0.5), SIZE.least, SIZE.most) or nil
    if height or not width then
        saved.height = height and bounded(math.floor(height + 0.5), SIZE.low, SIZE.high) or nil
    end
    local now, limit = self:measures()
    if now == before and limit == tall then
        return
    end
    local left, top = frame:GetLeft(), frame:GetTop()
    local cx, cy = UIParent:GetCenter()
    local across, down = UIParent:GetWidth(), UIParent:GetHeight()
    if left and top and cx and across > 0 and down > 0 then
        saved.x = math.max(-0.5, math.min(0.5, (left + now / 2 - cx) / across))
        saved.y = math.max(-0.5, math.min(0.5, (top - cy) / down))
    end
    self.drawn = nil
    self:tick()
end

local function build(self)
    local tours = self.core.tours
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:SetFrameStrata("MEDIUM")
    Theme.solid(frame)
    frame:SetWidth(SIZE.default)
    Window.ground(frame)
    local header = Window.addHeader(frame, {
        icon = "quest",
        move = texts.move,
        closeTip = texts.close,
        close = function()
            tours:stop()
            self:close()
        end,
        collapseTip = texts.collapse,
        collapse = function()
            local saved = self:saved()
            if saved then
                saved.small = not saved.small or nil
                self.drawn = nil
                self:tick()
            end
        end,
    })
    Window.setBadge(frame, false)
    -- The zone behind the name, under the shade of the header.
    frame.headerGround:Hide()
    local cut = CreateFrame("Frame", nil, frame)
    cut:SetAllPoints(header)
    cut:SetClipsChildren(true)
    cut:SetFrameLevel(math.max(0, (header:GetFrameLevel() or 1) - 1))
    frame.zone = CreateFrame("Frame", nil, cut)
    frame.zone:SetPoint("CENTER")
    frame.tiles = {}
    frame.brief = CreateFrame("Frame", nil, header)
    frame.brief:SetAllPoints()
    frame.brief.verb = Theme.text(frame.brief, "label", colors.successText)
    frame.brief.verb:SetPoint("TOPLEFT", 11, -6)
    frame.brief.title = Theme.text(frame.brief, "body", colors.text)
    frame.brief.title:SetPoint("TOPLEFT", 11, -19)
    frame.brief.title:SetJustifyH("LEFT")
    frame.brief.title:SetWordWrap(false)
    Window.addStep(frame)
    Window.addMap(frame)
    self.sheet = Sheet.new(frame)
    Window.addGrip(frame, {
        tip = texts.resize,
        lines = texts.resizeTip,
        start = function()
            return frame:GetWidth(), frame:GetHeight()
        end,
        change = function(width, height)
            self:resize(width, height)
        end,
        reset = function()
            self:resize(nil)
        end,
    })
    frame.place = Window.movable(frame, header, {
        saved = function()
            return self:saved()
        end,
        x = 0.34,
        y = 0.2,
    })
    local function button(caption, action)
        local control = Theme.button(frame, caption, 120, 26, action, true)
        Theme.buttonFont(control, "meta")
        return control
    end
    frame.skip = button(texts.skip, function()
        tours:skip()
        self:tick()
    end)
    Theme.hint(frame.skip, texts.skip, { texts.skipTip })
    frame.abandon = button(texts.abandon, function()
        self:answer()
    end)
    frame.keep = button(texts.keep, function()
        local state = self.state
        if self.asked then
            self.asked = nil
        elseif state and state.mission then
            tours:keep(state.mission.id)
        end
        self.drawn = nil
        self:tick()
    end)
    Theme.hint(frame.keep, texts.keep, { texts.keepTip })
    frame.go = button("", function()
        local state = self.state
        if state and state.row then
            tours:start(state.row.id)
            self:tick()
        end
    end)
    frame.other = button(texts.other, function()
        self.ui:openFromOutside("rewardExperience", { kind = "zones" })
    end)
    frame:Hide()
    self.frame = frame
    return frame
end

function Card:small()
    local saved = self:saved()
    return saved ~= nil and saved.small == true
end

-- "Abbandona" asks first, in the window itself, and says what goes with it.
function Card:answer()
    local state, tours = self.state, self.core.tours
    local mission = state and state.mission
    if not mission then
        return
    end
    if self.asked ~= mission.id then
        self.asked, self.items = mission.id, tours:lost(mission.id)
        self.askedAt = self.core.platform:time()
        -- The joystick goes to the button that keeps it (GamepadPage.read).
        self.frame.begin = self.frame.keep
    elseif (self.core.platform:time() or 0) - (self.askedAt or 0) < Card.pause then
        return
    else
        self.asked = nil
        local done, message = tours:drop(mission)
        addon.Widgets.printLine(message)
        if not done and not self.core.platform:inCombat() then
            tours:keep(mission.id)
        end
    end
    self.drawn = nil
    self:tick()
end

-- Draws the content within the height the player chose, or as tall as it is without one.
-- `paint(level, map)` places the parts left at that level, with the map no taller than
-- `map`, and returns the height reached and that of a map that may be made smaller.
-- First the map shrinks, then the parts go.
local function fit(ceiling, paint)
    local height, map = paint(0)
    for level = 1, LEVELS.last do
        local left = ceiling and height > ceiling and map and map - (height - ceiling)
        if left and left >= LEAST_MAP then
            height = paint(level - 1, left)
        end
        if not ceiling or height <= ceiling + 2 then
            break
        end
        height, map = paint(level)
    end
    return height
end

-- Drawing -----------------------------------------------------------------------

-- A line of the window: a word in gold, the text and a count.
local function lineOf(self, index)
    local line = self.lines[index]
    if not line then
        local frame = self.frame
        line = {
            sign = frame:CreateTexture(nil, "ARTWORK"),
            lead = Theme.text(frame, "body", colors.goldTitle),
            text = Theme.text(frame, "body", colors.text),
        }
        line.sign:SetSize(16, 16)
        line.lead:SetWordWrap(false)
        line.text:SetWordWrap(false)
        self.lines[index] = line
    end
    return line
end

-- Adds a line at `y`: { sign?, lead?, leadColor?, text, color?, title? }.
local function add(self, y, data)
    self.used = self.used + 1
    local line, frame, x = lineOf(self, self.used), self.frame, self.left
    line.sign:SetShown(data.sign ~= nil)
    if data.sign then
        line.sign:SetTexture(data.sign)
        line.sign:ClearAllPoints()
        line.sign:SetPoint("TOPLEFT", frame, "TOPLEFT", x - 2, -y - 1)
        x = x + 18
    end
    line.lead:SetShown(data.lead ~= nil)
    if data.lead then
        Theme.setText(line.lead, data.lead)
        line.lead:SetTextColor(unpack(data.leadColor or colors.goldTitle))
        line.lead:ClearAllPoints()
        line.lead:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -y - 2)
        x = x + math.ceil(Theme.textWidth(line.lead, 7)) + 7
    end
    local room = math.max(20, self.left + self.inner - x)
    line.text:SetTextColor(unpack(data.color or colors.text))
    line.text:ClearAllPoints()
    line.text:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -y - (data.title and 0 or 2))
    line.text:SetWidth(room)
    Theme.fitText(line.text, data.text, data.title and "panel" or "body", room)
    line.text:Show()
    return y + (data.title and LINE + 4 or LINE)
end

-- What to do, large: { subject, verb, title, aim?, how?, have?, need?, bank? }. In a low
-- window what is wanted of the enemies is only its picture, before the action, and what
-- the bank has is in the bar.
local function hero(self, y, data)
    local sheet, short = self.sheet, self.level >= LEVELS.short
    local size = self.level >= LEVELS.face and 40 or (short or self.inner < ROOMY) and 72 or 88
    local x = self.left + size + 11
    local width = self.inner - size - 11
    sheet:face(self.left, y, size, data.subject)
    local aside = short and data.aim and sheet:mark(x, y - 1, data.aim.item) or 0
    local bottom = sheet:text(x + aside, y - 1, width - aside, data.verb, "body", colors.successText) + 1
    bottom = sheet:text(x, bottom, width, data.title, "rail", colors.text)
    if data.aim and not short then
        bottom = sheet:aim(x, bottom + 4, width, data.aim.item, data.aim.text) + 1
    end
    if data.how and self.level < LEVELS.how then
        bottom = sheet:text(x, bottom + 3, width, data.how, "meta", colors.secondary)
    end
    local counted = data.need and data.need > 1
    if counted then
        bottom = sheet:bar(x, bottom + 6, width, data.have or 0, data.need, short and data.bank or nil)
    end
    if data.bank and not (short and counted) then
        bottom = sheet:text(x, bottom + 5, width, data.bank, "meta", colors.goldTitle)
    end
    return math.max(bottom, y + size)
end

-- What comes next and "Salta", on the last line.
local function foot(self, y, text, skips)
    local sheet, inner = self.sheet, self.inner
    if (text or skips) and self.level < LEVELS.short then
        y = sheet:rule(self.left, y + 1, inner) + 8
    end
    if text and self.level < LEVELS.foot then
        sheet:pair(self.left, y + 3, inner - (skips and 86 or 0), texts.next, text)
    elseif not skips then
        return y
    end
    return skips and sheet:foot(self.left, y, inner, self.frame.skip) or y + 21
end

local draw = {}

-- What is said of a thing to have before leaving.
local function preparedNote(row)
    local words = texts.prepare
    if row.state == "bank" then
        return words.inBank
    elseif row.state == "have" then
        return row.some and words.some:format(row.have) or words.have
    elseif row.state == "own" then
        return words.owned
    end
    if row.state == "buy" then
        return (row.price and "" or words.unpriced .. ". ") .. words.mail
    end
    local held = row.have + row.bank
    local parts = { held > 0 and words.some:format(held) or words.missing, row.how }
    if not row.price then
        parts[#parts + 1] = row.how and words.orAuction or words.unpriced
    end
    return table.concat(parts, ". ")
end

-- One thing to have before leaving, in its box; who lacks it says how to have it.
local function prepared(self, y, row)
    local words, missing = texts.prepare, row.state == "missing"
    local settled = row.state == "have" or row.state == "own"
    local count, name = row.state == "bank" and row.take or row.left, display(row.name or "")
    local one, some = words.take, words.takeSome
    if missing then
        one, some = words.get, words.getSome
    elseif row.state == "buy" then
        one, some = words.buy, words.buySome
    end
    local function choose(way, text, tip, gold)
        return {
            text = text,
            tip = tip,
            gold = gold,
            action = function()
                self.core.tours:choose(row.item, way)
                self:tick()
            end,
        }
    end
    local priced = not settled and row.price
    return self.sheet:row(self.left, y, self.inner, {
        subject = { item = row.item },
        title = settled and name or count and count > 1 and some:format(count, name) or one:format(name),
        note = preparedNote(row),
        quest = self.level < LEVELS.quest and row.mission.name or nil,
        count = priced and self.core.prices:money(row.price) or nil,
        aside = priced and words.each:format(self.core.prices.when(row.age)) or nil,
        color = settled and colors.muted or nil,
        buttons = missing and {
            choose("buy", words.choose, words.chooseTip, true),
            choose("own", words.own, words.ownTip),
        } or nil,
    })
end

-- What is to be had before leaving: the bank, then what can be bought. As many things
-- as the window has room for: the others come as these are taken or answered.
function draw.prepare(self, state, y)
    local words, sheet, pack = texts.prepare, self.sheet, state.pack
    local x, width = self.left, self.inner
    y = sheet:text(x, y, width, words.lead, "body", colors.successText) + 1
    local first = pack.rows[1].state
    y = sheet:text(
        x,
        y,
        width,
        words[first == "buy" and "auction" or first == "bank" and "bank" or "shop"],
        "rail"
    )
    local place = pack.place
    if place and self.level < LEVELS.how then
        y = sheet:text(
            x,
            y + 2,
            width,
            words.where:format(addon.GameNames.npc(place.npc), place.place),
            "meta",
            colors.secondary
        )
    end
    y = y + 9
    local waiting = 0
    for index, row in ipairs(pack.rows) do
        local settled = row.state == "have" or row.state == "own"
        if waiting > 0 then
            waiting = waiting + (settled and 0 or 1)
        elseif not settled or self.level < LEVELS.same then
            local bottom = prepared(self, y, row) + 6
            if index > 1 and bottom + BELOW > self.limit then
                sheet:back("row")
                if settled then
                    break
                end
                waiting = 1
            else
                y = bottom
            end
        end
    end
    if waiting > 0 then
        local text = waiting == 1 and words.moreOne or words.moreMany:format(waiting)
        y = sheet:text(x + 1, y, width, text, "meta", colors.secondary) + 5
    end
    -- Beside a bank in the zone itself there is nowhere to go.
    local there = pack.passing and not state.way
    local after = there and display(state.stop.title) or texts.reach:format(display(state.round.name))
    return foot(self, y + 3, after, true)
end

-- Out of the zone: what to take to get there, then the stop that waits.
function draw.travel(self, state, y)
    local platform = self.core.platform
    local name = addon.NameCatalog.zoneName(platform, state.zone) or state.round.name
    local rows = Words.way(platform, state.way)
    local leg = state.way.legs and state.way.legs[1]
    local after = {}
    for index = 2, #rows do
        after[#after + 1] = (rows[index].lead and rows[index].lead .. " " or "") .. rows[index].text
    end
    y = hero(self, y, {
        subject = { sign = RIDES[state.way.flying and "flight" or leg and leg.kind] or RIDES.walk },
        verb = texts.reach:format(display(name)),
        title = (rows[1].lead and rows[1].lead .. " " or "") .. rows[1].text,
        how = after[1] and table.concat(after, "\n") or nil,
    })
    return foot(self, y + 10, display(state.stop.title), state.stop.zone ~= nil)
end

local function subject(deed)
    return { npc = deed.npc, item = deed.item, level = deed.level, elite = deed.elite }
end

-- How it is done, or the level of who is killed, and whether it is an elite.
local function noteOf(deed)
    local note = deed.how or deed.level and texts.levels:format(deed.level) or nil
    return note and deed.elite and texts.elite:format(note) or note
end

local function rowOf(self, y, deed)
    local note, bank = noteOf(deed), Deeds.bank(self.core, deed)
    return self.sheet:row(self.left, y, self.inner, {
        subject = deed.act == "collect" and { item = deed.item } or subject(deed),
        title = Deeds.line(deed),
        note = note and bank and note .. "\n" .. bank or note or bank,
        quest = self.level < LEVELS.quest and deed.mission.name or nil,
        count = Deeds.count(deed),
    }) + 6
end

-- A title and the rows under it, `most` at the most.
local function group(self, y, title, deeds, most)
    if not deeds[1] then
        return y
    end
    y = self.sheet:text(self.left + 1, y + 2, self.inner, title, "meta", colors.muted) + 5
    for index = 1, math.min(most, #deeds) do
        y = rowOf(self, y, deeds[index])
    end
    return y
end

-- The map of where it is done, as tall as it may be.
local function map(self, y, state, deed, x, width, height)
    local stop, zone = state.stop, state.stop.zone or state.round.zone
    local place = { map = zone, x = stop.x, y = stop.y, area = deed and deed.spot }
    local drawn = Window.drawMap(self.frame, self.core.platform, place, stop.title, width, height)
    self.frame.band:SetShown(drawn)
    if not drawn then
        return y
    end
    self.frame.band:ClearAllPoints()
    self.frame.band:SetPoint("TOPLEFT", self.frame, "TOPLEFT", x, -y)
    return y + height
end

-- What to do in the field.
local function work(self, state, y, height)
    local platform, sheet, round = self.core.platform, self.sheet, state.round
    local deeds = Deeds.at(platform, round, state.stop)
    local deed = deeds.now[1]
    local x, width = self.left, self.inner
    y = hero(self, y, {
        subject = subject(deed),
        verb = Deeds.verb(deed),
        title = display(deed.name or state.stop.title),
        aim = Deeds.aim(deed),
        how = deed.how,
        have = deed.have,
        need = deed.need,
        bank = Deeds.bank(self.core, deed),
    }) + 7
    if self.level < LEVELS.quest then
        y = sheet:quest(x + 1, y, width, deed.mission.name) + 7
    end
    local drawn
    if self.wide and not self.beside and self.level < LEVELS.map then
        local before = y
        y = map(self, y, state, deed, x, width, height or MAP)
        drawn = y > before and (height or MAP) or nil
        y = y + (drawn and 8 or 0)
    end
    local details = Details.read(deed.quest)
    for index, step in ipairs(self.level < LEVELS.how and details.steps or {}) do
        y = sheet:step(x + 1, y, width, index, step) + 5
    end
    local warned = details.warnings[1]
    local danger = details.danger
    if not warned and danger then
        warned = texts.danger:format(addon.GameNames.npc(danger.name, true), danger.level or "")
    end
    if warned then
        y = sheet:warning(x, y, width, warned) + 7
    end
    local more = #deeds.now - 1
    if more > 0 and self.level >= LEVELS.rows then
        local words = more == 1 and texts.moreOne or texts.moreMany
        y = sheet:text(x + 1, y, width, words:format(more), "meta", colors.secondary) + 5
    else
        for index = 2, math.min(4, #deeds.now) do
            y = rowOf(self, y, deeds.now[index])
        end
    end
    if self.level < LEVELS.same then
        y = group(self, y, texts.same, deeds.same, 3)
        y = group(self, y, texts.whileThere, Deeds.meanwhile(platform, round), self.wide and 2 or 1)
    end
    if self.wide and self.level < LEVELS.later then
        y = group(self, y, texts.afterwards, deeds.later, 2)
        local taker = addon.QuestPlaces.finish(deed.quest)
        if taker and taker.npc and taker.map then
            local place = addon.NameCatalog.zoneName(platform, taker.map) or ""
            y = sheet:pair(
                x + 1,
                y,
                width,
                texts.hand,
                texts.handIn:format(
                    addon.GameNames.npc(taker.npc),
                    place,
                    addon.grouped(deed.mission.xp or 0)
                )
            ) + 3
        end
    end
    return y, drawn
end

-- Who to talk to, and for which quests.
local function people(self, state, y)
    local stop, round, sheet = state.stop, state.round, self.sheet
    local hands, takes, hidden = false, false, nil
    for _, line in ipairs(stop.lines) do
        hands, takes = hands or line.kind == "hand", takes or line.kind == "take"
    end
    for _, task in ipairs(stop.tasks) do
        hidden = hidden or addon.QuestLead.hidden(task.kind == "take" and task.quest or nil, task.npc)
    end
    y = hero(self, y, {
        subject = { npc = Deeds.person(stop) },
        verb = hands and not takes and texts.handTo or texts.talk,
        title = display(stop.title),
        how = hidden and hidden:gsub("^%l", string.upper) or nil,
    }) + 8
    for _, row in ipairs(Words.words(stop, 5)) do
        y = add(self, y, {
            sign = row.sign,
            lead = row.lead,
            leadColor = colors.muted,
            text = row.text,
        })
    end
    local refused = Words.refusedAt(round, stop)
    if #refused > 0 and self.level >= LEVELS.how then
        y = sheet:warning(self.left, y + 4, self.inner, texts.notTakeMany:format(#refused)) + 4
    elseif #refused > 0 then
        y = add(self, y + 4, { text = texts.notTake, color = colors.dangerText })
        for index, mission in ipairs(refused) do
            if index > NAMED and #refused > NAMED + 1 then
                y = add(self, y, { text = texts.others:format(#refused - NAMED), color = colors.muted })
                break
            end
            y = add(self, y, {
                lead = "×",
                leadColor = colors.dangerText,
                text = ("%s  %s"):format(
                    display(mission.name),
                    Theme.colored(Words.reason(self.core.platform, mission) or "", colors.muted)
                ),
            })
        end
    end
    return y + 3
end

function draw.stop(self, state, y, height)
    local stop, round = state.stop, state.round
    local field, drawn = false, nil
    for _, task in ipairs(stop.tasks) do
        field = field or task.kind == "work"
    end
    if field then
        y, drawn = work(self, state, y, height)
    else
        y = people(self, state, y)
    end
    local piece, number, here = Words.prize(round, stop)
    if piece and self.level < LEVELS.same then
        local name = Theme.colored(display(piece.name), Theme.qualityColor(Theme.itemQuality(piece.id)))
        y = self.sheet:pair(
            self.left + 1,
            y,
            self.inner,
            texts.reward,
            here and name or texts.rewardAt:format(name, number)
        ) + 3
    end
    local news = self.core.tours:news()
    if news then
        y = self.sheet:text(
            self.left + 1,
            y,
            self.inner,
            texts.added:format(display(news)),
            "meta",
            colors.successText
        ) + 5
    end
    local following = state.following
    local skips = addon.QuestTours.skippable(stop)
    return foot(self, y + 2, following and display(Deeds.title(following)) or nil, skips), drawn
end

function draw.leave(self, state, y)
    local mission, frame = state.mission, self.frame
    local asking = self.asked == mission.id
    if asking then
        y = add(self, y, { text = texts.confirm:format(display(mission.name)), title = true })
        y = add(self, y, {
            text = self.items and self.items[1] and texts.confirmItems:format(table.concat(self.items, ", "))
                or texts.confirmNone,
            color = colors.secondary,
        })
    else
        local worth = math.floor((mission.share or 0) * 100 + 0.5)
        y = add(
            self,
            y,
            { text = state.count > 1 and texts.leaveTitle or texts.leaveOne, color = colors.muted }
        )
        y = add(self, y, { text = display(mission.name), title = true })
        y = add(self, y, {
            text = texts.leaveXP:format(worth, addon.grouped(mission.xp), addon.grouped(mission.full)),
        })
        local part = math.floor((mission.part or 0) * 100 + 0.5)
        y = add(self, y, {
            text = part > 0 and texts.leavePart:format(part) or texts.leaveNone,
            color = colors.secondary,
        })
    end
    Window.placeStep(frame, self.top, y + 4, colors.danger)
    y = y + 12
    if state.following and not asking then
        y = add(
            self,
            y,
            { lead = texts.next, text = display(state.following.name), color = colors.secondary }
        )
    end
    Theme.setText(frame.keep, asking and L.eventKeep or texts.keep)
    y = Window.placeActions(frame, { frame.abandon, frame.keep }, PAD, y + 4, self.inner)
    Theme.styleButton(frame.abandon, "red", true)
    return y
end

function draw.next(self, state, y)
    local row, frame = state.row, self.frame
    local same = row.id == state.round.zone
    local name = display(row.name)
    y = add(self, y, { text = texts.over, color = colors.muted })
    y = add(self, y, { text = (same and texts.again or texts.now):format(name), title = true })
    y = add(self, y, { text = Words.counts(row) })
    Window.placeStep(frame, self.top, y + 4, colors.success)
    Theme.setText(frame.go, same and texts.goOn or texts.go:format(name))
    return Window.placeActions(frame, { frame.go, frame.other }, PAD, y + 14, self.inner, frame.go)
end

function draw.wait(self, _, y)
    y = add(self, y, { text = texts.over, title = true })
    y = add(self, y, { text = texts.wait, color = colors.secondary })
    Window.placeStep(self.frame, self.top, y + 4, colors.success)
    return y + 4
end

function draw.over(self, _, y)
    y = add(self, y, { text = texts.over, title = true })
    y = add(self, y, { text = texts.overText, color = colors.secondary })
    y = add(self, y, { text = texts.overGroup, color = colors.secondary })
    Window.placeStep(self.frame, self.top, y + 4, colors.success)
    return y + 4
end

-- What the window says, as text: drawn again only when it is another one.
local function sign(self, state)
    return table.concat({
        state.kind,
        self.core.tours.version,
        tostring(self.core.tours:news()),
        tostring(self.asked),
        tostring(self:small()),
        state.mission and state.mission.id or state.row and state.row.id or "",
        state.count or "",
        state.way and (state.way.flying and "flying" or state.way.id) or "",
        state.pack and state.pack.sign or "",
    }, "|")
end

function Card:close()
    self.drawn, self.asked = nil, nil
    if self.frame then
        self.frame:Hide()
    end
end

function Card:show(state)
    local frame = self.frame or build(self)
    -- The joystick begins on the first answer, not on "Salta": once, then it stays where
    -- the player is.
    local begins = state.kind == "prepare" and (self.shown ~= "prepare" or frame.begin ~= nil)
    self.state, self.shown = state, state.kind
    if state.kind ~= "leave" or state.mission.id ~= self.asked then
        self.asked, frame.begin = nil, state.kind == "prepare" and frame.begin or nil
    end
    local said = sign(self, state)
    if self.drawn == said and frame:IsShown() then
        return
    end
    self.drawn = said
    local round, small = state.round, self:small()
    local width, ceiling = self:measures()
    self.limit = ceiling or math.min(SIZE.tall, (UIParent:GetHeight() or 0) * SIZE.share)
    frame:SetWidth(width)
    if small then
        frame.grip:Hide()
        self:shrink(state, width)
        return
    end
    frame.grip:Show()
    Theme.setText(frame.heading, display(round.name))
    local stop = state.stop
    local passing = state.pack and state.pack.passing
    local count = state.kind == "prepare" and (passing and texts.prepare.passing or texts.prepare.count)
        or stop and stop.number and texts.of:format(stop.number, round.total)
        or ""
    Theme.setText(frame.count, count)
    frame.brief:Hide()
    frame.zone:Show()
    if frame.collapse.icon then
        frame.collapse.icon:SetRotation(math.pi)
    end
    frame.zone:SetSize(width - 2, Window.header)
    addon.Art.drawMap(frame.zone, self.core.platform, round.zone, width - 2, Window.header, frame.tiles, 0.9)
    local counted = stop and stop.number
    -- One piece for each stop, while they can be told apart.
    Window.setProgress(
        frame,
        counted and round.done or 1,
        counted and round.total or 1,
        width,
        not counted or round.total > 24,
        true
    )
    self.top = Window.header + Window.progress + 1
    -- A low and wide window has the map on the left of the words.
    self.wide = width >= SIZE.wide
    self.beside = self.wide and ceiling ~= nil and Window.beside(width, ceiling) and ceiling < width * 0.7
    Theme.hint(frame.skip, texts.skip, {
        passing and texts.prepare.stayTip
            or state.kind == "prepare" and texts.prepare.skipTip
            or texts.skipTip,
    })
    local bottom = fit(self.limit, function(level, height)
        for _, control in ipairs({ frame.skip, frame.abandon, frame.keep, frame.go, frame.other }) do
            control:Hide()
        end
        frame.step:Hide()
        frame.strip:Hide()
        frame.band:Hide()
        self.level, self.used = level, 0
        self.left, self.inner = PAD, width - 2 * PAD
        self.sheet:start()
        local top = self.top + 11
        local aside = self.beside and state.kind == "stop" and level < LEVELS.quest
        if aside then
            local across = math.floor(self.inner * 0.42)
            local deed = self:spot(state)
            local tall = math.max(LEAST_MAP, ceiling - top - PAD)
            if map(self, top, state, deed, PAD, across, tall) > top then
                self.left, self.inner = PAD + across + 11, self.inner - across - 11
            end
        end
        local reached, drawn = draw[state.kind](self, state, top, height)
        self.sheet:finish()
        return reached + PAD, drawn
    end)
    if self.beside and frame.band:IsShown() then
        bottom = math.max(bottom, ceiling)
    end
    for index = self.used + 1, #self.lines do
        for _, region in pairs(self.lines[index]) do
            region:Hide()
        end
    end
    if state.kind == "prepare" then
        frame.begin = begins and self.sheet:answer() or nil
    end
    frame:SetHeight(bottom)
    frame.place()
    frame:Show()
end

-- What the map shows, without drawing the words.
function Card:spot(state)
    for _, task in ipairs(state.stop.tasks) do
        if task.kind == "work" then
            return Deeds.at(self.core.platform, state.round, state.stop).now[1]
        end
    end
end

-- Reduced to its header: what to do now and how many are left.
function Card:shrink(state, width)
    local frame, round = self.frame, state.round
    local verb, title, count = texts.over, round.name, nil
    local have, need
    if state.kind == "prepare" then
        verb = texts.prepare.lead
        title = state.pack.passing and texts.prepare.bank or texts.prepare.count
    elseif state.kind == "travel" then
        local row = Words.way(self.core.platform, state.way)[1]
        verb, title = texts.reach:format(round.name), (row.lead and row.lead .. " " or "") .. row.text
    elseif state.kind == "stop" then
        local deed = self:spot(state)
        verb = deed and Deeds.verb(deed) or texts.talk
        title = deed and deed.name or state.stop.title
        count = deed and Deeds.count(deed)
        have, need = deed and deed.have, deed and deed.need
    elseif state.kind == "leave" then
        verb, title = texts.leaveOne, state.mission.name
    end
    for _, region in ipairs({ frame.skip, frame.abandon, frame.keep, frame.go, frame.other, frame.step }) do
        region:Hide()
    end
    frame.strip:Hide()
    frame.band:Hide()
    frame.zone:Hide()
    self.sheet:start()
    self.sheet:finish()
    for _, line in ipairs(self.lines) do
        for _, region in pairs(line) do
            region:Hide()
        end
    end
    Theme.setText(frame.heading, "")
    Theme.setText(frame.count, count or "")
    frame.brief:Show()
    Theme.setText(frame.brief.verb, display(verb))
    frame.brief.title:SetWidth(width - 130)
    Theme.fitText(frame.brief.title, display(title), "body", width - 130)
    if frame.collapse.icon then
        frame.collapse.icon:SetRotation(0)
    end
    Window.setProgress(frame, have or round.done or 0, need or math.max(1, round.total or 1), width, true)
    frame:SetHeight(Window.header + Window.progress + 2)
    frame.place()
    frame:Show()
end

--- Every half second while Viperium runs.
function Card:tick()
    local state = self.core.tours:tick()
    if state then
        self:show(state)
    else
        self:close()
    end
end
