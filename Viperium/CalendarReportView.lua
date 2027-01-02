local _, addon = ...
-- What a raid evening of the guild was, as the second tab of the page of its event: the
-- bosses with a square for each try, who was there, who had what and the boss to look at
-- again. What is known comes from RaidReport.lua; the loot is the one this client has seen
-- (LootLog.lua), so who was not there has no such block. No damage and no healing.
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, display = Theme.colors, Widgets.display
local Report, Event, Words = addon.RaidReport, addon.CalendarEvent, addon.CalendarWords
local View = addon.CalendarView
local texts = L.raidReport

local top, heroHeight, between, headHeight = 38, 96, 36, 34
local bossHeight, memberHeight, pieceHeight, nextHeight = 36, 26, 34, 44
-- The squares of a boss: their side, the step and how many before their number is written.
local side, step, mostSquares = 12, 16, 10
local timeWidth = 92

local line = Theme.textLine

-- What is known of an evening ------------------------------------------------------------

--- The report of the evening of an event, nil without one.
function View:reportOf(record)
    local service = self.core.raidReport
    return service and record.current.kind == "raid" and service:of(self.key) or nil
end

--- Whether nothing is left to choose: the hour of the event is over, and the raid too when
--- it goes on for longer.
function View:reportOver(record, report)
    local at = self.core.platform:serverTime() or 0
    return not Event.live(record.current, at) and at - report.to > 3600
end

-- The bosses in the order of the guide and how many have fallen.
local function bossRows(report)
    local rows, fallen = {}, 0
    for index, boss in ipairs(Report.bosses(report.raid)) do
        local seen = report.bosses[boss.id]
        fallen = fallen + (seen and seen.killedAt and 1 or 0)
        rows[index] = {
            id = boss.id,
            name = display(boss.name),
            tries = seen and seen.tries or 0,
            killedAt = seen and seen.killedAt,
        }
    end
    return rows, fallen
end

-- The boss to look at again: the first one tried that still stands or, when all those
-- tried have fallen, the one that took the most.
local function again(rows)
    local hardest
    for _, row in ipairs(rows) do
        if row.tries > 0 and not row.killedAt then
            return row
        elseif row.tries > (hardest and hardest.tries or 1) then
            hardest = row
        end
    end
    return hardest
end

-- The role of a member that evening: the one of the answer, else the one they play.
local roles = { TANK = "T", HEALER = "H", DAMAGER = "D" }
local function roleOf(core, record, guid)
    local answer = record.responses[guid]
    if answer and answer.status ~= "N" and Event.asksRole(record.current) then
        return answer.role
    end
    local profile = core.profiles and core.profiles:memberProfile(guid)
    local combat = profile and type(profile.combat) == "table" and profile.combat
    return combat and roles[addon.Profile.playedRole(combat) or combat.role] or nil
end

local function memberRow(core, guid, role)
    local member = core.roster.members[guid]
    return {
        guid = guid,
        role = role,
        classID = member.classID,
        name = Widgets.memberName(member),
        color = Theme.classColor(member.classID),
    }
end

