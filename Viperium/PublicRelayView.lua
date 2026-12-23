local _, addon = ...
local View = {}
View.__index = View
addon.PublicRelayView = View
local L, Widgets = addon.L, addon.Widgets
local Theme, colors = addon.Theme, addon.Theme.colors
local perPage = 6
local rowHeight = 48
local statusColors = {
    relayReceived = colors.mint,
    relayWaiting = colors.sky,
    relayNoPeer = colors.danger,
    relayPartial = colors.gold,
}

local function field(parent, caption)
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(24)
    row.caption = Theme.text(row, "body", colors.muted)
    row.caption:SetPoint("LEFT")
    row.caption:SetWidth(110)
    row.caption:SetText(caption)
    row.value = Theme.text(row, "body", colors.text)
    row.value:SetPoint("LEFT", 116, 0)
    row.value:SetPoint("RIGHT")
    row.value:SetWordWrap(false)
    return row
end

function View.new(core, frame, heading)
    local sizes = Theme.sizes
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -sizes.gap)
    pane:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -sizes.padX, 18)
    local self = setmetatable({ core = core, pane = pane, kind = "A", page = 1, cards = {} }, View)
    local caption = Theme.text(pane, "body", colors.muted)
    caption:SetPoint("TOPLEFT", 0, -9)
    caption:SetText(L.relayCategory)
    local menu = CreateFrame("DropdownButton", nil, pane, "WowStyle1DropdownTemplate")
    menu:SetSize(188, 30)
    menu:SetPoint("LEFT", caption, "RIGHT", 10, 0)
    menu:SetDefaultText(L.relayCategory)
    menu:SetSelectionText(function()
        return L.relayKinds[self.kind]
    end)
    menu:SetupMenu(function(_, root)
        for _, kind in ipairs(addon.RelayRecords.kinds) do
            root:CreateRadio(L.relayKinds[kind], function(value)
                return self.kind == value
            end, function()
                self.kind, self.page, self.selected = kind, 1, nil
                self:refresh()
            end, kind)
        end
    end)
    self.menu = menu
    local query = Theme.actionButton(pane, "primary", L.relayRequest, 140, function()
        local result = core.publicRelay:query(self.kind)
        self.message = result ~= "relayWaiting" and result or nil
        self:refresh()
    end, 34)
    query:SetPoint("LEFT", menu, "RIGHT", 10, 0)
    self.notice = Theme.text(pane, "meta", colors.mint)
    self.notice:SetPoint("TOPRIGHT", 0, -11)
    self.notice:SetPoint("LEFT", query, "RIGHT", 12, 0)
    self.notice:SetJustifyH("RIGHT")
    self.notice:SetWordWrap(false)

    local list = Theme.plate(pane)
    list:SetPoint("TOPLEFT", 0, -34 - sizes.gap)
    self.list = list
    self.section = Theme.section(list, "")
    self.section:SetPoint("TOPLEFT", 1, -1)
    self.section:SetPoint("TOPRIGHT", -1, -1)
    self.section.meta:SetText(L.relayReadOnlyShort)
    self.empty = addon.PageParts.notice(list, "members", 27)
    self.previous = Theme.actionButton(list, "secondary", "<", 32, function()
        self.page = self.page - 1
        self:refresh()
    end, 28)
    self.next = Theme.actionButton(list, "secondary", ">", 32, function()
        self.page = self.page + 1
        self:refresh()
    end, 28)
    self.next:SetPoint("BOTTOMRIGHT", -10, 8)
    self.previous:SetPoint("RIGHT", self.next, "LEFT", -8, 0)
    for index = 1, perPage do
        local row
        row = Theme.tableRow(list, function()
            self.selected = row.copy
            self:refresh()
        end)
        row:SetHeight(rowHeight)
        local top = -27 - (index - 1) * rowHeight
        row:SetPoint("TOPLEFT", 1, top)
        row:SetPoint("TOPRIGHT", -1, top)
        Widgets.itemIcon(row, 28, 12)
        row.title = Theme.text(row, "body", colors.text)
        row.title:SetPoint("TOPLEFT", 50, -8)
        row.title:SetPoint("TOPRIGHT", -12, -8)
        row.title:SetWordWrap(false)
        row.meta = Theme.text(row, "meta", colors.muted)
        row.meta:SetPoint("TOPLEFT", 50, -27)
        row.meta:SetPoint("TOPRIGHT", -12, -27)
        row.meta:SetWordWrap(false)
        self.cards[index] = row
    end

    local detail = Theme.panel(pane, L.relayProvenanceTitle)
    self.detailCard = detail
    self.unselected = addon.PageParts.notice(detail, "activities", sizes.panelHeader)
    self.fields = {
        owner = field(detail.body, L.relayAuthor),
        relay = field(detail.body, L.relayCopiedFrom),
        at = field(detail.body, L.relayOriginalDate),
    }
    self.fields.owner:SetPoint("TOPLEFT")
    self.fields.owner:SetPoint("TOPRIGHT")
    self.fields.relay:SetPoint("TOPLEFT", self.fields.owner, "BOTTOMLEFT", 0, -6)
    self.fields.relay:SetPoint("TOPRIGHT", self.fields.owner, "BOTTOMRIGHT", 0, -6)
    self.fields.at:SetPoint("TOPLEFT", self.fields.relay, "BOTTOMLEFT", 0, -6)
    self.fields.at:SetPoint("TOPRIGHT", self.fields.relay, "BOTTOMRIGHT", 0, -6)
    self.detail = Theme.text(detail.body, "body", colors.secondary)
    self.detail:SetPoint("TOPLEFT", self.fields.at, "BOTTOMLEFT", 0, -12)
    self.detail:SetPoint("TOPRIGHT", self.fields.at, "BOTTOMRIGHT", 0, -12)
    self.detail:SetJustifyV("TOP")
    self.detail:SetWordWrap(true)
    return self
