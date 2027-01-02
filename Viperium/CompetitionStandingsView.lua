local _, addon = ...
-- Gare: the standings of a race, as rows of the open race and as a page of
-- their own, which also has the register of the points given and taken.
local L, Widget, Model = addon.L, addon.Widgets, addon.CompetitionModel
local Theme, PageParts = addon.Theme, addon.PageParts
local colors, sizes = Theme.colors, Theme.sizes
local View = addon.CompetitionView
local panel = View.ui.panel

function View:buildResults()
    local frame = panel(self.pane)
    self.results = frame
    self.resultsBack = self:back(frame, "detail")
    self.toggleAudit = Theme.actionButton(frame, "secondary", L.competitionAudit, 150, function()
        self.audit, self.page = not self.audit, 1
        self:refresh()
    end, 28)
    self.toggleAudit:SetPoint("TOPRIGHT")
    local card = Theme.panel(frame, L.competitionResults)
    card:SetPoint("TOPLEFT", 0, -34)
    card:SetPoint("BOTTOMRIGHT", 0, 22)
    self.resultsPanel = card
    self.resultHeading = Theme.text(card.body, "meta", colors.secondary)
    self.resultHeading:SetPoint("TOPLEFT")
    self.resultHeading:SetPoint("TOPRIGHT")
    self.resultHeading:SetWordWrap(true)
    self.resultRows, self.auditRows = {}, {}
    for index = 1, 12 do
        local row = PageParts.standing(card.body)
        row:Hide()
        self.resultRows[index] = row
        -- The register: the points given or taken, to whom, why and how.
        local entry = CreateFrame("Frame", nil, card.body)
        entry:SetHeight(44)
        Theme.line(entry, "BOTTOM", colors.divider)
        entry.delta = Theme.text(entry, "body", colors.successText)
        entry.delta:SetPoint("LEFT", 12, 0)
        entry.delta:SetWidth(60)
        entry.delta:SetJustifyH("RIGHT")
        entry.source = Theme.chip(entry, "grey", "")
        entry.source:SetPoint("RIGHT", -12, 0)
        entry.name = Theme.text(entry, "body", colors.text)
        entry.name:SetWordWrap(false)
        entry.reason = Theme.text(entry, "meta", colors.muted)
        entry.reason:SetPoint("TOPLEFT", 88, -25)
        entry.reason:SetPoint("RIGHT", entry.source, "LEFT", -8, 0)
        entry.reason:SetWordWrap(false)
        entry:Hide()
        self.auditRows[index] = entry
    end
    self.resultsEmpty = PageParts.notice(card.body, "competitions", 24)
    self.resultPages = self:pagesAtFoot(card.body)
end

