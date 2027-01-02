local _, addon = ...
local L, Theme, Widgets, Date = addon.L, addon.Theme, addon.Widgets, addon.CalendarDate
local colors = Theme.colors
-- The numbers of one campaign, on now or over: what was sent, who answered, was
-- invited and came, then text by text, how it ended, zone by zone and who took part. Who takes
-- part is in order of name: this is no ranking.
local Numbers = {}
Numbers.__index = Numbers
addon.RecruitNumbers = Numbers

-- Below this many messages a rate says nothing.
local ENOUGH = 10
local TILE, ROW, GAP = 84, 34, 32

local line = Theme.textLine

--- `count` over ten messages, with one decimal: "1,5 ogni 10 messaggi".
function Numbers.rate(count, sent)
    if sent < ENOUGH then
        return nil
    end
    return L.recruit.tileRate:format((("%.1f"):format(count * 10 / sent):gsub("%.", ",")))
end

--- How long something lasted.
function Numbers.length(seconds)
    local minutes = math.max(1, math.floor(seconds / 60 + 0.5))
    local hours, forms = math.floor(minutes / 60), L.recruit.boardLength
    if hours == 0 then
        return forms[1]:format(minutes)
    elseif minutes % 60 == 0 then
        return forms[2]:format(hours)
    end
    return forms[3]:format(hours, minutes % 60)
end

function Numbers.hour(at)
    local _, _, _, hour, minute = Date.parts(Date.toRome(at))
    return ("%d:%02d"):format(hour, minute)
end

function Numbers.new(core, parent)
    local self =
        setmetatable({ core = core, tiles = {}, texts = {}, outcomes = {}, zones = {}, people = {} }, Numbers)
    self.scroll = Widgets.scrollFrame(parent)
    self.scroll:ClearAllPoints()
    self.scroll:SetPoint("TOPLEFT")
    self.scroll:SetPoint("BOTTOMRIGHT", -14, 0)
    local content = self.scroll.content
    for index, name in ipairs(L.recruit.tiles) do
        local tile = CreateFrame("Frame", nil, content)
        tile:SetHeight(TILE)
        Theme.roundGround(tile, colors.surface)
        tile.value = line(tile, "banner", colors.goldBright)
        tile.value:SetPoint("TOPLEFT", 14, -8)
        tile.name = line(tile, "body", colors.text)
        tile.name:SetPoint("TOPLEFT", 14, -40)
        tile.name:SetPoint("RIGHT", -8, 0)
        tile.name:SetText(name)
        tile.note = line(tile, "meta", colors.muted)
        tile.note:SetPoint("TOPLEFT", 14, -60)
        tile.note:SetPoint("RIGHT", -8, 0)
        self.tiles[index] = tile
    end
    self.titles = {}
    for key, text in pairs({
        texts = L.recruit.byText,
        outcomes = L.recruit.byOutcome,
        zones = L.recruit.byZone,
        people = L.recruit.byPerson,
    }) do
        self.titles[key] = line(content, "bar", colors.goldTitle)
        self.titles[key]:SetText(text)
    end
    self.empty = line(content, "body", colors.muted)
    self.empty:SetText(L.recruit.noZones)
    self.heads = {}
    for _, key in ipairs({ "presence", "sent", "replies", "invited", "entered" }) do
        self.heads[key] = line(content, "meta", colors.muted)
        self.heads[key]:SetText(L.recruit.columns[key])
        self.heads[key]:SetJustifyH(key == "presence" and "LEFT" or "RIGHT")
    end
    self.scroll:HookScript("OnSizeChanged", function()
        if self.data and self.scroll:IsVisible() then
            self:arrange()
        end
    end)
    return self
end

