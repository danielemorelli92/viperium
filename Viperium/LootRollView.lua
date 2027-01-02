local _, addon = ...
-- The window of a roll, over the game: the piece shown, Need, Greed and Pass,
-- the wait for the server, the die, how it goes and who wins. Who takes no part
-- sees a strip. LootNight has the facts, this only shows them: `View.state` says
-- which of its faces.
local L, Theme, Kit = addon.L, addon.Theme, addon.LootKit
local texts, colors = L.lootNight, Kit.colors
local View = {}
View.__index = View
addon.LootRollView = View

local width, base, medalSize, start = 352, 276, 104, 122
local ends = { won = 25, lost = 12, strip = 6, gave = 3 } -- seconds the end stays in sight
local stripWidth, stripHeight = 420, 72
local most = 5 -- names in the ranking

function View.new(desk)
    return setmetatable({ desk = desk, core = desk.core, night = desk.core.lootNight }, View)
end

local function choiceName(key)
    local name = _G[({ N = "NEED", G = "GREED", P = "PASS" })[key]]
    return type(name) == "string" and name ~= "" and name or texts.choices[key]
end
View.choiceName = choiceName

-- Which face --------------------------------------------------------------------------

--- What the window shows now, nil for nothing: "coming", "choose", "sent",
--- "lost", "die", "rank", "gone", "end", or "strip" for who only waits.
function View:state(now)
    local night = self.night
    local roll, outcome, mine = night.roll or night.outcome and night.outcome.roll, night.outcome, night.mine
    if not roll then
        return nil
    end
    local plays, person = night:playing()
    local gives = night:gives()
    if plays and person.choice == "P" and not person.value and not gives then
        plays = false
    end
    if not plays and not gives then
        return "strip"
    elseif roll.phase == "shown" then
        return "coming"
    end
    if plays and mine and mine.choice ~= "P" and mine.shown then
        local age = now - mine.shown
        -- With a hidden number the die only rolls: the lines are in the ranking.
        if person.value and age < addon.LootDie.lasts or mine.hidden and age < addon.LootDie.rolls then
            return "die"
        end
    end
    if roll.phase == "done" and outcome then
        return "end"
    elseif plays and not person.value and not (mine and (mine.hidden or mine.choice == "P")) then
        local late = roll.phase ~= "open" and roll.endsAt and now > roll.endsAt
        if mine then
            return night:canPress() and "lost" or "sent"
        elseif not late or night.wait and night.wait.guid == self.core.character then
            return "choose"
        end
    end
    local wait = night.wait
    if
        gives
        and roll.phase == "waiting"
        and wait
        and wait.reason == "gone"
        and self.waitsFor ~= wait.guid
    then
        return "gone"
    end
    return "rank"
end

--- What the player reads at the end: "won", "lost" or nothing, for who took part.
local function result(night, guid)
    local outcome = night.outcome
    local plays, person = night:playing()
    if not outcome or outcome.code ~= "W" then
        return nil
    end
    for _, winner in ipairs(outcome.winners) do
        if winner == guid then
            return "won"
        end
    end
    return plays and person.value and "lost" or nil
end

-- The window -------------------------------------------------------------------------------

local function numeral(parent, size)
    local text = Kit.text(parent, size, colors.title)
    if text.SetFont then
        text:SetFont(Theme.fonts.body, size, "THICKOUTLINE")
    end
    return text
end

local function buildRow(panel, index)
    local row = CreateFrame("Frame", nil, panel)
    row:SetHeight(28)
    row:SetPoint("LEFT", 34, 0)
    row:SetPoint("RIGHT", -34, 0)
    if index == 1 then
        row.band = Kit.band(row)
    end
    row.own = Theme.rectangle(row, Theme.hex("#D9AE5F", 0.1), "BACKGROUND")
    row.own:SetAllPoints()
    Theme.roundFill(row.own)
    row.name = Kit.text(row, 15, colors.text, "LEFT")
    row.name:SetPoint("LEFT", 18, 0)
    row.name:SetPoint("RIGHT", -100, 0)
    row.name:SetWordWrap(false)
    row.value = Kit.text(row, 15, colors.text, "RIGHT")
    row.value:SetPoint("RIGHT", -18, 0)
    return row
end

