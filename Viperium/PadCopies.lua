local _, addon = ...
local L, Parts, Mouse = addon.L, addon.PadParts, addon.PublicRelayView
local words = L.padCopies

-- Dati di chi è offline with the joystick: a list for each kind of copy, turned by LT
-- and RT, with who wrote it and who gave it in the sheet. X asks the guild for more.
local View = setmetatable({}, { __index = Mouse })
View.__index = View
addon.PadCopies = View

local icons = { O = "crafting", R = "recipeExchange", A = "announcements" }

function View.new(core, frame, heading)
    local pane = Parts.pane(frame, heading)
    local self = setmetatable({ core = core, pane = pane, kind = "A", signed = true }, View)
    self.subject = { file = addon.Art.picture("GuildFire") }
    self.list = addon.PadList.new(core, pane, function(kind)
        self.kind, self.message = kind, nil
        self:refresh()
    end)
    return self
end

function View:refresh()
    local core, relay = self.core, self.core.publicRelay
    local at = core.platform:serverTime()
    local names, entries, shown = {}, {}, {}
    for index, kind in ipairs(addon.RelayRecords.kinds) do
        local rows = at and relay:list(kind, at) or {}
        names[index] = { kind, L.relayKinds[kind], #rows }
        shown = kind == self.kind and rows or shown
    end
    local status = self.message or relay.status or "relayReadOnly"
    local ask = {
        L.relayRequest,
        function()
            local result = relay:query(self.kind)
            self.message = result ~= "relayWaiting" and result or nil
            self:refresh()
        end,
    }
    for index, row in ipairs(shown) do
        local title, item = Mouse.label(core.platform, row, self.kind)
        local owner, giver = Mouse.memberName(core, row.owner), Mouse.memberName(core, row.relay)
        entries[index] = {
            key = table.concat({ row.owner, row.observedAt, row.label }, "/"),
            name = title,
            text = owner,
            item = item,
            icon = not item and (icons[self.kind] or "members") or nil,
            primary = ask,
            sheet = function()
                return {
                    title = title,
                    text = L.relayReadOnly,
                    subject = self.subject,
                    note = self.kind == "A" and title or nil,
                    facts = {
                        { L.relayAuthor, owner },
                        { L.relayCopiedFrom, giver },
                        { L.relayOriginalDate, addon.CalendarWords.shortMoment(row.observedAt, at) },
                        { words.asked, L[status] },
                    },
                }
            end,
        }
    end
    entries[#entries + 1] = {
        key = "ask",
        extra = true,
        name = words.ask,
        text = L[status],
        icon = "search",
        primary = ask,
        sheet = function()
            return {
                title = words.ask,
                text = L.relayKinds[self.kind],
                subject = self.subject,
                note = words.about,
                facts = { { words.asked, L[status] } },
            }
        end,
    }
    self.list:set(names, self.kind, entries)
end
