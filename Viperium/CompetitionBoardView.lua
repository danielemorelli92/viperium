local _, addon = ...
-- Gare: the top of the page, with the races to come and in progress as a line
-- of cards. The chosen race stands under them (CompetitionDetailView).
local L, Widget, Model = addon.L, addon.Widgets, addon.CompetitionModel
local Theme, PageParts = addon.Theme, addon.PageParts
local colors = Theme.colors
local View = addon.CompetitionView
local ui = View.ui
local panel, enrolled = ui.panel, ui.enrolled

-- The line of the title with its buttons, and the space between two cards.
local boardHead, cardGap = 46, 12

local function cardHeight(height)
    return height < 480 and 92 or 116
end

--- What the title and the cards take of a page `height` tall: the open race
--- begins under them.
function ui.boardHeight(height)
    return boardHead + cardHeight(height) + 8
end

function View:buildBoard()
    local frame = panel(self.pane)
    self.board = frame
    self.boardTitle = Theme.text(frame, "bar", colors.goldTitle)
    self.boardTitle:SetPoint("LEFT", frame, "TOPLEFT", 0, -17)
    self.boardTitle:SetText(L.competitionActive)
    self.boardCount = Theme.text(frame, "body", colors.muted)
    self.boardCount:SetPoint("LEFT", self.boardTitle, "RIGHT", 12, -1)
    self.new = Theme.actionButton(frame, "primary", L.competitionNew, 180, function()
        self:openForm()
    end, 32)
    self.historyButton = Theme.actionButton(frame, "secondary", L.competitionHistory, 130, function()
        self.historyEntry = nil
        self.service:touchArchive()
        self:show("history")
    end, 32)
    local function turn(step)
        return function()
            self.cardPage = self.cardPage + step
            self:refresh()
        end
    end
    self.cardsNext = Theme.iconButton(frame, "right", L.membersNext, 28, turn(1))
    self.cardsBack = Theme.iconButton(frame, "left", L.membersPrevious, 28, turn(-1))
    self.cards = {}
    for index = 1, 4 do
        self.cards[index] = addon.PictureCard.new(frame, self.core.platform, function(card)
            self:open(card.key)
        end)
    end
    self.cardPage = 1
    self.noRows = PageParts.notice(frame, "competitions", boardHead)
end

--- How far a race is: the style of its chip, its words and its turn on the
--- board. First the races in progress, then the ones the player has to close,
--- the ones to come and the ones that somebody else has to close.
function View:stage(record, at)
    local row = record.event
    if record.cancelled then
        return "red", L.competitionStateCancelled
    elseif record.seal then
        return "gold", L.competitionStateSealed
    elseif at < row.start then
        return "sky", L.competitionStateScheduled, 3
    elseif at < Model.finish(row) then
        return "green", L.competitionStateLive, 1
    elseif at < Model.limit(row) then
        return "gold", L.competitionStateWaiting, 1
    elseif self:sealable(record, at) then
        return "gold", L.competitionStateToClose, 2
    end
    return "grey", L.competitionStateEnded, 4
end

--- The cards of the board. A race that is over stays until it is closed: its
--- members wait for the points and the Scaglie.
function View:boardEntries(at)
    local entries = {}
    for _, entry in
        ipairs(self.service:list(math.max(0, at - Model.retention - 86400), at + Model.horizon + 1))
    do
        local record = entry.record
        local style, caption, turn = self:stage(record, at)
        if turn and (at < Model.limit(record.event) or next(record.players)) then
            entry.style, entry.caption, entry.turn, entry.index = style, caption, turn, #entries
            entries[#entries + 1] = entry
        end
    end
    table.sort(entries, function(a, b)
        if a.turn ~= b.turn then
            return a.turn < b.turn
        end
        return a.index < b.index
    end)
    return entries
end

function View:refreshBoard(at)
    self.new:SetShown(self.service:canCreate(true) == true)
    local entries = self:boardEntries(at)
    if self.screen == "board" and entries[1] then
        self.key, self.team, self.screen = entries[1].key, 1, "detail"
    end
    Theme.setText(self.boardCount, #entries > 0 and tostring(#entries) or "")
    self:refreshCards(entries, at)
    -- An open race stands under the cards: the notice would cover it.
    self.noRows:say(
        self.screen ~= "detail" and #entries == 0 and L.competitionEmpty or nil,
        L.competitionEmptyHint
    )
end

-- The buttons of the page from the right edge, then a card for each race.
function View:refreshCards(entries, at)
    local width, height = self:size()
    local columns = width >= 900 and 4 or 3
    if self.cardKey ~= self.key then
        -- The chosen race is on the page of cards in sight.
        self.cardKey = self.key
        for index, entry in ipairs(entries) do
            if entry.key == self.key then
                self.cardPage = math.ceil(index / columns)
            end
        end
    end
    local pages = math.max(1, math.ceil(#entries / columns))
    self.cardPage = math.max(1, math.min(self.cardPage, pages))
    self.cardsNext:SetShown(pages > 1)
    self.cardsBack:SetShown(pages > 1)
    self.cardsNext:SetEnabled(self.cardPage < pages)
    self.cardsBack:SetEnabled(self.cardPage > 1)
    local x = 0
    for _, control in ipairs({
        self.new,
        self.historyButton,
        self.cardsNext,
        self.cardsBack,
    }) do
        if control:IsShown() then
            control:ClearAllPoints()
            control:SetPoint("TOPRIGHT", -x, control.label and 0 or -2)
            x = x + (control:GetWidth() or 0) + 8
        end
    end
    local across = math.floor((width - (columns - 1) * cardGap) / columns)
    for index, card in ipairs(self.cards) do
        local entry = index <= columns and entries[(self.cardPage - 1) * columns + index] or nil
        card.key = entry and entry.key
        card:SetShown(entry ~= nil)
        if entry then
            local row = entry.record.event
            local title = Widget.display(row.title)
            -- A battleground competition limited to one battleground names it.
            if row.kind == Model.battleground and row.zone ~= Model.anyBattleground then
                title = L.competitionTitleScope:format(title, self:zoneName(row.zone, row.kind))
            end
            local players = 0
            for _ in pairs(entry.record.players) do
                players = players + 1
            end
            card:SetSize(across, cardHeight(height))
            card:ClearAllPoints()
            card:SetPoint("TOPLEFT", (index - 1) * (across + cardGap), -boardHead)
            addon.PictureCard.set(card, {
                kind = entry.caption,
                tone = Theme.chipStyles[entry.style][3],
                title = title,
                info = addon.CalendarWords.shortMoment(row.start, at) .. " · " .. enrolled(players),
                subject = { file = addon.Art.competitionPicture(row.kind) },
                selected = entry.key == self.key,
            })
        end
    end
end