-- The wait for the server: the die still, and points that run around it.
local function waitSign(panel)
    local wait = CreateFrame("Frame", nil, panel)
    wait:SetSize(96, 96)
    Kit.sign(wait, "N", 96):SetPoint("CENTER")
    local points, angle = {}, 0
    for index = 1, 10 do
        points[index] = Theme.disc(wait, 9 - index * 0.6, colors.title, "OVERLAY")
        points[index]:SetAlpha(1.05 - index * 0.1)
    end
    local function turn(_, elapsed)
        angle = angle + (elapsed or 0) * 4
        for index, point in ipairs(points) do
            local at = angle - index * 0.2
            point:ClearAllPoints()
            point:SetPoint("CENTER", wait, "CENTER", math.sin(at) * 60, math.cos(at) * 60)
        end
    end
    wait:SetScript("OnUpdate", turn)
    turn(nil, 0)
    return wait
end

-- What comes and goes: every part is placed again at each drawing.
local function buildParts(self, panel)
    local parts = {}
    self.parts, self.rows = parts, {}
    local function part(key, region)
        parts[key] = region
        region:Hide()
        return region
    end
    local function acts(name)
        return function()
            self:act(name)
        end
    end
    local glow = part("glow", Kit.sign(panel, "glow", 150, "BORDER"))
    glow:SetVertexColor(1, 0.83, 0.5)
    glow:SetAlpha(0.3)
    part("count", numeral(panel, 58))
    for _, key in ipairs({ "N", "G", "P" }) do
        part(
            key,
            Kit.choice(panel, key, ({ N = 92, G = 70, P = 52 })[key], function()
                self.night:press(key)
                self:draw()
            end)
        )
    end
    part("main", Kit.button(panel, "primary", 44, 17, acts("main")))
    part("quiet", Kit.quiet(panel, 14, colors.soft, acts("quiet")))
    part(
        "more",
        Kit.quiet(panel, 13, colors.soft, function()
            self:toggleMenu()
        end)
    )
    part("note", Kit.text(panel, 14, colors.title)):SetWidth(width - 44)
    part("note2", Kit.text(panel, 12, colors.soft)):SetWidth(width - 44)
    for index = 1, 2 do
        part("tie" .. index, numeral(panel, 44))
        part("tieName" .. index, Kit.text(panel, 13))
    end
    for index = 1, most do
        self.rows[index] = part("row" .. index, buildRow(panel, index))
    end
    part("wait", waitSign(panel))
    self.die = addon.LootDie.new(panel)
    parts.die = self.die
    self.die:SetPoint("CENTER", panel, "TOP", 0, -186)
end

local function build(self)
    local frame = Kit.window(width, medalSize, function()
        self:dismiss()
    end)
    local panel = frame.panel
    frame:Hide()
    self.frame = frame
    self.place = addon.GuideWindow.movable(frame, panel, {
        saved = function(create)
            return self.desk:saved("roll", create)
        end,
        x = 0,
        y = 0.36,
    })
    frame.name = Kit.text(panel, 18, colors.title)
    frame.name:SetPoint("TOPLEFT", 24, -58)
    frame.name:SetPoint("TOPRIGHT", -24, -58)
    frame.name:SetWordWrap(false)
    frame.about = Kit.text(panel, 13, colors.soft)
    frame.about:SetPoint("TOPLEFT", 24, -84)
    frame.about:SetPoint("TOPRIGHT", -24, -84)
    frame.about:SetHeight(32)
    frame.about:SetJustifyV("TOP")
    buildParts(self, panel)
    self:buildMenu()
    self:buildStrip()
    frame:SetScript("OnUpdate", function(_, elapsed)
        self:pass(elapsed)
    end)
end

function View:buildStrip()
    local strip = Kit.window(stripWidth, nil, function()
        self:dismiss()
    end)
    strip:SetHeight(stripHeight)
    strip.close:ClearAllPoints()
    strip.close:SetPoint("RIGHT", -12, 0)
    strip:Hide()
    self.strip = strip
    self.stripPlace = addon.GuideWindow.movable(strip, strip.panel, {
        saved = function(create)
            return self.desk:saved("roll", create)
        end,
        x = 0,
        y = 0.36,
    })
    strip.medal = Kit.medal(strip.panel, 54, true)
    strip.medal:SetPoint("LEFT", 14, 0)
    strip.title = Kit.text(strip.panel, 14, colors.text, "LEFT")
    strip.title:SetPoint("TOPLEFT", 78, -17)
    strip.title:SetPoint("RIGHT", -72, 0)
    strip.title:SetWordWrap(false)
    strip.note = Kit.text(strip.panel, 12, colors.soft, "LEFT")
    strip.note:SetPoint("BOTTOMLEFT", 78, 17)
    strip.note:SetPoint("RIGHT", -72, 0)
    strip.note:SetWordWrap(false)
    strip.count = Kit.text(strip.panel, 20, colors.title, "RIGHT")
    strip.count:SetPoint("RIGHT", -44, 0)
    strip:SetScript("OnUpdate", function(_, elapsed)
        self:pass(elapsed)
    end)
