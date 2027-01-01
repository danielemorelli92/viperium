local _, addon = ...
local L, Theme, Look = addon.L, addon.Theme, addon.ScaglieUI
local Treasury, Parts, Scaglie = addon.TreasuryView, addon.PadParts, addon.Scaglie
local colors, display = Theme.colors, addon.Widgets.display

-- Gilda › Scaglie with the joystick: what came and went, how they are earned and
-- the shop that is not open yet, one list at a time. The balance is always in the
-- sheet. Who may gives and takes Scaglie from «Altro», on the page of the mouse.
local View = setmetatable({}, { __index = Treasury })
View.__index = View
addon.PadScales = View

local lists = { "movements", "ways", "shop" }

local function signed(amount)
    return (amount > 0 and "+" or "") .. Look.signed(amount)
end

local function picture()
    return { file = addon.Art.picture("BannerTreasury") }
end

-- The balance and the last days, first in every sheet.
function View:facts(...)
    local words = L.padScales
    return {
        { words.balance, Look.signed(self.balance) },
        { words.week, self.week == 0 and "–" or signed(self.week) },
        ...,
    }
end

function View:readMovements(at)
    local entries, balance, week = {}, 0, 0
    for index, row in ipairs(at and Scaglie.movements(self.core, self.core.character) or {}) do
        balance = balance + row.amount
        week = week + (row.at >= at - 7 * 86400 and row.amount or 0)
        local shown = Treasury.describe(row, at)
        entries[index] = {
            key = table.concat({ row.at, row.amount, shown.name, index }, ":"),
            name = shown.name,
            text = shown.note,
            value = signed(row.amount),
            icon = row.direct and "guild" or row.kind == "tournament" and "tournaments" or "competitions",
            sheet = function()
                return {
                    title = signed(row.amount),
                    color = row.amount > 0 and colors.successText or colors.danger,
                    text = shown.name,
                    subject = picture(),
                    facts = self:facts({ L.padScales.when, shown.note }),
                }
            end,
        }
    end
    self.balance, self.week = balance, week
    return entries
end

function View:readWays(at)
    local entries, next = {}, at and self:nextPrize(at)
    if next then
        local prizes = Look.prizeLine(next.prizes)
        entries[1] = {
            key = "next",
            name = display(next.title),
            text = L.treasuryNext,
            icon = "competitions",
            sheet = function()
                return {
                    title = display(next.title),
                    text = L.treasuryNext,
                    subject = picture(),
                    facts = self:facts({ L.padScales.prizes, prizes }),
                }
            end,
        }
    end
    for index, way in ipairs(L.treasuryWays) do
        entries[#entries + 1] = {
            key = "way:" .. index,
            name = way[1],
            text = way[2],
            icon = ({ "competitions", "tournaments", "guild" })[index],
            sheet = function()
                return { title = way[1], text = way[2], subject = picture(), facts = self:facts() }
            end,
        }
    end
    return entries
end

function View:readShop()
    local entries, info = {}, _G.C_Item and _G.C_Item.GetItemInfo or _G.GetItemInfo
    for index, entry in ipairs(Treasury.preview) do
        local name = L.treasuryPreview[entry.category]
        if entry.item then
            name = addon.GameNames.item(type(info) == "function" and info(entry.item) or entry.name)
        end
        entries[index] = {
            key = "shop:" .. index,
            name = name,
            text = L.treasuryInactive,
            value = Look.amount(entry.price),
            item = entry.item,
            icon = not entry.item and "treasury" or nil,
            sheet = function()
                return {
                    title = name,
                    text = L.treasuryInactive,
                    subject = picture(),
                    facts = self:facts({ L.padScales.amount, Look.amount(entry.price) }),
                }
            end,
        }
    end
    return entries
end

function View:parts()
    return { self.list.pane }
end

--- What «Altro» offers to who may give and take Scaglie.
function View:more()
    return self.gives and self.signed and { { L.adjustDirect, self.give } } or {}
end

--- `quiet` marks the refresh of every half second.
function View:refresh(quiet)
    local core = self.core
    local at = core.platform:serverTime()
    local ready = at and core:verified() and core.guild ~= nil
    if addon.PageParts.settled(self, ready and at, quiet) or not ready and self.drawn == core.character then
        return
    end
    self.drawn = ready and core.character or nil
    self.gives = ready and core.competitions.adjustments:canAdjust() or false
    -- What is given by hand is still a page of the mouse.
    addon.GamepadStage.suit(self, not self.adjusting)
    if self:showAdjustment(math.floor(self.pane:GetWidth()), math.floor(self.pane:GetHeight())) then
        return
    end
    addon.GamepadStage.suit(self, true)
    local moved = self:readMovements(ready and at)
    local names = {}
    for index, key in ipairs(lists) do
        names[index] = { key, L.padScales.lists[key], key == "movements" and moved[1] and #moved or nil }
    end
    local entries = self.listed == "movements" and moved
        or self.listed == "ways" and self:readWays(ready and at)
        or self:readShop()
    if not entries[1] then
        entries[1] = {
            key = "none",
            extra = true,
            name = L.treasuryNoMovements,
            text = L.treasuryNoMovementsHint,
            icon = "treasury",
            sheet = function()
                return {
                    title = L.treasuryNoMovements,
                    note = L.treasuryNoMovementsHint,
                    facts = self:facts(),
                }
            end,
        }
    end
    self.list:set(names, self.listed, entries)
end

function View.new(core, parent, heading)
    local pane = Parts.pane(parent, heading)
    local self = setmetatable({ core = core, parent = parent, pane = pane, listed = "movements" }, View)
    self.list = addon.PadList.new(core, pane, function(key)
        self.listed = key
        self:refresh()
    end)
    self.give = Parts.hidden(pane, function()
        self:need("adjustment")
        self.adjustment:open(core.competitions.adjustments:directKey())
        self.adjusting = true
        self:refresh()
    end)
    return self
end
