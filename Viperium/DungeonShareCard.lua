local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, texts = Theme.colors, L.dungeonShare
-- The small window with the quests to share: one row for each, with who can
-- take it and the button. DungeonShare decides what is in it and when.
local Card = {}
Card.__index = Card
addon.DungeonShareCard = Card

local Window = addon.GuideWindow
local WIDTH, HEADER, PAD, ROW, BUTTON = 340, Window.header, 12, 44, 88
local MAX_ROWS = 5

function Card.new(ui, share)
    return setmetatable({ ui = ui, core = ui.core, share = share }, Card)
end

function Card:saved(create)
    local settings = self.core.settings
    if settings and create and type(settings.dungeonShareCard) ~= "table" then
        settings.dungeonShareCard = {}
    end
    return settings and type(settings.dungeonShareCard) == "table" and settings.dungeonShareCard or nil
end

local function build(self)
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:SetFrameStrata("MEDIUM")
    Theme.solid(frame)
    frame:SetWidth(WIDTH)
    Window.ground(frame)
    local header = Window.addHeader(frame, {
        icon = "quest",
        move = L.dungeonWalk.move,
        closeTip = texts.close,
        close = function()
            self.share:dismiss()
        end,
    })
    frame.dismiss = frame.close
    Theme.setText(frame.heading, texts.title)
    -- By default under the arrow, away from Seguimi on the left.
    frame.place = Window.movable(frame, header, {
        saved = function(create)
            return self:saved(create)
        end,
        x = 0,
        y = 0.26,
    })
    frame.rows = {}
    for index = 1, MAX_ROWS do
        local row = CreateFrame("Frame", nil, frame)
        row:SetPoint("TOPLEFT", PAD, -(HEADER + 6 + (index - 1) * ROW))
        row:SetPoint("RIGHT", -PAD, 0)
        row:SetHeight(ROW)
        if index > 1 then
            Theme.line(row, "TOP", colors.divider)
        end
        row.name = Theme.text(row, "body", colors.goldBright)
        row.name:SetPoint("TOPLEFT", 0, -7)
        row.name:SetPoint("RIGHT", -(BUTTON + 10), 0)
        row.name:SetWordWrap(false)
        row.to = Theme.text(row, "meta", colors.text)
        row.to:SetPoint("TOPLEFT", 0, -25)
        row.to:SetPoint("RIGHT", -(BUTTON + 10), 0)
        row.to:SetWordWrap(false)
        row.share = Theme.button(row, texts.share, BUTTON, 24, function()
            self.share:send(row.entry)
        end, true)
        row.share:SetPoint("RIGHT", 0, 0)
        Theme.buttonFont(row.share, "meta")
        frame.rows[index] = row
    end
    frame.more = Theme.text(frame, "meta", colors.secondary)
    frame:Hide()
    self.frame = frame
    return frame
end

function Card:close()
    if self.frame then
        self.frame:Hide()
    end
end

local function names(to)
    local list = {}
    for index, member in ipairs(to) do
        list[index] = Widgets.display(member.name)
    end
    return table.concat(list, ", ")
end

--- Shows the rows of DungeonShare; `sent` has the quests just shared.
function Card:open(key, rows, sent)
    local frame = self.frame or build(self)
    Window.setPicture(frame, addon.Art.dungeonFiles(self.core.platform, key, nil, "wide"), WIDTH)
    local able = addon.DungeonShare.able(self.core.platform)
    local shown = math.min(#rows, MAX_ROWS)
    for index, row in ipairs(frame.rows) do
        local entry = rows[index]
        row.entry = entry
        row:SetShown(entry ~= nil)
        if entry then
            local done = sent[entry.id] ~= nil
            Theme.setText(row.name, Widgets.display(entry.name))
            Theme.setText(row.to, texts.to:format(names(entry.to)))
            Theme.setText(row.share, done and texts.sent or texts.share)
            Theme.styleButton(row.share, done and "secondary" or "primary", true)
            row.share:SetEnabled(not done)
            row.share:SetShown(able)
        end
    end
    local height = HEADER + 6 + shown * ROW + 6
    frame.more:SetShown(#rows > shown)
    if #rows > shown then
        local rest = #rows - shown
        Theme.setText(frame.more, rest == 1 and texts.moreOne or texts.more:format(rest))
        frame.more:ClearAllPoints()
        frame.more:SetPoint("TOPLEFT", PAD, -height)
        height = height + 22
    end
    frame:SetHeight(height)
    frame.place()
    frame:Show()
end