end

-- What must not be pressed by mistake opens under the window, far from the
-- large button, and asks once more.
function View:buildMenu()
    local menu = CreateFrame("Frame", nil, self.frame)
    menu:SetPoint("TOPRIGHT", self.frame, "BOTTOMRIGHT", -20, 2)
    menu:SetWidth(210)
    menu:SetFrameLevel((self.frame:GetFrameLevel() or 1) + 20)
    Theme.solid(menu)
    Theme.raise(menu, Theme.hex("#0D1511"))
    menu.entries = {}
    for index = 1, 5 do
        local entry = CreateFrame("Button", nil, menu)
        entry:SetHeight(32)
        entry:SetPoint("TOPLEFT", 0, -(index - 1) * 32)
        entry:SetPoint("RIGHT")
        entry.label = Kit.text(entry, 14, colors.text, "LEFT")
        entry.label:SetPoint("LEFT", 16, 0)
        entry.label:SetPoint("RIGHT", -8, 0)
        entry.label:SetWordWrap(false)
        local shine = entry:CreateTexture(nil, "HIGHLIGHT")
        shine:SetAllPoints()
        shine:SetColorTexture(1, 1, 1, 0.07)
        if index > 1 then
            Theme.line(entry, "TOP", Theme.hex("#5A5A45"))
        end
        entry:SetScript("OnClick", function()
            menu:Hide()
            entry.run()
            self:draw()
        end)
        menu.entries[index] = entry
    end
    menu:Hide()
    self.menu = menu
end