-- A name, a bar and a number.
local function barRow(self, list, index)
    local row = list[index]
    if not row then
        row = CreateFrame("Frame", nil, self.scroll.content)
        row:SetHeight(ROW)
        Theme.line(row, "BOTTOM", colors.divider)
        row.name = line(row, "body", colors.text)
        row.name:SetPoint("LEFT", 4, 0)
        row.value = line(row, "body", colors.text)
        row.value:SetPoint("RIGHT", -4, 0)
        row.value:SetWidth(34)
        row.value:SetJustifyH("RIGHT")
        row.track = Theme.rectangle(row, colors.divider, "BORDER")
        row.track:SetHeight(8)
        row.bar = Theme.rectangle(row, colors.success, "ARTWORK")
        row.bar:SetHeight(8)
        list[index] = row
    end
    return row
end

local function setBars(self, list, rows)
    local most = 1
    for _, entry in ipairs(rows) do
        most = math.max(most, entry.count)
    end
    for index, entry in ipairs(rows) do
        local row = barRow(self, list, index)
        row.share = entry.count / most
        Theme.setText(row.name, entry.name)
        Theme.setText(row.value, tostring(entry.count))
        row:Show()
    end
    for index = #rows + 1, #list do
        list[index]:Hide()
    end
end

--- What became of who answered. What nobody told this client is a row too, or the sum
--- would not be the answers.
function Numbers.outcomeRows(counts, totals)
    local rows, known = {}, 0
    counts.entered = math.max(counts.entered, totals.entered)
    for _, key in ipairs({ "entered", "again", "running", "waiting", "silent", "refused" }) do
        known = known + counts[key]
        if counts[key] > 0 or key ~= "running" and key ~= "waiting" then
            rows[#rows + 1] = { name = L.recruit.outcomes[key], count = counts[key] }
        end
    end
    if totals.replies > known then
        rows[#rows + 1] = { name = L.recruit.outcomes.unknown, count = totals.replies - known }
    end
    return rows
end

local personFields = { "sent", "replies", "invited", "entered" }

local function personRow(self, index)
    local row = self.people[index]
    if not row then
        row = CreateFrame("Frame", nil, self.scroll.content)
        row:SetHeight(ROW + 10)
        Theme.line(row, "BOTTOM", colors.divider)
        row.name = line(row, "body", colors.text)
        row.name:SetPoint("TOPLEFT", 4, -5)
        row.role = line(row, "meta", colors.muted)
        row.role:SetPoint("TOPLEFT", 4, -24)
        row.presence = line(row, "meta", colors.secondary)
        for _, key in ipairs(personFields) do
            row[key] = line(row, "body", colors.text)
            row[key]:SetJustifyH("RIGHT")
        end
        self.people[index] = row
    end
    return row
end

--- Shows a campaign. `live`: it is on now.
function Numbers:show(campaign, live)
    local service, texts = self.core.recruiting, L.recruit
    local totals = service:totals(campaign)
    self.data = totals
    local sent = totals.sent
    local figures = {
        { sent, Widgets.counted(texts.tileZones, #totals.zones) },
        { totals.replies, Numbers.rate(totals.replies, sent) or texts.tileFew },
        { totals.invited, "" },
        { totals.entered, totals.stayed and texts.tileStayed:format(totals.stayed) or "" },
    }
    for index, figure in ipairs(figures) do
        Theme.setText(self.tiles[index].value, tostring(figure[1]))
        Theme.setText(self.tiles[index].note, figure[2])
    end
    local rows = {}
    for version, count in ipairs(totals.versions) do
        if count > 0 or service:entry(tostring(version)).text ~= "" then
            rows[#rows + 1] = { name = texts.registerNames[tostring(version)], count = count }
        end
    end
    setBars(self, self.texts, rows)
    self.textCount = #rows
    rows = Numbers.outcomeRows(service:outcomes(campaign), totals)
    setBars(self, self.outcomes, rows)
    self.outcomeCount = #rows
    rows = {}
    for index = 1, math.min(12, #totals.zones) do
        local zone = totals.zones[index]
        rows[index] = { name = Widgets.display(service:zoneName(zone.map)), count = zone.sent }
    end
    setBars(self, self.zones, rows)
    self.zoneCount = #rows
    self.empty:SetShown(#rows == 0)
    local list = service:pastPeople(campaign)
    for index, entry in ipairs(list) do
        local row, person, member = personRow(self, index), entry.person, entry.member
        Theme.setText(row.name, member and Widgets.memberName(member) or texts.gone)
        row.name:SetTextColor(unpack(member and Theme.classColor(member.classID) or colors.muted))
        Theme.setText(row.role, person.recruiter and texts.isRecruiter or texts.isHelper)
        local left = person.left and Numbers.hour(person.left) or live and texts.now or ""
        Theme.setText(row.presence, texts.boardPresence:format(Numbers.hour(person.joined), left))
        local replies = 0
        for _, count in ipairs(person.replies) do
            replies = replies + count
        end
        Theme.setText(row.sent, tostring(person.sent))
        Theme.setText(row.replies, tostring(replies))
        Theme.setText(row.invited, person.recruiter and tostring(person.invited) or "")
        Theme.setText(row.entered, person.recruiter and tostring(person.entered) or "")
        row:Show()
    end
    for index = #list + 1, #self.people do
        self.people[index]:Hide()
    end
    self.peopleCount = #list
    self:arrange()
end

function Numbers:arrange()
    local width, put = Widgets.layScroll(self.scroll)
    if not width then
        return
    end
    local columns = width >= 700 and 4 or 2
    local size = math.floor((width - (columns - 1) * 2) / columns)
    for index, tile in ipairs(self.tiles) do
        put(tile, (index - 1) % columns * (size + 2), math.floor((index - 1) / columns) * (TILE + 2), size)
    end
    local top = 4 / columns * (TILE + 2) + 16
    local half = columns == 4 and math.floor((width - GAP) / 2) or width
    local function bars(list, count, x, y)
        local name = math.min(170, math.floor(half * 0.4))
        for index = 1, count do
            local row = list[index]
            put(row, x, y, half)
            row.name:SetWidth(name)
            local track = math.max(20, half - name - 62)
            for _, region in ipairs({ row.track, row.bar }) do
                region:ClearAllPoints()
                region:SetPoint("LEFT", name + 12, 0)
            end
            row.track:SetWidth(track)
            row.bar:SetWidth(math.max(1, track * row.share))
            row.bar:SetShown(row.share > 0)
            y = y + ROW
        end
        return y
    end
    put(self.titles.texts, 0, top)
    local below = bars(self.texts, self.textCount, 0, top + 26) + 18
    put(self.titles.outcomes, 0, below)
    below = bars(self.outcomes, self.outcomeCount, 0, below + 26)
    local x, y = 0, below + 18
    if columns == 4 then
        x, y = half + GAP, top
    end
    put(self.titles.zones, x, y)
    put(self.empty, x, y + 32)
    y = bars(self.zones, self.zoneCount, x, y + 26) + (self.zoneCount == 0 and 34 or 0)
    y = math.max(below, y) + 20
    put(self.titles.people, 0, y)
    local cell = math.min(86, math.floor(width * 0.12))
    local numbers = width - 4 * cell
    local presence = width >= 620
    self.heads.presence:SetShown(presence)
    local first = presence and math.floor(numbers * 0.6) or numbers
    put(self.heads.presence, first, y + 6)
    for index, key in ipairs(personFields) do
        put(self.heads[key], numbers + (index - 1) * cell, y + 6, cell - 4)
    end
    y = y + 26
    for index = 1, self.peopleCount do
        local row = self.people[index]
        put(row, 0, y, width)
        row.name:SetWidth(first - 12)
        row.presence:SetShown(presence)
        row.presence:ClearAllPoints()
        row.presence:SetPoint("LEFT", first, 0)
        for column, key in ipairs(personFields) do
            row[key]:ClearAllPoints()
            row[key]:SetPoint("LEFT", numbers + (column - 1) * cell, 0)
            row[key]:SetWidth(cell - 4)
        end
        y = y + ROW + 10
    end
    Widgets.fitScroll(self.scroll, y + 8)
end
