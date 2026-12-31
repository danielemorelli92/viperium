local _, addon = ...
local L, Theme, Widgets, Words = addon.L, addon.Theme, addon.Widgets, addon.CalendarWords
local colors = Theme.colors
local Numbers = addon.RecruitNumbers
-- Quadro › Reclutamento: the campaigns that are over, for who leads the guild.
-- A click opens one with its numbers. Who recruited alone is listed apart, so
-- that it does not change what the campaigns say.
local View = {}
View.__index = View
addon.RecruitBoardView = View

function View.new(core, parent)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetAllPoints()
    local self = setmetatable({ core = core, frame = frame }, View)
    local texts = L.recruit
    local columns = texts.boardColumns
    local function number(key, from)
        return { key = key, caption = columns[key], width = 78, right = true, from = from }
    end
    self.list = addon.ListTable.new(frame, {
        columns = {
            { key = "when", caption = columns.when, share = 5, meta = true },
            { key = "length", caption = columns.length, width = 84, from = 420 },
            number("people", 700),
            number("sent"),
            number("replies"),
            number("invited", 620),
            number("entered"),
            { key = "stayed", caption = columns.stayed, width = 110, right = true, from = 820 },
        },
        rowHeight = 48,
        onClick = function(entry)
            self.open = entry.row
            self:refresh()
        end,
        draw = function(row, entry)
            if entry.heading then
                return
            end
            local past, totals = entry.row, entry.totals
            row:put(
                "when",
                Words.sentence(Words.shortMoment(past.start, core.platform:serverTime())),
                colors.text,
                past.solo and self:name(past.starter) or texts.boardStarter:format(self:name(past.starter))
            )
            row:put("length", Numbers.length(past.stop - past.start), colors.secondary)
            row:put("people", tostring(totals.recruiters + totals.helpers))
            row:put("sent", tostring(totals.sent))
            row:put("replies", tostring(totals.replies))
            row:put("invited", tostring(totals.invited))
            row:put(
                "entered",
                tostring(totals.entered),
                totals.entered > 0 and colors.successText or colors.text
            )
            row:put("stayed", totals.stayed and tostring(totals.stayed) or "")
        end,
    })
    self.list.frame:SetAllPoints()
    self.notice = addon.PageParts.notice(frame, "announcements", 20)
    local detail = CreateFrame("Frame", nil, frame)
    detail:SetAllPoints()
    detail.back = Theme.link(detail, "‹ " .. texts.boardBack, function()
        self.open = nil
        self:refresh()
    end)
    detail.back:SetPoint("TOPLEFT", 0, -2)
    detail.title = Theme.text(detail, "bar", colors.goldTitle)
    detail.title:SetPoint("TOPLEFT", 0, -30)
    detail.title:SetWordWrap(false)
    detail.about = Theme.text(detail, "meta", colors.secondary)
    detail.about:SetPoint("TOPLEFT", 0, -52)
    detail.about:SetWordWrap(false)
    local body = CreateFrame("Frame", nil, detail)
    body:SetPoint("TOPLEFT", 0, -78)
    body:SetPoint("BOTTOMRIGHT")
    self.numbers = Numbers.new(core, body)
    self.detail = detail
    -- Beside the choice of the page: the list or what the messages give, and since when.
    self.screen = "list"
    self.period = Theme.segmentedBar(frame, 32, function(span)
        self.span = span
        self:refresh()
    end)
    self.period:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", 0, 12)
    self.span = 90
    self.screens = Theme.segmentedBar(frame, 32, function(screen)
        self.screen, self.open = screen, nil
        self:refresh()
    end)
    self.screens:set({ { "list", texts.boardScreens.list }, { "yield", texts.boardScreens.yield } })
    return self
end

function View:name(guid)
    local member = self.core.roster and self.core.roster.members[guid]
    return member and Widgets.display(member.name or member.target or L.none) or L.recruit.gone
end

function View:refresh()
    local service, texts = self.core.recruiting, L.recruit
    local open, yields = self.open, self.screen == "yield"
    self.screens:select(self.screen)
    local width = self.frame:GetWidth() or 0
    local spans = width > 0 and width < 660 and texts.yieldSpansShort or texts.yieldSpans
    self.period.current = self.span
    self.period:set({ { 30, spans[1] }, { 90, spans[2] }, { 0, spans[3] } })
    self.period:SetShown(yields)
    self.screens:ClearAllPoints()
    if yields then
        self.screens:SetPoint("RIGHT", self.period, "LEFT", -14, 0)
    else
        self.screens:SetPoint("BOTTOMRIGHT", self.frame, "TOPRIGHT", 0, 12)
    end
    self.yield = self.yield or yields and addon.RecruitYieldView.new(self.core, self.frame) or nil
    if self.yield then
        self.yield.scroll:SetShown(yields)
    end
    if yields then
        self.detail:Hide()
        self.list.frame:Hide()
        local any = self.yield:show(self.span > 0 and self.span or nil)
        local counted = next(service:yields()) ~= nil
        self.notice:say(
            not any and (counted and texts.yieldNoneSpan or texts.yieldNone) or nil,
            not counted and texts.yieldNoneAbout or nil
        )
        return
    end
    self.detail:SetShown(open ~= nil)
    self.list.frame:SetShown(open == nil)
    if open then
        Theme.setText(
            self.detail.title,
            Words.sentence(Words.shortMoment(open.start, self.core.platform:serverTime()))
        )
        Theme.setText(
            self.detail.about,
            texts.counts:format(
                open.solo and texts.alone .. " · " .. self:name(open.starter)
                    or texts.boardStarter:format(self:name(open.starter)),
                Numbers.length(open.stop - open.start)
            )
        )
        self.numbers:show(open)
        self.notice:say(nil)
        return
    end
    local campaigns, alone, rows = {}, {}, {}
    for _, row in ipairs(service:pastList()) do
        local list = row.solo and alone or campaigns
        list[#list + 1] = { row = row, totals = service:totals(row) }
    end
    for _, group in ipairs({ { texts.board, campaigns }, { texts.alone, alone } }) do
        if #group[2] > 0 then
            rows[#rows + 1] = { heading = group[1] }
            for _, entry in ipairs(group[2]) do
                rows[#rows + 1] = entry
            end
        end
    end
    self.list:set(rows)
    self.notice:say(#rows == 0 and texts.boardNone or nil, texts.boardNoneAbout)
end