function View:toggleMenu()
    local menu = self.menu
    if menu:IsShown() then
        menu:Hide()
        return
    end
    local count = 0
    for _, choice in ipairs(self.choices or {}) do
        count = count + 1
        local entry = menu.entries[count]
        if entry then
            entry.run = choice[2]
            entry.label:SetText(choice[1])
            entry:Show()
        end
    end
    for index = count + 1, #menu.entries do
        menu.entries[index]:Hide()
    end
    menu:SetHeight(math.max(1, math.min(count, #menu.entries)) * 32)
    menu:Show()
end

function View:act(which)
    local run = self.actions and self.actions[which]
    if run then
        run()
        self:draw()
    end
end

-- Drawing --------------------------------------------------------------------------------------

-- Lays the parts one under the other, from under the words of the piece.
local Page = {}
Page.__index = Page

function Page:put(key, height, gap, text, color)
    local region = self.view.parts[key]
    region:ClearAllPoints()
    region:SetPoint("TOP", self.view.frame.panel, "TOP", 0, -(self.y + (gap or 0)))
    if text then
        if region.set then
            region:set(text)
        elseif region.label then
            region.label:SetText(text)
        else
            region:SetText(text)
        end
    end
    if color then
        region:SetTextColor(unpack(color))
    end
    region:Show()
    self.shown[key] = true
    self.y = self.y + (gap or 0) + height
    return region
end

-- At a place of its own, from the middle of the panel's upper edge.
function Page:at(key, x, y, text)
    local region = self.view.parts[key]
    region:ClearAllPoints()
    region:SetPoint("CENTER", self.view.frame.panel, "TOP", x, -y)
    if text then
        (region.label or region):SetText(text)
    end
    region:Show()
    self.shown[key] = true
    return region
end

function Page:main(text, run, gap)
    self:put("main", 44, gap or 8, text):SetWidth(math.min(width - 60, 250))
    self.view.actions.main = run
end

function Page:quiet(text, run, gap)
    self:put("quiet", 24, gap or 8, text)
    self.view.actions.quiet = run
end

local function own(self, roll)
    local character = self.core.character
    local others = {}
    for guid in pairs(roll.people) do
        if guid ~= character then
            others[#others + 1] = guid
        end
    end
    table.sort(others)
    return roll.people[character] ~= nil, others
end

local function about(self, roll, piece)
    local plays, others = own(self, roll)
    local names = #others > 0 and Kit.names(self.night, others, 3) or nil
    if roll.tie then
        return (plays and texts.tieWith or texts.tieBetween):format(names or texts.you)
    elseif roll.mode == "S" then
        if not plays then
            return texts.comingSoft:format(names or "")
        end
        local mine = Theme.colored(texts.yours, colors.title)
        return names and mine .. " · " .. texts.also:format(names) or mine
    end
    local fit = plays and self.desk:fit(piece.item)
    local why = fit == "bis" and texts.pieceBis or fit == "build" and texts.pieceBuild
    return why and texts.pieceFree .. " · " .. Theme.colored(why, colors.title) or texts.comingFree
end

local function valueOf(roll, row)
    if not row.value then
        return ""
    end
    return roll.mode == "F" and row.choice and choiceName(row.choice) .. " " .. row.value
        or tostring(row.value)
end

-- The ranking: the best ones, the player always among them.
local function rank(self, page, rows, now)
    local night, roll, character = self.night, self.roll, self.core.character
    local list = {}
    for index, row in ipairs(rows) do
        if index <= most then
            list[index] = row
        elseif row.guid == character then
            list[most] = row
        end
    end
    local wait = roll.phase == "waiting" and night.wait
    if wait and wait.guid and #list < most and not (roll.people[wait.guid] or {}).value then
        list[#list + 1] =
            { guid = wait.guid, away = wait.reason == "gone" and texts.goneRow or texts.slowRow }
    end
    for index, row in ipairs(list) do
        local region = page:put("row" .. index, 28, index == 1 and 0 or 5)
        region:ClearAllPoints()
        region:SetPoint("TOPLEFT", self.frame.panel, "TOPLEFT", 34, -(page.y - 28))
        region:SetPoint("RIGHT", -34, 0)
        local mine = row.guid == character
        local name = Kit.name(night, row.guid)
        region.name:SetPoint("RIGHT", -100, 0)
        region.name:SetText(mine and name .. " " .. Theme.colored(texts.you, colors.soft) or name)
        region.value:SetText(row.away or valueOf(roll, row))
        local best = index == 1 and not row.away and row.mark ~= "L" and not row.late
        region.value:SetTextColor(
            unpack(best and colors.good or (row.late or row.away) and colors.soft or colors.text)
        )
        if region.band then
            region.band(best)
        end
        region.own:SetShown(mine and not best)
    end
    return list, now
end

-- The last lines that the client keeps from the addon, written by the client
-- itself: whose they are and with what number only the reader knows. Nothing here
-- may look into a line, not even compare it.
local function hiddenLines(self, page)
    local lines = self.night.lines or {}
    local skipped = math.max(0, #lines - most)
    for place = 1, math.min(most, #lines) do
        local region = page:put("row" .. place, 24, place == 1 and 0 or 2)
        region:ClearAllPoints()
        region:SetPoint("TOPLEFT", self.frame.panel, "TOPLEFT", 34, -(page.y - 24))
        region:SetPoint("RIGHT", -34, 0)
        region.name:SetPoint("RIGHT", -18, 0)
        if not pcall(region.name.SetText, region.name, lines[skipped + place]) then
            region.name:SetText("")
        end
        region.value:SetText("")
        region.own:Hide()
        if region.band then
            region.band(false)
        end
    end
    return #lines > 0
end

local faces = {}

function faces.coming(self, page, now)
    local left = math.max(1, math.ceil(self.roll.startsAt - now))
    page:at("glow", 0, 176)
    page:at("count", 0, 176, tostring(left))
    page.y = 222
    page:put("note2", 18, 0, texts.coming)
end

function faces.choose(self, page)
    if self.roll.tie then
        local numbers = self.tieRows or {}
        local other
        for _, row in ipairs(numbers) do
            if row.guid ~= self.core.character and self.roll.people[row.guid] then
                other = other or row
            end
        end
        if other then
            page:at("tie1", -62, 142, tostring(other.value))
            page:at("tie2", 62, 142, tostring(other.value))
            page:at("tieName1", -62, 176, texts.you)
            page:at("tieName2", 62, 176, Kit.name(self.night, other.guid))
            page.y = 188
        end
        page:main(texts.tieAgain, function()
            self.night:press("N")
        end, 4)
        page:put("note2", 18, 8, texts.tieHelp:format(self.roll.seconds or 10))
        return
    end
    local free = self.roll.mode == "F"
    page:at("N", free and -98 or -34, free and 170 or 172, nil).label:SetText(choiceName("N"))
    if free then
        page:at("G", 14, 180).label:SetText(choiceName("G"))
    end
    page:at("P", free and 104 or 86, free and 188 or 186).label:SetText(choiceName("P"))
end

function faces.sent(self, page, now)
    local mine, roll = self.night.mine, self.roll
    page:at("glow", 0, 172)
    page:at("wait", 0, 172)
    page.y = 236
    if mine.failed then
        page:put("note", 20, 0, texts.failed, colors.warn)
    elseif roll.phase == "waiting" or now > (roll.endsAt or now) then
        local till = self.night.wait and self.night.wait.till or roll.endsAt + addon.LootRoll.patience
        page:put("note", 20, 0, texts.slow, colors.warn)
        page:put("note2", 18, 2, texts.slowSafe:format(math.max(0, math.ceil(till - now))))
    else
        page:put("note", 20, 0, texts.sent, colors.title)
        page:put("note2", 18, 2, Theme.colored(texts.saved:format(mine.after), colors.good))
    end
end

function faces.lost(self, page)
    local choice = self.night.mine.choice
    page:at(choice, 0, 172).label:SetText(choiceName(choice))
    page.y = 248
    page:put("note", 20, 0, texts.lost, colors.warn)
    page:put("note2", 18, 2, texts.lostHelp)
end

function faces.die(self, page, now)
    local mine = self.night.mine
    local _, person = self.night:playing()
    if self.diePlayed ~= mine then
        self.diePlayed = mine
        self.die:play(person.value)
        self.die:draw(math.max(0, now - mine.shown))
    end
    self.die:Show()
    -- After a pause of the client, such as a loading.
    if math.abs(self.die.age - (now - mine.shown)) > 0.5 then
        self.die:draw(now - mine.shown)
    end
    page.shown.die = true
    page.y = 252
    if mine.hidden then
        page:put("note2", 18, 0, texts.hidden)
    elseif now - mine.shown > addon.LootDie.rolls then
        page:put("note2", 18, 0, texts.rolled)
    end
end

function faces.rank(self, page, now)
    local night, roll = self.night, self.roll
    local rows = roll:ranking()
    rank(self, page, rows, now)
    local wait = night.wait
    local lines = roll:blind() and hiddenLines(self, page)
    if #rows == 0 and not lines and page.y == start then
        page:at("glow", 0, 160)
        page:at("count", 0, 160, tostring(math.max(0, math.ceil((roll.endsAt or now) - now))))
        page.y = 204
    end
    if roll:blind() then
        page:put("note", 20, 12, texts.hidden, colors.warn)
        page:put("note2", 18, 2, texts.hiddenHelp)
    elseif wait and wait.reason == "still" and roll.phase == "open" then
        page:put("note", 36, 12, texts.waitStill, colors.warn)
    elseif wait and wait.guid and roll.phase == "waiting" then
        local line = wait.reason == "gone" and texts.waitGone or texts.waitSlow
        page:put("note", 20, 12, line:format(Kit.name(night, wait.guid)), colors.warn)
        page:put("note2", 18, 2, texts.waitMost:format(math.max(0, math.ceil(wait.till - now))))
    elseif rows[1] and not rows[1].late then
        local leads = rows[1].guid == self.core.character
        page:put(
            "note",
            20,
            12,
            leads and texts.leading or texts.leads:format(Kit.name(night, rows[1].guid), rows[1].value),
            leads and colors.good or colors.text
        )
    end
    if night:gives() then
        page:quiet(texts.cancel, function()
            self.asks = "cancel"
        end, 10)
    end
end

function faces.gone(self, page)
    local night = self.night
    local guid = night.wait.guid
    local name = Kit.name(night, guid)
    self.frame.about:SetText(texts.gone:format(name))
    page:main(texts.goneWait:format((night:nameOf(guid))), function()
        self.waitsFor = guid
    end, 0)
    page:put("note2", 18, 10, texts.goneHelp)
    page:quiet(texts.goneClose:format(name), function()
        night:judge("leave", guid)
    end, 22)
end

-- What asks once more: the safe answer is the large one.
local function confirm(self, page)
    local night, kind = self.night, self.asks
    local outcome = night.outcome
    local winner = outcome and outcome.winners[1]
    self.frame.name:SetText(kind == "cancel" and texts.cancel or texts.againTitle)
    self.frame.name:SetTextColor(unpack(colors.title))
    local text = texts.againNobody
    if winner and outcome.rows[1] and outcome.rows[1].value then
        text = texts.againText:format(Kit.name(night, winner), outcome.rows[1].value)
    end
    self.frame.about:SetText(text)
    page.y = page.y + 6
    page:main(texts.againNo, function()
        self.asks = nil
    end, 0)
    page:quiet(kind == "cancel" and texts.cancelYes or texts.againYes, function()
        self.asks = nil
        if kind == "cancel" then
            night:cancelRoll()
        else
            View.say(night:repeatRoll())
        end
    end, 14)
end

--- Tells in the chat why something cannot be done.
function View.say(code)
    if code and L[code] then
        addon.Widgets.printLine(L[code])
    end
end

-- What who gives the loot does with a roll that is over ---------------------------------

-- The client hid the numbers: the winner is chosen by hand.
local function decideHidden(self, page, other)
    self.frame.about:SetText(texts.hidden)
    hiddenLines(self, page)
    page:main(texts.choose, other, 10)
    page:put("note2", 34, 10, texts.pickWinner)
end

-- Somebody won: the piece `hand` is to be given, or a `late` roll is accepted.
local function decideWinner(self, page, now, hand, late)
    local night, outcome, roll, choices = self.night, self.night.outcome, self.roll, self.choices
    local target = Kit.name(night, hand.target)
    local value = not outcome.byHand and hand.value
    self.frame.about:SetText(value and texts.winsWith:format(target, value) or texts.wins:format(target))
    if late then
        rank(self, page, outcome.rows, now)
        page:put("note2", 18, 6, texts.late:format(late.late or 1))
        page:quiet(texts.accept:format(Kit.name(night, late.guid)), function()
            View.say(night:judge("accept", late.guid))
        end, 0)
    end
    page:main(texts.giveTo:format((night:nameOf(hand.target))), function()
        self.handed = { piece = hand.id, how = night:handOver(hand.id) }
    end, late and 10 or 14)
    local note, warn = texts.handLater, nil
    if night.refused == hand.id then
        note, warn = texts.handRefused, true
    elseif self.handed and self.handed.piece == hand.id then
        note = ({ body = texts.handBody, trade = texts.handTrade })[self.handed.how] or note
        warn = self.handed.how == "later"
    end
    page:put("note2", 34, 12, note, warn and colors.warn or colors.soft)
    for _, row in ipairs(roll.mode == "F" and outcome.rows or {}) do
        if #choices < 5 and row.value and row.mark ~= "L" then
            choices[#choices + 1] = {
                texts.turn[row.choice]:format((night:nameOf(row.guid))),
                function()
                    View.say(night:judge("turn", row.guid))
                end,
            }
        end
    end
end

local function decideNobody(self, page, late)
    local night, roll = self.night, self.roll
    local piece = night:data().pieces[roll.piece]
    self.frame.about:SetText(texts.nobody)
    if roll.mode == "S" then
        page:main(texts.start, function()
            View.say(night:startRoll(piece.id))
        end, 14)
        page:put("note2", 34, 12, texts.nobodySoft)
    else
        page:main(texts.bank, function()
            night:toBank(piece.id)
        end, 14)
        page:put("note2", 34, 12, texts.unwanted)
    end
    if late then
        page:quiet(texts.accept:format(Kit.name(night, late.guid)), function()
            View.say(night:judge("accept", late.guid))
        end, 0)
    end
end

local function decide(self, page, now)
    local night, outcome, roll = self.night, self.night.outcome, self.roll
    local pieces, hand, late = night:data().pieces, nil, nil
    for _, id in ipairs(outcome.given or {}) do
        local piece = pieces[id]
        hand = hand or piece and piece.state == "W" and piece or nil
    end
    for _, row in ipairs(outcome.rows) do
        late = late or row.mark == "L" and row or nil
    end
    self.choices = {}
    if outcome.code == "T" then
        self.frame.about:SetText(texts.tieBetween:format(Kit.names(night, outcome.tied, 3)))
        rank(self, page, outcome.rows, now)
        page:put("note", 20, 12, texts.tieWait, colors.title)
        return
    elseif not (hand or outcome.code == "H" or outcome.code == "N") then
        rank(self, page, outcome.rows, now)
        page:put("note", 20, 14, texts.done, colors.good)
        self.gaveAt = self.gaveAt or now
        return
    end
    local function other()
        self.desk:pick(roll.piece, outcome.code == "H" and roll.people or nil)
    end
    self.choices[1] = {
        texts.again,
        function()
            self.asks = "again"
        end,
    }
    if outcome.code == "H" then
        decideHidden(self, page, other)
    else
        self.choices[2] = { texts.other, other }
        if hand then
            decideWinner(self, page, now, hand, late)
        else
            decideNobody(self, page, late)
        end
    end
    self.gaveAt = nil
    page.more = true
end

faces["end"] = function(self, page, now)
    local night, outcome, roll = self.night, self.night.outcome, self.roll
    if night:gives() then
        return decide(self, page, now)
    end
    local master = night.masterGuid and Kit.name(night, night.masterGuid) or texts.masterLooter
    rank(self, page, outcome.rows, now)
    if outcome.code == "T" then
        local others, mine = {}, false
        for _, guid in ipairs(outcome.tied) do
            mine = mine or guid == self.core.character
            others[#others + 1] = guid ~= self.core.character and guid or nil
        end
        self.frame.about:SetText(
            (mine and texts.tieWith or texts.tieBetween):format(Kit.names(night, others, 3))
        )
        page:put("note", 20, 14, mine and texts.tieSoon or texts.tieWait, colors.title)
    elseif outcome.code == "H" then
        hiddenLines(self, page)
        page:put("note", 20, 14, texts.hidden, colors.warn)
        page:put("note2", 18, 2, texts.hiddenHelp)
    elseif outcome.code == "N" then
        page:put("note", 20, 14, texts.nobody, colors.text)
    else
        local how = result(night, self.core.character)
        if how == "won" then
            page:put("note", 36, 14, texts.won:format(master), colors.good)
        else
            page:put("note", 20, 14, texts.lostTo:format(Kit.names(night, outcome.winners, 2)), colors.text)
        end
        local under
        local _, person = night:playing()
        if how == "lost" then
            local needs = false
            for _, row in ipairs(outcome.rows) do
                needs = needs or row.mark == "W" and row.choice == "N"
            end
            under = roll.mode == "S" and texts.stillSoft
                or needs and person.choice == "G" and texts.needFirst
                or nil
        end
        under = under
            or outcome.byHand and texts.chosen
            or (outcome.ignored or 0) > 0 and texts.ignored:format(outcome.ignored)
        if under then
            page:put("note2", 18, 4, under)
        end
    end
end

-- The strip of who takes no part ------------------------------------------------------------------------

local function drawStrip(self, now)
    local night, roll, strip = self.night, self.roll, self.strip
    local piece = self.piece
    strip.medal:set(piece.item)
    local outcome = night.outcome
    local over = roll.phase == "done"
    local ends_, seconds = roll.endsAt, roll.seconds
    if roll.phase == "shown" then
        ends_, seconds = roll.startsAt, addon.LootRoll.lead
    end
    strip.medal:clock(not over and ends_ and ends_ > now and ends_ or nil, seconds)
    local _, others = own(self, roll)
    local title, note
    if over and outcome then
        title = outcome.code == "W" and texts.lostTo:format(Kit.names(night, outcome.winners, 2))
            or outcome.code == "T" and texts.tieBetween:format(Kit.names(night, outcome.tied, 2))
            or outcome.code == "H" and texts.hidden
            or texts.nobody
        note = Kit.itemName(self.core, piece.item)
    else
        title = roll.mode == "S" and #others <= 3 and texts.stripRoll:format(Kit.names(night, others, 3))
            or texts.stripCount:format(roll.count)
        local plays, person = night:playing()
        if plays and person.choice == "P" then
            title, note = texts.passed, texts.passedHelp
        elseif roll.mode == "S" or roll.tie then
            note = texts.stripReserved
        elseif self.desk:fit(piece.item) == "no" then
            note = texts.stripClass
        else
            note = texts.stripAbsent
        end
    end
    Theme.setText(strip.title, title)
    Theme.setText(strip.note, note)
    Theme.setText(strip.count, not over and ends_ and tostring(math.max(0, math.ceil(ends_ - now))) or "")
end

-- Time ---------------------------------------------------------------------------------------------------------

function View:hide()
    if self.frame then
        self.frame:Hide()
        self.strip:Hide()
        self.menu:Hide()
        self.die:Hide()
    end
    self.face = nil
end

--- The player closes it: this roll does not come back, unless it asks something
--- of who gives the loot.
function View:dismiss()
    self.dismissed, self.dismissedAt = self.roll and self.roll.id, self.face
    self:hide()
    self.desk:refresh()
end

-- How long the end stays.
local function over(self, face, now)
    local night, outcome = self.night, self.night.outcome
    if not outcome or face ~= "end" and face ~= "strip" then
        return false
    end
    local since = math.max(outcome.at or now, self.endedAt or 0)
    if face == "strip" then
        return now - since > ends.strip
    elseif night:gives() then
        return self.gaveAt ~= nil and now - self.gaveAt > ends.gave
    end
    return now - since > (result(night, self.core.character) == "won" and ends.won or ends.lost)
end

--- Draws what there is to see now; true while something is on the screen.
function View:draw()
    local night, now = self.night, self.core.platform:time()
    local roll = night.roll or night.outcome and night.outcome.roll
    if roll ~= self.roll then
        -- The numbers of a tie stay in sight while who was equal rolls again.
        self.tieRows = roll and roll.tie and self.lastRows or nil
        self.roll, self.asks, self.handed, self.gaveAt, self.waitsFor, self.endedAt =
            roll, nil, nil, nil, nil, nil
        self.started = nil
        if self.menu then
            self.menu:Hide()
        end
    end
    local data = night:data()
    local piece = roll and data and data.pieces[roll.piece]
    local face = piece and now and self:state(now)
    self.lastRows = night.outcome and night.outcome.rows or self.lastRows
    local dismissed = roll and self.dismissed == roll.id
    if dismissed and night:gives() and (face == "end" or face == "gone") then
        -- It now asks something of who gives the loot.
        dismissed = self.dismissedAt == face
    end
    if not face or dismissed or over(self, face, now) then
        if self.face then
            self:hide()
        end
        return false
    end
    if not self.frame then
        build(self)
    end
    if face == "end" and not self.endedAt then
        self.endedAt = now
    end
    self.piece = piece
    local strip = face == "strip"
    if self.face ~= face then
        self.frame:SetShown(not strip)
        self.strip:SetShown(strip)
        if not self.face then
            self.place()
            self.stripPlace()
        end
        self.face = face
        self.menu:Hide()
    end
    if roll.phase == "open" and not self.started then
        self.started = true
        if face == "choose" then
            addon.Sounds.play(self.core, "loot")
            addon.GamepadKeys.shake(self.core)
        end
    end
    if strip then
        drawStrip(self, now)
        return true
    end
    local frame = self.frame
    local quality = frame.medal:set(piece.item)
    frame.name:SetText(Kit.itemName(self.core, piece.item) .. (roll.copies > 1 and " x" .. roll.copies or ""))
    frame.name:SetTextColor(unpack(quality))
    frame.about:SetText(about(self, roll, piece))
    local ends_, seconds = roll.endsAt, roll.seconds
    if roll.phase == "shown" then
        ends_, seconds = roll.startsAt, addon.LootRoll.lead
    end
    local running = roll.phase ~= "done" and ends_ and ends_ > now
    frame.medal:clock(running and ends_ or nil, seconds)
    self.actions = {}
    local page = setmetatable({ view = self, y = start, shown = {} }, Page)
    if self.asks then
        confirm(self, page)
    else
        faces[face](self, page, now)
    end
    if page.more and #(self.choices or {}) > 0 and not self.asks then
        local more = self.parts.more
        more:set(texts.more .. (self.menu:IsShown() and " -" or " +"))
        more:ClearAllPoints()
        more:SetPoint("BOTTOMRIGHT", -14, 12)
        more:Show()
        page.shown.more = true
        page.y = page.y + 18
    else
        self.menu:Hide()
    end
    for key, region in pairs(self.parts) do
        if not page.shown[key] then
            region:Hide()
        end
    end
    frame:setHeight(math.max(base, page.y + 20))
    return true
end

function View:pass(elapsed)
    self.passed = (self.passed or 0) + (elapsed or 0)
    if self.passed >= 0.1 then
        self.passed = 0
        if not self:draw() then
            self.desk:refresh()
        end
    end
end