-- Who was there, by role, and how many are not of the guild: also who has left it since.
local function presentRows(core, record, report)
    local rows, outside = {}, report.outside
    for guid in pairs(report.present) do
        if core.roster.members[guid] then
            rows[#rows + 1] = memberRow(core, guid, roleOf(core, record, guid))
        else
            outside = outside + 1
        end
    end
    local place = { T = 1, H = 2, D = 3 }
    table.sort(rows, function(a, b)
        local first, second = place[a.role] or 4, place[b.role] or 4
        if first ~= second then
            return first < second
        end
        return a.name == b.name and a.guid < b.guid or a.name < b.name
    end)
    return rows, outside
end

-- Who had a seat and was not there, in a line for who organizes.
local function absentLine(core, record, report)
    local names = {}
    for _, seat in ipairs((core.calendar:lineup(record, record.current.start))) do
        if seat.status == "C" and not report.present[seat.guid] and core.roster.members[seat.guid] then
            local row = memberRow(core, seat.guid)
            names[#names + 1] = Theme.colored(row.name, row.color)
        end
    end
    return names[1] and texts.absent[#names == 1 and 1 or 2]:format(table.concat(names, ", ")) or nil
end

-- The pieces this client has seen given in those hours, in the order they came out.
local function lootRows(core, report)
    local night, rows, Kit = core.lootNight, {}, addon.LootKit
    for _, evening in ipairs(night and night:evenings() or {}) do
        if addon.LootNight.raidOf(evening) == report.raid then
            for _, piece in ipairs(night:pieces(nil, evening)) do
                local given = piece.state ~= "N" and (piece.target or piece.state == "B")
                if given and piece.at >= report.from - Report.early and piece.at <= report.to + 7200 then
                    local bank = piece.state == "B"
                    rows[#rows + 1] = {
                        item = piece.item,
                        name = Kit.itemName(core, piece.item),
                        who = bank and L.lootNight.bankLine or Kit.name(night, piece.target, evening),
                        why = not bank and Kit.reason(piece) or "",
                        at = piece.at,
                        id = piece.id,
                    }
                end
            end
        end
    end
    table.sort(rows, function(a, b)
        return a.at < b.at or a.at == b.at and a.id < b.id
    end)
    return rows
end

--- All there is to say of an evening, for the mouse and for the joystick:
---   name, when, text        over its picture
---   bosses                  { id, name, tries, killedAt }, in the order of the guide
---   present, count          { guid, name, color, role } by role, and how many in words
---   absent                  a line, for who organizes
---   loot, next              { item, name, who, why } and the boss to look at again
function View:readReport(record, report)
    local core = self.core
    local bosses, fallen = bossRows(report)
    local present, outside = presentRows(core, record, report)
    local day = Words.sentence(Words.day(report.from))
    local from, to = Words.hour(report.from), Words.hour(report.to)
    local people = outside > 0 and texts.together:format(#present + outside, #present)
        or texts.allGuild:format(#present)
    local count = Widgets.counted(texts.guild, #present)
    return {
        name = display(addon.DungeonCatalogue.name(core.platform, report.raid)),
        when = from == to and texts.hour:format(day, from) or texts.hours:format(day, from, to),
        text = texts.fallen:format(fallen, #bosses) .. " · " .. people,
        bosses = bosses,
        present = present,
        count = outside > 0 and count .. ", " .. Widgets.counted(texts.outside, outside) or count,
        absent = self.service:canAct(record.current, true) and absentLine(core, record, report) or nil,
        loot = lootRows(core, report),
        next = again(bosses),
    }
end

-- The page ---------------------------------------------------------------------------------

local function take(pool, index, make, parent)
    pool[index] = pool[index] or make(parent)
    pool[index]:Show()
    return pool[index]
end

local function spare(pool, from)
    for index = from, #pool do
        pool[index]:Hide()
    end
end

-- A disc, or a ring when `hollow`.
local function dot(parent)
    local sign = CreateFrame("Frame", nil, parent)
    sign:SetSize(12, 12)
    sign.disc = Theme.disc(sign, 12, colors.successText, "ARTWORK", 0)
    sign.disc:SetPoint("CENTER", 0, 0)
    sign.hole = Theme.disc(sign, 8, colors.content, "ARTWORK", 1)
    sign.hole:SetPoint("CENTER", 0, 0)
    return sign
end

local function bossRow(parent)
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(bossHeight)
    row.dot = dot(row)
    row.dot:SetPoint("LEFT", 2, 0)
    row.name = line(row, "body", colors.text)
    row.name:SetPoint("LEFT", 26, 0)
    row.time = line(row, "meta", colors.secondary, true)
    row.time:SetPoint("RIGHT")
    row.many = line(row, "meta", colors.secondary, true)
    row.many:SetPoint("RIGHT", -timeWidth, 0)
    row.squares = {}
    Theme.line(row, "BOTTOM", colors.divider)
    return row
end

local function memberBox(parent)
    local box = CreateFrame("Frame", nil, parent)
    box:SetHeight(memberHeight)
    Theme.roundBox(box, colors.surface, colors.divider, memberHeight)
    box.name = line(box, "body", colors.text)
    box.name:SetPoint("LEFT", 9, 0)
    box.role = line(box, "meta", colors.secondary, true)
    box.role:SetPoint("RIGHT", -9, 0)
    return box
end

local function pieceRow(parent)
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(pieceHeight)
    row.slot = Theme.itemSlot(row, 26)
    row.slot:SetPoint("LEFT")
    row.name = line(row, "body", colors.text)
    row.name:SetPoint("LEFT", 36, 0)
    row.who = line(row, "body", colors.text)
    row.why = line(row, "meta", colors.secondary, true)
    row.why:SetPoint("RIGHT")
    Theme.line(row, "BOTTOM", colors.divider)
    return row
end

-- The title of a part with a few words at the end of its line.
local function head(parent, title)
    local part = CreateFrame("Frame", nil, parent)
    part:SetHeight(headHeight)
    part.title = Theme.blockTitle(part, title)
    part.title:SetPoint("TOPLEFT")
    part.count = line(part, "meta", colors.secondary, true)
    part.count:SetPoint("TOPRIGHT", 0, -5)
    return part
end

function View:buildReport()
    local page = View.ui.frame(self.pane)
    self.report = page
    page.back = Theme.pageBack(page, L.calendarBack, function()
        self:openBoard()
    end)
    page.back:SetPoint("TOPLEFT")
    local band = addon.PageParts.band(page, self.core, heroHeight, 0.62)
    band:SetPoint("TOPLEFT", 0, -top)
    band:SetPoint("TOPRIGHT", 0, -top)
    page.band = band
    page.when = line(band.top, "body", colors.mint)
    page.when:SetPoint("TOPLEFT", 18, -13)
    page.name = line(band.top, "banner", colors.goldBright)
    page.name:SetPoint("TOPLEFT", 18, -34)
    page.text = line(band.top, "body", colors.railText)
    page.text:SetPoint("BOTTOMLEFT", 18, 13)
    page.scroll = Widgets.scrollFrame(page)
    page.scroll:ClearAllPoints()
    page.scroll:SetPoint("TOPLEFT", 0, -top - heroHeight - 16)
    page.scroll:SetPoint("BOTTOMRIGHT", -14, 0)
    local content = page.scroll.content
    page.heads = {
        bosses = head(content, texts.bosses),
        present = head(content, texts.present),
        loot = head(content, texts.loot),
        next = head(content, texts.nextTime),
    }
    page.heads.bosses.count:SetText(texts.tries)
    page.bosses, page.present, page.loot = {}, {}, {}
    page.legend = Theme.text(content, "meta", colors.muted)
    page.legend:SetText(texts.legend)
    page.absent = Theme.text(content, "meta", colors.secondary)
    for _, words in ipairs({ page.legend, page.absent }) do
        words:SetWordWrap(true)
    end
    local box = CreateFrame("Frame", nil, content)
    box:SetHeight(nextHeight)
    Theme.roundBox(box, colors.surface, colors.frame, nextHeight)
    box.text = line(box, "body", colors.text)
    box.text:SetPoint("LEFT", 14, 0)
    box.guide = Theme.actionButton(box, "secondary", texts.strategy, 96, function()
        self.go.fights(box.raid, box.boss)
    end, 30)
    box.guide:SetPoint("RIGHT", -9, 0)
    box.text:SetPoint("RIGHT", box.guide, "LEFT", -12, 0)
    page.again = box
end

-- One hollow square for each try that failed and a full one for the last.
local function drawTries(row, boss)
    local shown = boss.tries <= mostSquares and boss.tries or 0
    row.many:SetText(boss.tries > mostSquares and texts.many:format(boss.tries) or "")
    for index = 1, math.max(shown, #row.squares) do
        local square = row.squares[index]
        if index <= shown and not square then
            square = Theme.swatch(row, colors.dangerText, side, true)
            row.squares[index] = square
        end
        square:SetShown(index <= shown)
        if index <= shown then
            local won = boss.killedAt ~= nil and index == shown
            Theme.setSwatch(square, won and colors.successText or colors.dangerText, not won)
            square:ClearAllPoints()
            square:SetPoint("RIGHT", row, "RIGHT", -timeWidth - (shown - index) * step, 0)
        end
    end
    return shown > 0 and shown * step or boss.tries > 0 and 84 or 0
end

local function drawBosses(page, data, put, x, width)
    local y = headHeight
    put(page.heads.bosses, x, 0, width)
    for index, boss in ipairs(data.bosses) do
        local row = take(page.bosses, index, bossRow, page.scroll.content)
        put(row, x, y, width)
        local down, tried = boss.killedAt ~= nil, boss.tries > 0
        local color = down and colors.successText or tried and colors.dangerText or colors.muted
        row.dot.disc:SetVertexColor(unpack(color))
        row.dot.hole:SetShown(not down)
        local time = down and Words.hour(boss.killedAt) or tried and texts.standing or texts.untried
        Theme.setText(row.time, time)
        row.time:SetTextColor(unpack(down and colors.secondary or color))
        row.name:SetTextColor(unpack(tried and colors.text or colors.muted))
        local taken = drawTries(row, boss)
        Theme.fitText(row.name, boss.name, "body", width - 26 - timeWidth - taken - 10)
        row.name:SetWidth(width - 26 - timeWidth - taken - 10)
        y = y + bossHeight
    end
    spare(page.bosses, #data.bosses + 1)
    put(page.legend, x, y + 12, width)
    return y + 12 + math.ceil(page.legend:GetStringHeight() or 14)
end

local function drawPresent(page, data, put, x, y, width)
    put(page.heads.present, x, y, width)
    Theme.setText(page.heads.present.count, data.count)
    y = y + headHeight
    local each = math.floor((width - 8) / 2)
    for index, member in ipairs(data.present) do
        local box = take(page.present, index, memberBox, page.scroll.content)
        put(box, x + (index - 1) % 2 * (each + 8), y + math.floor((index - 1) / 2) * (memberHeight + 4), each)
        Theme.setText(box.role, member.role and L.calendarRoles[member.role] or "")
        box.role:SetTextColor(unpack(member.role and Theme.roleColors[member.role] or colors.secondary))
        local room = each - 24 - (member.role and math.ceil(Theme.textWidth(box.role, 7)) or 0)
        Theme.fitText(box.name, member.name, "body", room)
        box.name:SetWidth(room)
        box.name:SetTextColor(unpack(member.color))
    end
    spare(page.present, #data.present + 1)
    y = y + math.ceil(#data.present / 2) * (memberHeight + 4) + 6
    page.absent:SetShown(data.absent ~= nil)
    if data.absent then
        put(page.absent, x, y, width)
        Theme.setText(page.absent, data.absent)
        y = y + math.ceil(page.absent:GetStringHeight() or 14) + 6
    end
    return y
end

local function drawLoot(page, data, put, x, y, width)
    page.heads.loot:SetShown(data.loot[1] ~= nil)
    spare(page.loot, #data.loot + 1)
    if not data.loot[1] then
        return y
    end
    y = y + 12
    put(page.heads.loot, x, y, width)
    Theme.setText(page.heads.loot.count, Widgets.counted(texts.pieces, #data.loot))
    y = y + headHeight
    -- The piece, who has it and why.
    local name, who = math.floor(width * 0.40) - 36, math.floor(width * 0.30)
    for index, piece in ipairs(data.loot) do
        local row = take(page.loot, index, pieceRow, page.scroll.content)
        put(row, x, y, width)
        local color = Theme.setItemSlot(row.slot, piece.item)
        Theme.fitText(row.name, piece.name, "body", name - 8)
        row.name:SetWidth(name - 8)
        row.name:SetTextColor(unpack(color))
        row.who:SetPoint("LEFT", 36 + name, 0)
        row.who:SetWidth(who - 8)
        Theme.fitText(row.who, piece.who, "body", who - 8)
        row.why:SetWidth(width - 36 - name - who)
        Theme.setText(row.why, piece.why)
        y = y + pieceHeight
    end
    return y
end

local function drawAgain(page, data, raid, put, x, y, width)
    page.heads.next:SetShown(data.next ~= nil)
    page.again:SetShown(data.next ~= nil)
    if not data.next then
        return y
    end
    y = y + 14
    put(page.heads.next, x, y, width)
    y = y + headHeight
    put(page.again, x, y, width)
    page.again.raid, page.again.boss = raid, data.next.id
    Theme.setText(page.again.text, texts.again:format(data.next.name))
    return y + nextHeight + 4
end

function View:refreshReport(record)
    local page, report = self.report, self:reportOf(record)
    local data = self:readReport(record, report)
    Theme.setTrail(page.back, display(record.current.title))
    if page.raid ~= report.raid then
        page.raid = report.raid
        page.band.art:set(addon.Art.dungeonSubject(report.raid))
    end
    Theme.setText(page.when, data.when)
    Theme.setText(page.name, data.name)
    Theme.setText(page.text, data.text)
    local width, put = Widgets.layScroll(page.scroll)
    if not width then
        return
    end
    -- Two columns, or one under the other where the window is narrow.
    local apart = width >= 720
    local left = apart and math.floor((width - between) * 0.49) or width
    local x, right = apart and left + between or 0, apart and width - left - between or width
    local low = drawBosses(page, data, put, 0, left)
    local y = drawPresent(page, data, put, x, apart and 0 or low + 22, right)
    y = drawLoot(page, data, put, x, y, right)
    y = drawAgain(page, data, report.raid, put, x, y, right)
    Widgets.fitScroll(page.scroll, math.max(low, y) + 8)
end
