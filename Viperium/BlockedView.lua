local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors, sizes = Theme.colors, Theme.sizes
local View = {}
View.__index = View
addon.BlockedView = View

-- Diagnostica > Blocchi: what the client refused to the addon on this account
-- (GameWindows.lua) and the sweep that looks for the cause (BlockedSweep.lua).
-- What the other members met arrives in Differenze.
function View.new(core, parent)
    local frame = CreateFrame("Frame", nil, parent)
    local self = setmetatable({ core = core, frame = frame }, View)
    self.run = Theme.actionButton(frame, "primary", L.blockedRun, 160, function()
        self.sweep = self.sweep
            or addon.BlockedSweep.new(core, addon.GameWindows.ui, function()
                self:refresh()
            end)
        local refusal = self.sweep:start()
        self.message = refusal and L[refusal] or nil
        self:refresh()
    end, 32)
    self.run:SetPoint("TOPRIGHT")
    self.note = Theme.text(frame, "meta", colors.secondary)
    self.note:SetPoint("TOPLEFT", 0, -2)
    self.note:SetPoint("RIGHT", self.run, "LEFT", -12, 0)
    self.note:SetWordWrap(true)
    self.note:SetHeight(32)
    self.note:SetJustifyV("TOP")
    self.table = addon.DiagnosticsView.scrollTable(frame, {
        { caption = L.blockedWhere, width = 190, color = colors.text },
        { caption = L.diagnosticsDetail, color = colors.secondary, reserve = 120 },
        { caption = L.diagnosticsOutcome, width = 100, chip = true },
    })
    self.table:SetPoint("TOPLEFT", 0, -34 - sizes.gap)
    self.table:SetPoint("BOTTOMRIGHT")
    self.empty = Theme.text(self.table, "body", colors.muted)
    self.empty:SetPoint("TOP", 0, -70)
    self.empty:SetText(L.blockedEmpty)
    return self
end

-- With the place in the code of the client, when it was told.
local function detail(row)
    local text = addon.ReportList.blocked(row.method, row.event, row.page, row.after, row.gamepad)
    local near = type(row.events) == "string" and L.blockedHappened[row.events:match("^%a+")]
    text = near and L.blockedEvents:format(text, near) or text
    local from = type(row.from) == "string" and row.from:match("^[^,]+")
    return from and L.blockedFrom:format(text, from) or text
end

function View:rows()
    local rows = {}
    for _, row in ipairs(self.sweep and self.sweep.rows or {}) do
        rows[#rows + 1] = {
            row.name,
            row.marks[1] and L.blockedMarks:format(table.concat(row.marks, ", "))
                or row.refused and L.blockedHere
                or row.state == "skipped" and L.blockedNothing
                or "",
            state = row.state,
            chip = row.state == "error" and (row.marks[1] and L.blockedFound or L.blockedRefused)
                or row.state == "ok" and L.diagnosticsStates.ok
                or L.blockedSkipped,
        }
    end
    local at = self.core.platform:serverTime()
    for _, row in ipairs(addon.GameWindows.list()) do
        -- What an older version did wrong says nothing of this one.
        if row.version == nil or row.version == addon.version then
            rows[#rows + 1] = {
                at and row.at and addon.CalendarWords.shortMoment(row.at, at) or "",
                detail(row),
                state = "error",
                chip = (row.count or 1) == 1 and L.blockedOnce or L.blockedTimes:format(row.count),
            }
        end
    end
    return rows
end

function View:refresh()
    Theme.setText(self.note, self.message or L.blockedNote)
    self.note:SetTextColor(unpack(self.message and colors.goldTitle or colors.secondary))
    local rows = self:rows()
    self.table.fill(rows)
    self.empty:SetShown(#rows == 0)
end
