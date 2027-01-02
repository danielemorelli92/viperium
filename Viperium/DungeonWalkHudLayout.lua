local _, addon = ...
-- How the window of Guidami in a dungeon is put together: as tall as what it shows or, within
-- the height that the player chose, with the parts that matter most; the map above the words
-- or beside them.
local Theme, Widgets, Window = addon.Theme, addon.Widgets, addon.GuideWindow
local colors, texts = Theme.colors, addon.L.dungeonWalk
local Walk, Guide = addon.DungeonWalk, addon.DungeonGuide
local Hud = addon.DungeonWalkHud
local PAD, FACE = Hud.pad, Hud.face
local ABILITIES, GUTTER = 4, 14

-- The space over the content, of the title, after the way, before what follows and at the foot.
local loose = { lead = 9, kind = 18, title = 22, way = 6, gap = 11, foot = PAD }
local close = { lead = 6, kind = 16, title = 20, way = 4, gap = 8, foot = 6 }
-- A map lower than `least` says nothing, and one of `good` is read at ease.
local figure = { least = 96, good = 130, fight = 104, asked = 150 }

-- The title of the step or the boss, with his face where there is room, and the way. `signs`
-- is the width kept on the right.
function Hud:title(plan, subject, y, face, signs)
    local card, space = self.card, self.space
    local group = subject.strategy and subject.group
    face = face and group
    if face then
        card.face:Show()
        card.face:ClearAllPoints()
        card.face:SetPoint("TOPLEFT", self.left, -y)
        addon.BossPortrait.set(card.face, self.core.platform, face)
        card.face.badge:Hide()
    end
    local title = not plan.step and self:overTitle()
        or group and Widgets.display(group.name)
        or (plan.to or plan.step).title
    self:writeTitle(title, y + (face and 11 or 0), face and self.left + FACE + 8 or self.left, signs)
    y = y + (face and FACE + 8 or space.title)
    local way = self:wayText(plan, subject)
    return way and y + self:write(card.way, way, y) + space.way or y
end

-- The map or, at a boss, where everyone stands, no taller than `limit`; returns the space it takes.
function Hud:picture(plan, subject, y, limit)
    self.mapLimit = limit
    return subject.strategy and self:sketch(subject.boss, y) or self:drawMap(plan, y)
end

-- What to press --------------------------------------------------------------

-- Whether all the buttons of a step fit in one row.
function Hud:single(subject)
    return not subject.ahead and not self.able.skip
end

