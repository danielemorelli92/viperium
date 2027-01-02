local _, addon = ...
local L, Theme = addon.L, addon.Theme
local View, Words = addon.PadCalendar, addon.CalendarWords
local colors, texts = Theme.colors, L.raidReport

-- What a raid evening was, as the last chapter of its event with the joystick: the bosses
-- and who was there on the left, the loot after them, and on the right the way to the
-- guide of the boss to look at again. What is known is read as in CalendarReportView.lua.

function View:buildReport()
    self.evening = addon.PadCard.new(self.core, self.pane, self.parent, self.heading, function(chapter)
        self:openChapter(chapter)
    end)
    self.report = self.evening.pane
end

-- How a boss went, in words: there is no room for a square for each try.
local function wentOf(boss)
    if boss.killedAt then
        local hour = Words.hour(boss.killedAt)
        return boss.tries > 1 and texts.atLast:format(hour, boss.tries) or texts.atOnce:format(hour)
    elseif boss.tries > 0 then
        return addon.Widgets.counted(texts.failed, boss.tries)
    end
    return texts.untried
end

function View:refreshReport(record)
    local report = self:reportOf(record)
    local data = self:readReport(record, report)
    local bosses, present, loot = {}, {}, {}
    for index, boss in ipairs(data.bosses) do
        bosses[index] = {
            boss.killedAt and "check" or boss.tries > 0 and "close" or "ring",
            boss.name,
            wentOf(boss),
            boss.tries == 0 and colors.muted or nil,
        }
    end
    for index, member in ipairs(data.present) do
        present[index] = { "members", member.name, L.calendarRoles[member.role], member.color }
    end
    for index, piece in ipairs(data.loot) do
        loot[index] = { piece.item, piece.name, piece.who .. (piece.why ~= "" and " · " .. piece.why or "") }
    end
    local parts = {
        { texts.bosses, bosses, 2 },
        { texts.present .. "  " .. data.count, present, 2 },
    }
    if loot[1] then
        parts[3] = { texts.loot .. "  " .. addon.Widgets.counted(texts.pieces, #loot), loot, 2 }
    end
    local seen = data.next
    if self.eveningRaid ~= report.raid then
        self.eveningRaid, self.eveningSubject = report.raid, addon.Art.dungeonSubject(report.raid)
    end
    self.evening:draw({
        title = data.name,
        text = data.when .. " · " .. data.text,
        subject = self.eveningSubject,
        chapters = self:chaptersOf(record),
        chapter = "report",
        note = data.absent,
        parts = parts,
        actions = {
            { title = texts.nextTime },
            seen and { text = texts.again:format(seen.name) } or nil,
            {
                seen and texts.strategy or L.raidReady.fights,
                function()
                    self.go.fights(report.raid, seen and seen.id)
                end,
                gold = true,
            },
        },
    })
end
