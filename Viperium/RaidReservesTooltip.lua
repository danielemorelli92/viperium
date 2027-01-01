local _, addon = ...
-- The line on an item that drops in the next raid of the player: who has
-- reserved it, or that the guild keeps it. While the choices are secret, only
-- how many there are.
local L, Theme = addon.L, addon.Theme
local colors = Theme.colors
local Reserves = addon.RaidReserves
local Tooltip = {}
Tooltip.__index = Tooltip
addon.RaidReservesTooltip = Tooltip

-- Seconds a reading of the raid serves the items the pointer meets.
local fresh, maxNames = 5, 6

function Tooltip.new(core)
    return setmetatable({ core = core }, Tooltip)
end

function Tooltip:board(at)
    if not self.at or at - self.at >= fresh or at < self.at or self.character ~= self.core.character then
        self.at, self.character = at, self.core.character
        local coming = Reserves.next(self.core, at)
        self.record = coming and coming.record
        self.read = coming and Reserves.read(self.core, coming.record, at)
    end
    return self.read, self.record
end

--- The rows for an item: { caption, words, warm }, none when it is not spoken for.
function Tooltip:rows(id, at)
    local board, record = self:board(at)
    if not board then
        return {}
    end
    local text, rows = L.reserves, {}
    local wanted, reason = board.byItem[id] or {}, board.hard[id]
    if reason then
        rows[1] = { text.hard, addon.CalendarView.ui.keptWords(board, id) }
    elseif #wanted > 0 then
        if Reserves.secret(board.rules) then
            rows[1] = { text.booked, tostring(#wanted) }
        else
            local shown = {}
            for index = 1, math.min(maxNames, #wanted) do
                shown[index] = wanted[index]
            end
            local names = addon.CalendarView.ui.reserveNames(shown)
            if #wanted > maxNames then
                names = names .. " +" .. #wanted - maxNames
            end
            rows[1] = { text.bookedBy, names }
        end
    else
        return rows
    end
    -- A raid of another day says which one it is.
    local Date = addon.CalendarDate
    local start = record.current.start
    if Date.midnight(Date.toRome(start)) > Date.midnight(Date.toRome(at)) then
        local raid = addon.DungeonCatalogue.name(self.core.platform, board.rules.raid)
        rows[2] = {
            text.tooltipRaid:format(
                raid,
                addon.CalendarWords.shortDate(Date.midnight(Date.toRome(start)), at)
            ),
        }
    end
    return rows
end

function Tooltip:describe(tooltip, id)
    local core = self.core
    local at = core.platform:serverTime()
    if addon.releaseBlocked or not at or not core:ready() then
        return
    end
    local gold, text, muted = colors.goldTitle, colors.text, colors.muted
    for _, row in ipairs(self:rows(id, at)) do
        if row[2] then
            tooltip:AddDoubleLine(row[1], row[2], gold[1], gold[2], gold[3], text[1], text[2], text[3])
        else
            tooltip:AddLine(row[1], muted[1], muted[2], muted[3])
        end
    end
end