-- The buttons in the order of the row: first what to press when the step is over, in gold, then
-- how to face the boss, the map and the steps. `rows` 2 adds those that go back, skip and open
-- the guide; with a height of its own one row has no room for them, and they stay in the steps.
function Hud:actions(plan, y, subject, rows)
    local card, main = self.card, {}
    if not plan.step then
        main[1] = card.again
        if Walk.route(self.run) then
            main[2] = card.change
        end
        main[#main + 1] = card.list
        return self:placeActions(y, main, card.again)
    end
    main[1] = plan.page and card.forward or card.done
    Theme.setText(card.forward.label, plan.last and texts.there or texts.forward)
    Theme.setText(card.done.label, plan.to and texts.forward or texts.done)
    if subject.ahead then
        Theme.setText(card.peek.label, subject.strategy and texts.toMap or texts.peek)
        main[2] = card.peek
    end
    if self.figure then
        Theme.setText(card.figure.label, subject.strategy and texts.positions or texts.map)
        main[#main + 1] = card.figure
    end
    if rows == 2 and self:single(subject) then
        -- Three words and the signs fit in one row.
        main[#main + 1] = card.list
        if self.able.back then
            table.insert(main, 1, card.back)
        end
        -- Beside a map there is no room for both signs: the guide opens from the steps too.
        if not self.able.back or self.inner >= 230 then
            main[#main + 1] = card.guide
        end
        y = self:placeActions(y, main, plan.page and card.forward or card.done)
    elseif rows == 1 then
        main[#main + 1] = card.stepsSign
        y = self:placeActions(y, main, main[1])
    else
        y = self:placeActions(y, main, main[1]) + 6
        local more = { card.list }
        if self.able.back then
            table.insert(more, 1, card.back)
        end
        if self.able.skip then
            more[#more + 1] = card.skip
        end
        more[#more + 1] = card.guide
        y = self:placeActions(y, more)
    end
    if self.figured then
        Window.styleTab(card.figure, true)
    end
    return y
end

-- The parts of a window with a height of its own -----------------------------

-- How tall a part is: written once where it does not matter, then put away.
local function tall(write)
    return math.ceil(write(0))
end

-- The parts of the way in order of importance: first what may spoil the step if it is not read.
function Hud:wayParts(plan, subject, beside)
    local step, notes = plan.step, not plan.page or plan.last
    local ending = notes and Hud.endingOf(plan)
    local last = ending and tall(function(y)
        return self:endingLine(plan, y)
    end) or 0
    local abilities = plan.below and self:abilitiesOf(subject.boss) or {}
    local stacked = self.figure and self.wanted and not beside
    return {
        {
            "quests",
            notes and tall(function(y)
                return self:questLines(plan, y)
            end) or 0,
        },
        {
            "advice",
            notes and tall(function(y)
                return self:adviceLine(plan, y)
            end) or 0,
            must = self.told == step and notes,
        },
        { "ending", ending == "hand" and last or 0 },
        { "figure", stacked and figure.least + 8 or 0 },
        { "kind", self.space.kind },
        { "good", stacked and figure.good - figure.least or 0, needs = "figure" },
        {
            "below",
            #abilities > 0 and tall(function(y)
                return self:abilityRows(abilities, y, ABILITIES)
            end) + 4 or 0,
        },
        { "rows", self:single(subject) and 1 or 32 },
        { "ending", ending ~= "hand" and last or 0 },
        {
            "floors",
            tall(function(y)
                return plan.page and self:pageButtons(plan, y) or self:floorButtons(plan, y)
            end),
        },
        { "asides", tall(function(y)
            return self:detours(plan, y)
        end) },
    }
end

-- Those of a boss: his first two abilities are always there, all of them if he was asked for.
function Hud:bossParts(subject, beside)
    local abilities, phase = self:abilitiesOf(subject.boss, true)
    local function rows(most)
        return tall(function(y)
            return self:abilityRows(abilities, y, most)
        end)
    end
    local two, all = rows(2), rows(ABILITIES)
    local three = rows(3)
    local stacked = self.figure and self.wanted and not beside
    return {
        { "two", two, must = true },
        { "three", three - two, must = subject.asked },
        {
            "four",
            all - three,
            must = subject.asked,
            needs = #abilities > 2 and three > two and "three" or nil,
        },
        { "figure", stacked and figure.fight + 8 or 0 },
        { "face", subject.group and FACE + 8 - self.space.title or 0 },
        { "kind", self.space.kind },
        {
            "phase",
            phase and tall(function(y)
                return y + self:write(self.card.phase, phase.title, y) + 4
            end) or 0,
        },
        { "rows", not subject.fight and 32 or 0 },
    },
        abilities
end

-- The window within `ceiling`. Only what a button opens may pass it.
function Hud:fitted(plan, subject, top, ceiling)
    local card, step, space = self.card, plan.step, self.space
    local beside = self.figure and self.wanted and Window.beside(self.width, ceiling)
    local y, strip = top + space.lead, nil
    local bottom = ceiling + self.tuned - space.foot
    local whole = self.inner
    if beside then
        local high = bottom - y
        local wide = math.floor(math.min(whole - GUTTER - Window.words, high / 0.72))
        self:column(PAD + wide + GUTTER, whole - wide - GUTTER)
        strip = self.left - 9
    end
    local left, inner = self.left, self.inner
    -- The height of what is always there.
    local after = self:title(plan, subject, 0, false)
    local room = bottom - y - after - space.gap - (subject.fight and 0 or 26) - (subject.strategy and 4 or 0)
    local parts, abilities
    if subject.strategy then
        parts, abilities = self:bossParts(subject, beside)
    else
        parts = step and self:wayParts(plan, subject, beside) or { { "kind", space.kind } }
    end
    local shown, rest = Window.choose(room, parts)
    -- The map asked for with its button, where there is no room: it does not take the place of
    -- the words, the window grows.
    local grown = self.figure
        and self.wanted
        and not beside
        and not subject.fight
        and not shown.figure
        and (self.grown == step or subject.asked)
    if grown then
        for index = #parts, 1, -1 do
            if parts[index][1] == "figure" or parts[index][1] == "good" then
                table.remove(parts, index)
            end
        end
        shown, rest = Window.choose(room, parts)
    end
    self.peeked = grown and not subject.asked or nil
    self:hideParts()
    self.figured = beside or grown or shown.figure or false
    local limit = grown and math.max(figure.asked, rest - 8)
        or shown.figure
            and rest + (subject.strategy and figure.fight or shown.good and figure.good or figure.least)
    if beside then
        self:column(PAD, left - PAD - GUTTER)
        self:picture(plan, subject, y, bottom - y)
        local pane = card.map.pane
        pane:ClearAllPoints()
        pane:SetPoint(
            "TOPLEFT",
            PAD + math.floor((self.inner - pane:GetWidth()) / 2),
            -(y + math.floor((bottom - y - pane:GetHeight()) / 2))
        )
        self:column(left, inner)
    end
    local tone = self.fight and colors.danger or plan.optional and colors.sky or colors.goldTitle
    if shown.kind then
        y, tone = self:heading(plan, subject, y)
        y = y - 18 + space.kind
    end
    local signs = subject.strategy and self:phaseTabs(subject.boss, y) or 0
    local lost = step
        and not subject.strategy
        and not shown.advice
        and (not plan.page or plan.last)
        and Hud.advice(plan)
    if lost then
        signs = 24
        card.missing.words = lost
        card.missing:ClearAllPoints()
        card.missing:SetPoint("TOPRIGHT", card, "TOPLEFT", self.left + self.inner, -y)
        card.missing:Show()
    end
    y = self:title(plan, subject, y, shown.face, signs)
    Window.placeStep(card, top, y + 2, tone, strip)
    y = y + space.gap
    if self.figured and not beside then
        y = y + self:picture(plan, subject, y, limit)
    end
    if subject.strategy then
        if shown.phase then
            local _, phase = self:abilitiesOf(subject.boss, true)
            y = y + self:write(card.phase, phase.title, y) + 4
        end
        y = self:abilityRows(abilities, y, shown.four and 4 or shown.three and 3 or 2) + 4
    elseif step then
        if shown.floors then
            y = plan.page and self:pageButtons(plan, y) or self:floorButtons(plan, y)
        end
        y = shown.quests and self:questLines(plan, y) or y
        y = shown.advice and self:adviceLine(plan, y) or y
        y = shown.ending and self:endingLine(plan, y) or y
        if shown.below then
            y = self:abilityRows(self:abilitiesOf(subject.boss), y, ABILITIES) + 4
        end
        y = shown.asides and self:detours(plan, y) or y
    end
    if not subject.fight then
        local rows = shown.rows and 2 or 1
        -- Beside a map the buttons stand on its foot, always in the same place.
        y = beside and math.max(y, bottom - 26 - (rows == 2 and not self:single(subject) and 32 or 0)) or y
        y = self:actions(plan, y, subject, rows)
    end
    return (beside and math.max(y, bottom) or y) + space.foot
end

-- The window as tall as what it shows ----------------------------------------

function Hud:free(plan, subject, top)
    local card, step, space = self.card, plan.step, self.space
    local beside = self.figure and self.wanted and Window.beside(self.width)
    local y, bottom, strip = top + space.lead, 0, nil
    self.figured = self.figure and self.wanted
    if beside then
        local whole = self.inner
        local wide = math.floor(math.min(whole - GUTTER - Window.words, (whole - GUTTER) * 0.52))
        self:column(PAD, wide)
        bottom = y + self:picture(plan, subject, y) - 8
        self:column(PAD + wide + GUTTER, whole - wide - GUTTER)
        strip = self.left - 9
    end
    local tone
    y, tone = self:heading(plan, subject, y)
    y = self:title(plan, subject, y, true)
    Window.placeStep(card, top, y + 3, tone, strip)
    y = y + space.gap
    if subject.strategy then
        y = self:phaseButtons(subject.boss, y)
    end
    if self.figured and not beside then
        y = y + self:picture(plan, subject, y)
    end
    if subject.strategy then
        y = self:abilityRows(self:abilitiesOf(subject.boss, true), y, ABILITIES) + 4
    elseif step then
        y = plan.page and self:pageButtons(plan, y) or self:floorButtons(plan, y)
        if not plan.page or plan.last then
            y = self:endingLine(plan, self:adviceLine(plan, self:questLines(plan, y))) + 4
        end
        if plan.below then
            y = self:abilityRows(self:abilitiesOf(subject.boss), y, ABILITIES) + 4
        end
    end
    if subject.fight then
        return math.max(y + 4, bottom + space.foot)
    end
    y = self:detours(plan, y)
    y = beside and math.max(y, bottom - (step and not self:single(subject) and 58 or 26)) or y
    return self:actions(plan, y, subject, step and 2 or 1) + space.foot
end

function Hud:refresh()
    if not self.run then
        return
    end
    local card = self.card or self:build()
    self.own = self:readOwn()
    local plan = Walk.plan(self.run, self.room, self.active)
    local collapsed = self:saved().collapsed == true
    self.plan = plan
    if not self.fight then
        self:wayBack(plan)
    end
    self:hideParts()
    local _, _, ceiling = self:measures()
    local start = Window.setHeader(card, ceiling ~= nil and ceiling < 240)
    self:dress(plan, collapsed)
    local subject = self:subject(plan)
    local step, saved = plan.step, self:saved()
    self.tight, self.space = ceiling ~= nil, ceiling and close or loose
    self.mapLimit = nil
    self.able = {
        back = step ~= nil and not plan.page and (next(self.run.done) or next(self.run.skipped)) ~= nil,
        skip = step ~= nil and not plan.page and plan.optional == true,
    }
    -- Whether there is something to draw, of what, and whether the player wants it.
    self.figure = step ~= nil and (not subject.strategy or Guide.boss(self.key, subject.boss[1]) ~= nil)
    self.facing = subject.strategy and true or false
    self.wanted = not (self.facing and saved.unplaced or not self.facing and saved.unmapped)
    local top = self:tuning(start)
    self.tuned, self.peeked = top - start, nil
    self.sized = not collapsed and not subject.choosing and not subject.listing
    if collapsed then
        return self:settle(self:folded(plan, subject, top))
    end
    if subject.choosing or subject.listing then
        -- What a button opens is never cut.
        local y, tone = self:heading(plan, subject, top + 9)
        local route = Walk.route(self.run)
        local title = subject.choosing and texts.chooseTitle or route and route.name or texts.stepsTitle
        self:writeTitle(title, y)
        Window.placeStep(card, top, y + 25, tone)
        y = y + 33
        return self:settle(subject.choosing and self:choice(plan, self:overview(y)) or self:stepList(plan, y))
    end
    self:settle(ceiling and self:fitted(plan, subject, top, ceiling) or self:free(plan, subject, top))
end