-- "2 di 3 giocati · 410 / 655": the battlegrounds of a member and the points
-- of each, in the order played.
local function matchesText(record, guid)
    local points, played = Model.matchPoints(record, guid)
    local scores = {}
    for match = 1, record.event.matches do
        if points[match] then
            scores[#scores + 1] = tostring(points[match])
        end
    end
    local text = L.competitionMatchesPlayed:format(played, record.event.matches)
    return played > 0 and text .. " · " .. table.concat(scores, " / ") or text
end

View.ui.matchesText = matchesText

--- The outcome of a closed race, once the guild has it.
function View:outcome(record)
    local results = self.core.guild.competitionResults
    return record.seal and results and results[Model.key(record.event)]
end

--- What a closed race really gave, by member or team: the Scaglie held before
--- it decide the ties. Read again every five seconds, like UI:scaglieStanding.
function View:credited(record)
    local key, at = Model.key(record.event), self.core.platform:serverTime() or 0
    local cache = self.creditedCache
    if not cache or cache.key ~= key or at >= cache.expires then
        cache = { key = key, expires = at + 5, amounts = {} }
        for guid, award in pairs(addon.Scaglie.raceAwards(self.core, "c:" .. key) or {}) do
            local player = record.players[guid]
            cache.amounts[record.event.teams > 0 and player and player.team or guid] = award.amount
        end
        self.creditedCache = cache
    end
    return cache.amounts
end

--- The rows of a standings panel. `inner` is the width of a row.
function View:drawStandings(rows, record, board, offset, size, inner)
    local final = self:outcome(record)
    local winners = final and Model.winners(record, record.seal.winner)
    local credited = final and record.event.prizes and self:credited(record) or nil
    local me = self.core.character
    local leader = board[1] and math.max(0, board[1].total) or 0
    local team = record.event.teams > 0
    -- "2 di 3 giocati · 410 / 655", up to four figures a battleground.
    local letters = record.event.matches and 17 + 6 * math.min(3, record.event.matches) or 0
    for index, control in ipairs(rows) do
        local row = index <= size and board[offset + index] or nil
        control:SetShown(row ~= nil)
        if row then
            local member = not team and self.core.roster.members[row.key] or nil
            local player = not team and record.players[row.key]
            local meta = {}
            if player and player.team > 0 then
                meta[#meta + 1] = L.competitionTeam:format(player.team)
            end
            if player and record.event.matches then
                meta[#meta + 1] = matchesText(record, row.key)
            end
            if winners and winners[row.key] then
                meta[#meta + 1] = L.competitionWinnerShort
            end
            -- What the place earns, once it has points.
            local amount = row.total > 0 and addon.Scaglie.amount(record.event.prizes, row.rank) or 0
            if credited then
                amount = credited[row.key] or 0
            end
            control:set({
                rank = row.rank,
                name = team and L.competitionTeam:format(row.key) or self:member(row.key),
                color = member and Theme.classColor(member.classID) or nil,
                member = member,
                meta = table.concat(meta, " · "),
                letters = letters,
                points = addon.ScaglieUI.points(row.total),
                share = leader > 0 and math.max(0, row.total) / leader or 0,
                prize = record.event.prizes and (amount > 0 and ("+%d"):format(amount) or "") or nil,
                own = row.key == me
                    or (team and record.players[me] and record.players[me].team == row.key)
                    or false,
            }, inner)
        end
    end
end

-- What a participant sees of a hidden race before the seal: the notice that
-- the standings are hidden and, once enrolled, the points they were told of.
function View:concealedText(record)
    if record.seal then
        return L.competitionWaiting
    end
    if not record.players[self.core.character] then
        return L.competitionScoresHidden
    end
    return L.competitionScoresHidden
        .. "\n"
        .. L.competitionOwnPoints:format(addon.grouped(self.service:personalPoints(record)))
end

--- What gave and took points in a race, the newest first: its ledger and what
--- was decided by hand.
function View:pointsRegister(record)
    local entries = {}
    for index = record.head, 1, -1 do
        entries[#entries + 1] = record.ledger[index]
    end
    for _, row in ipairs(addon.Adjustments.of(self.core.guild, "C", self.key)) do
        if row.points ~= 0 then
            entries[#entries + 1] = {
                delta = row.points,
                target = row.target,
                reason = row.reason,
                source = "A",
                at = row.at,
            }
        end
    end
    table.sort(entries, function(a, b)
        if a.at ~= b.at then
            return a.at > b.at
        end
        return (a.sequence or math.huge) > (b.sequence or math.huge)
    end)
    return entries
end

--- A line of the register: the points, to whom, why and how they came.
function View:drawRegisterRow(control, row)
    Theme.setText(control.delta, ("%+d"):format(row.delta))
    control.delta:SetTextColor(unpack(row.delta < 0 and colors.danger or colors.successText))
    Theme.setText(control.name, self:member(row.target))
    Theme.setText(control.reason, Widget.display(row.reason))
    local reasoned = control.reason:GetText() ~= nil and control.reason:GetText() ~= ""
    control.name:ClearAllPoints()
    control.name:SetPoint(reasoned and "TOPLEFT" or "LEFT", 88, reasoned and -6 or 0)
    control.name:SetPoint("RIGHT", control.source, "LEFT", -8, 0)
    Theme.setChip(control.source, "grey", L.competitionSources[row.source] or "")
end

function View:refreshResults(record)
    local visible, audit = self.service:canSeeScores(record), self.audit
    Theme.setTrail(self.resultsBack, Widget.display(record.event.title))
    self.toggleAudit:SetShown(visible)
    self.toggleAudit:SetText(audit and L.competitionResults or L.competitionAudit)
    self.toggleAudit:SetWidth(math.ceil(Theme.textWidth(self.toggleAudit.label, 7)) + 26)
    Theme.setText(self.resultsPanel.title, audit and L.competitionAudit or L.competitionResults)
    local entries = {}
    if visible then
        entries = audit and self:pointsRegister(record) or self.service:standings(record)
    end
    local final = self:outcome(record)
    local heading = record.seal and (final and L.competitionFinalized or L.competitionWaiting)
        or L.competitionLive
    if final and record.seal.reason ~= "" then
        heading = heading .. " " .. Widget.display(record.seal.reason)
    end
    self.resultHeading:SetText(heading)
    self.resultHeading:SetShown(#entries > 0 and not audit)
    self.resultsEmpty:say(
        not visible and self:concealedText(record) or (#entries == 0 and L.competitionNoScores or nil)
    )
    self.resultsPanel.count:SetText(#entries > 0 and tostring(#entries) or "")
    local top = audit and -sizes.panelPadding or 24
    local size = self:rowsThatFit(#entries, #self.resultRows, top, 44)
    local offset = self:paginate(entries, size, self.resultPages)
    for index, control in ipairs(self.resultRows) do
        local register = self.auditRows[index]
        for _, row in ipairs({ control, register }) do
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", -sizes.panelPadding + 1, -top - (index - 1) * 44)
            row:SetPoint("TOPRIGHT", sizes.panelPadding - 1, -top - (index - 1) * 44)
        end
        local entry = audit and index <= size and entries[offset + index] or nil
        register:SetShown(entry ~= nil)
        if entry then
            self:drawRegisterRow(register, entry)
        end
    end
    local width = self:size()
    self:drawStandings(self.resultRows, record, audit and {} or entries, offset, size, width - 2)
end
