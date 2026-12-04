local _, addon = ...
local View = {}
View.__index = View
addon.PublicRelayView = View
local L, button = addon.L, addon.Widgets.button
local perPage = 6

function View.new(core, frame, heading)
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -13)
    pane:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -24, 16)
    local self = setmetatable({ core = core, pane = pane, kind = "A", page = 1, cards = {} }, View)
    local menu = CreateFrame("DropdownButton", nil, pane, "WowStyle1DropdownTemplate")
    menu:SetSize(188, 24)
    menu:SetPoint("TOPLEFT", 0, 0)
    menu:SetDefaultText(L.relayCategory)
    menu:SetupMenu(function(_, root)
        for _, kind in ipairs(addon.RelayRecords.kinds) do
            root:CreateButton(L.relayKinds[kind], function()
                self.kind, self.page, self.selected = kind, 1, nil
                self:refresh()
            end)
        end
    end)
    local query = button(pane, L.relayRequest, 155, function()
        local result = core.publicRelay:query(self.kind)
        self.message = result ~= "relayWaiting" and result or nil
        self:refresh()
    end)
    query:SetPoint("TOPLEFT", 196, 0)
    self.previous = button(pane, "<", 40, function()
        self.page = self.page - 1
        self:refresh()
    end)
    self.next = button(pane, ">", 40, function()
        self.page = self.page + 1
        self:refresh()
    end)
    self.previous:SetPoint("TOPLEFT", 359, 0)
    self.next:SetPoint("TOPLEFT", 405, 0)
    self.notice = pane:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    self.notice:SetPoint("TOPLEFT", 2, -33)
    self.notice:SetPoint("TOPRIGHT", -4, -33)
    self.notice:SetJustifyH("LEFT")
    self.notice:SetWordWrap(true)
    self.detail = pane:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    self.detail:SetPoint("TOPLEFT", 2, -245)
    self.detail:SetPoint("TOPRIGHT", -4, -245)
    self.detail:SetJustifyH("LEFT")
    self.detail:SetWordWrap(true)
    for index = 1, perPage do
        local row
        row = button(pane, "", 448, function()
            self.selected = row.copy
            self:refresh()
        end)
        addon.Widgets.span(row, pane, 0, -61 - (index - 1) * 28, 4)
        self.cards[index] = row
    end
    return self
end

local function label(row, kind)
    if kind == "O" or kind == "R" then
        local item, amount = row.label:match("^(%d+):(%d+)$")
        if kind == "O" then
            return L.relayOrder:format(tonumber(item), tonumber(amount))
        end
        return (amount == "1" and L.relayWish or L.relayOffer):format(tonumber(item))
    end
    return addon.Widgets.display(row.label)
end

function View:refresh()
    local core, relay = self.core, self.core.publicRelay
    local at = core.platform:serverTime()
    local rows = at and relay:list(self.kind, at) or {}
    local pages = math.max(1, math.ceil(#rows / perPage))
    self.page = math.max(1, math.min(self.page, pages))
    self.previous:SetEnabled(self.page > 1)
    self.next:SetEnabled(self.page < pages)
    self.notice:SetText(
        L.relayKinds[self.kind] .. " · " .. L[self.message or relay.status or "relayReadOnly"]
    )
    local details = ""
    for index, widget in ipairs(self.cards) do
        local row = rows[(self.page - 1) * perPage + index]
        widget.copy = row
        widget:SetShown(row ~= nil)
        if row then
            widget:SetText(label(row, self.kind))
            if row == self.selected then
                local owner, source = core.roster.members[row.owner], core.roster.members[row.relay]
                details = L.relayProvenance:format(
                    addon.Widgets.display(owner.target or L.none),
                    addon.Widgets.display(source.target or L.none),
                    addon.CalendarDate.formatRome(row.observedAt)
                )
                if self.kind == "A" then
                    details = label(row, self.kind) .. "\n" .. details
                end
            end
        end
    end
    self.detail:SetText(details)
end