end

local function label(platform, row, kind)
    if kind == "O" or kind == "R" then
        local item, amount = row.label:match("^(%d+):(%d+)$")
        local name =
            Widgets.display(addon.NameCatalog.itemName(platform, tonumber(item)) or L.pickerUnknownItem)
        if kind == "O" then
            return L.relayOrder:format(name, tonumber(amount)), tonumber(item)
        end
        return (amount == "1" and L.relayWish or L.relayOffer):format(name), tonumber(item)
    end
    return Widgets.display(row.label)
end

local function memberName(core, guid)
    local member = core.roster.members[guid]
    return Widgets.display(member and member.target or L.none)
end

function View:layout()
    local width = self.pane:GetWidth() or 0
    local wide = width == 0 or width >= 640
    if self.wide ~= wide then
        self.wide = wide
        local list, detail = self.list, self.detailCard
        list:ClearAllPoints()
        detail:ClearAllPoints()
        list:SetPoint("TOPLEFT", 0, -34 - Theme.sizes.gap)
        if wide then
            detail:SetPoint("TOPRIGHT", 0, -34 - Theme.sizes.gap)
            detail:SetPoint("BOTTOMRIGHT")
            detail:SetWidth(280)
            list:SetPoint("BOTTOMRIGHT", detail, "BOTTOMLEFT", -Theme.sizes.gap, 0)
        else
            detail:SetPoint("BOTTOMLEFT")
            detail:SetPoint("BOTTOMRIGHT")
            detail:SetHeight(150)
            list:SetPoint("BOTTOMRIGHT", detail, "TOPRIGHT", 0, Theme.sizes.gap)
        end
    end
end

function View:refresh()
    local core, relay = self.core, self.core.publicRelay
    self:layout()
    local at = core.platform:serverTime()
    local rows = at and relay:list(self.kind, at) or {}
    local pages = math.max(1, math.ceil(#rows / perPage))
    self.page = math.max(1, math.min(self.page, pages))
    self.previous:SetEnabled(self.page > 1)
    self.next:SetEnabled(self.page < pages)
    self.previous:SetShown(pages > 1)
    self.next:SetShown(pages > 1)
    local status = self.message or relay.status or "relayReadOnly"
    Theme.setText(self.notice, "• " .. L[status])
    self.notice:SetTextColor(unpack(statusColors[status] or colors.muted))
    Theme.setText(self.section.label, L.relayListTitle:format(L.relayKinds[self.kind], #rows):upper())
    self.empty:say(#rows == 0 and L.relayEmpty or nil, L.relayEmptyHint)
    local selected
    for index, widget in ipairs(self.cards) do
        local row = rows[(self.page - 1) * perPage + index]
        widget.copy = row
        widget:SetShown(row ~= nil)
        if row then
            local title, item = label(core.platform, row, self.kind)
            Widgets.setItem(widget, item)
            widget.title:ClearAllPoints()
            widget.title:SetPoint("TOPLEFT", item and 50 or 14, -8)
            widget.title:SetPoint("TOPRIGHT", -12, -8)
            widget.meta:ClearAllPoints()
            widget.meta:SetPoint("TOPLEFT", item and 50 or 14, -27)
            widget.meta:SetPoint("TOPRIGHT", -12, -27)
            Theme.setText(widget.title, title)
            Theme.setText(
                widget.meta,
                L.relayRowMeta:format(memberName(core, row.owner), memberName(core, row.relay))
            )
            Theme.stripeRow(widget, index)
            Theme.markRow(widget, row == self.selected)
            if row == self.selected then
                selected = { row = row, title = title }
            end
        end
    end
    self.fields.owner:SetShown(selected ~= nil)
    self.fields.relay:SetShown(selected ~= nil)
    self.fields.at:SetShown(selected ~= nil)
    if selected then
        local row = selected.row
        Theme.setText(self.fields.owner.value, memberName(core, row.owner))
        Theme.setText(self.fields.relay.value, memberName(core, row.relay))
        Theme.setText(self.fields.at.value, addon.CalendarDate.formatRome(row.observedAt))
        Theme.setText(self.detail, self.kind == "A" and selected.title or "")
    else
        Theme.setText(self.detail, "")
    end
    self.unselected:say(not selected and L.relayChoose or nil)
end
