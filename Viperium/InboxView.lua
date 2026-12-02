local _, addon = ...
local View = {}
View.__index = View
addon.InboxView = View
local L, Notice, button = addon.L, addon.Notifications, addon.Widgets.button
local size = 8

function View.new(core, frame, heading, open)
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -12)
    pane:SetSize(455, 315)
    local self = setmetatable({ core = core, pane = pane, page = 1, cards = {} }, View)
    local empty = pane:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    empty:SetPoint("TOPLEFT", 4, -31)
    empty:SetText(L.noNotifications)
    self.empty = empty
    local summary = pane:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    summary:SetPoint("TOPLEFT", 4, -33)
    self.summary = summary
    local menu = CreateFrame("DropdownButton", nil, pane, "WowStyle1DropdownTemplate")
    menu:SetSize(220, 24)
    menu:SetPoint("TOPLEFT", 0, 0)
    menu:SetDefaultText(L.noticeSettings)
    menu:SetupMenu(function(_, root)
        if not core.settings then
            return
        end
        local settings = Notice.preferences(core.settings, true)
        for _, category in ipairs(Notice.categories) do
            local mode = Notice.categoryMode(core.settings, category)
            local group = root:CreateButton(L.noticeCategories[category] .. " · " .. L[mode])
            for _, value in ipairs({ "popup", "center", "off" }) do
                group:CreateButton(L[value], function()
                    settings[category] = value
                    self:refresh()
                end)
            end
        end
        root:CreateButton(
            L.noticePosition .. " · " .. L[settings.bottom and "noticeBottom" or "noticeTop"],
            function()
                settings.bottom = not settings.bottom
            end
        )
        root:CreateButton(L.noticeDuration:format(settings.duration or 5), function()
            settings.duration = ({ [3] = 5, [5] = 8, [8] = 3 })[settings.duration or 5] or 5
        end)
        root:CreateButton(settings.sound and L.noticeSoundOn or L.noticeSoundOff, function()
            settings.sound = not settings.sound
        end)
    end)
    self.previous = button(pane, L.membersPrevious, 100, function()
        self.page = self.page - 1
        self:refresh()
    end)
    self.next = button(pane, L.membersNext, 100, function()
        self.page = self.page + 1
        self:refresh()
    end)
    self.previous:SetPoint("TOPLEFT", 236, 0)
    self.next:SetPoint("TOPLEFT", 343, 0)
    for index = 1, size do
        local card
        card = button(pane, "", 448, function()
            local notice = card.notice
            if notice and Notice.visible(core, notice) then
                notice.read = true
                open(notice)
                self:refresh()
            end
        end)
        card:SetPoint("TOPLEFT", 0, -52 - (index - 1) * 28)
        self.cards[index] = card
    end
    return self
end

function View:refresh()
    local core = self.core
    local rows, offline = {}, 0
    for _, entry in ipairs(Notice.list(core.settings, core.character, core.platform:serverTime())) do
        if Notice.visible(core, entry) then
            rows[#rows + 1] = entry
            if entry.offline and not entry.read then
                offline = offline + 1
            end
        end
    end
    local pages = math.max(1, math.ceil(#rows / size))
    self.page = math.max(1, math.min(self.page, pages))
    self.previous:SetEnabled(self.page > 1)
    self.next:SetEnabled(self.page < pages)
    self.empty:SetShown(#rows == 0)
    self.summary:SetShown(offline > 0)
    self.summary:SetText(offline > 0 and L.noticeOffline:format(offline) or "")
    for index, card in ipairs(self.cards) do
        local entry = rows[#rows - (self.page - 1) * size - index + 1]
        card.notice = entry
        card:SetShown(entry ~= nil)
        if entry then
            local title = Notice.text(entry.key, entry.subject, entry.points)
            local count = entry.count and entry.count > 1 and (" ×%d"):format(entry.count) or ""
            card:SetText((entry.read and "" or "• ") .. title .. count)
        end
    end
end
