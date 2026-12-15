local _, addon = ...
local View = {}
View.__index = View
addon.AnnouncementsView = View
local L, button = addon.L, addon.Widgets.button
local Theme, colors = addon.Theme, addon.Theme.colors

local function edit(pane, width, max, x, y)
    local field = CreateFrame("EditBox", nil, pane, "InputBoxTemplate")
    field:SetSize(width, 24)
    field:SetMaxLetters(max)
    field:SetAutoFocus(false)
    field:SetPoint("TOPLEFT", x, y)
    return field
end

function View.new(core, frame, heading)
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -14)
    pane:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -24, 16)
    local self = setmetatable({ core = core, pane = pane, rows = {}, page = 1 }, View)
    local function text(x, y)
        local label = pane:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        label:SetPoint("TOPLEFT", x, y)
        return label
    end
    local preview = Theme.plate(pane)
    preview:SetPoint("TOPLEFT", 0, -149)
    preview:SetPoint("TOPRIGHT", -4, -149)
    preview:SetHeight(66)
    self.body = Theme.label(preview, "GameFontHighlight", colors.text)
    self.body:SetPoint("TOPLEFT", 12, -9)
    self.body:SetPoint("BOTTOMRIGHT", -12, 8)
    self.body:SetJustifyH("LEFT")
    self.body:SetJustifyV("TOP")
    self.body:SetWordWrap(true)
    self.message = edit(pane, 440, 180, 5, -223)
    addon.Widgets.span(self.message, pane, 5, -223, 8)
    self.hours = edit(pane, 48, 3, 5, -254)
    self.hours:SetNumeric(true)
    self.hours:SetText("24")
    self.hoursLabel = text(59, -261)
    self.hoursLabel:SetText(L.announcementHours)
    self.new = button(pane, L.announcementNew, 165, function()
        self.selected = nil
        self.message:SetText("")
        self.status:SetText("")
        self:refresh()
    end)
    self.new:SetPoint("TOPLEFT", 0, 0)
    self.save = Theme.primaryButton(pane, L.announcementPublish, 140, function()
        local status =
            core.announcements:save(self.message:GetText(), tonumber(self.hours:GetText()), self.selected)
        self.status:SetText(L[status])
        if status == "announcementSaved" then
            self.selected = nil
            self.message:SetText("")
        end
        self:refresh()
    end)
    self.save:SetHeight(29)
    self.save:SetPoint("TOPRIGHT", -4, -253)
    self.remove = button(pane, L.announcementWithdraw, 140, function()
        if self.selected then
            local status = core.announcements:save("", nil, self.selected, true)
            self.status:SetText(L[status])
            if status == "announcementRemoved" then
                self.selected = nil
                self.message:SetText("")
            end
            self:refresh()
        end
    end)
    self.remove:SetPoint("RIGHT", self.save, "LEFT", -8, 0)
    self.status = text(2, -287)
    self.previous = button(pane, L.membersPrevious, 105, function()
        self.page = self.page - 1
        self:refresh()
    end)
    self.next = button(pane, L.membersNext, 105, function()
        self.page = self.page + 1
        self:refresh()
    end)
    self.previous:SetPoint("RIGHT", self.next, "LEFT", -8, 0)
    self.next:SetPoint("TOPRIGHT", -4, 0)
    for index = 1, 4 do
        local row
        row = Theme.button(pane, "", 446, 24, function()
            if row.record then
                self:select(row.record)
            end
        end)
        addon.Widgets.span(row, pane, 0, -28 - (index - 1) * 27, 4)
        self.rows[index] = row
    end
    return self
end

function View:select(row)
    self.selected = row
    self.message:SetText(row.text)
    self.status:SetText("")
    self:refresh()
end

function View:refresh()
    local core, service = self.core, self.core.announcements
    local at = core.platform:serverTime()
    local ready = at and core:verified()
    if ready then
        service:touch()
    end
    local rows = ready and service:list(at) or {}
    local pages = math.max(1, math.ceil(#rows / #self.rows))
    self.page = math.max(1, math.min(self.page, pages))
    self.previous:SetEnabled(self.page > 1)
    self.next:SetEnabled(self.page < pages)
    self.previous:SetShown(pages > 1)
    self.next:SetShown(pages > 1)
    for index, widget in ipairs(self.rows) do
        local row = rows[(self.page - 1) * #self.rows + index]
        widget.record = row
        widget:SetShown(row ~= nil)
        if row then
            local author = core.roster.members[row.owner]
            widget:SetText(
                addon.Widgets.display(row.text) .. "  ·  " .. addon.Widgets.display(author.target or L.none)
            )
            widget.fill:SetColorTexture(unpack(row == self.selected and colors.selected or colors.surface))
        end
    end
    local active = ready and self.selected and service:get(self.selected.owner .. ":" .. self.selected.id, at)
    local publish = ready and core.policy:displayCan("publishAnnouncement")
    local editOwn = publish and (not self.selected or active and active.owner == core.character)
    local withdraw = active and (editOwn or core.policy:displayCan("moderatePublic"))
    local body = #rows == 0 and L.announcementEmpty or L.announcementSelect
    if active then
        body = addon.Widgets.display(active.text)
            .. "\n"
            .. L.announcementExpiry:format(addon.CalendarDate.formatRome(active.expires))
    end
    self.body:SetText(body)
    self.new:SetShown(publish == true)
    self.message:SetShown(editOwn == true)
    self.hours:SetShown(publish == true and not self.selected)
    self.hoursLabel:SetShown(publish == true and not self.selected)
    self.remove:SetShown(not not withdraw)
    self.save:SetShown(editOwn == true)
end
