local _, addon = ...
-- The line under the window of a loot roll: what the piece is worth for the player,
-- with the number of the item's tooltip, whether it is in the Percorso BIS, and who
-- of the guild in the group gains more from it. It has no button: the choice is the
-- player's. The gear of the others is the one they share with the guild; nothing is
-- sent. Not there with the joystick, where the client uses another window.
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors, texts = Theme.colors, L.rollHint
local Presentation = addon.ComparisonPresentation
local Hint = {}
Hint.__index = Hint
addon.RollHint = Hint

-- The client's windows are four, 277 wide, one over the other with little room.
Hint.windows = 4
local INSET, TWO, ONE = 8, 36, 21
-- Seconds between two looks at a roll whose answer is still on its way, and how many.
local PERIOD, TRIES = 0.5, 20

local tones = { gain = "successText", role = "text", less = "muted" }

function Hint.new(core, gains)
    return setmetatable({ core = core, gains = gains, boxes = {}, open = {} }, Hint)
end

-- What the player gets from it: { text, tone }, nil when nothing sure is known.
local function forPlayer(core, entry, id, classID)
    if not addon.LootFit.usable(core.platform, id, classID) then
        return { text = texts.class, tone = "less" }
    elseif entry.tone ~= "less" and entry.text then
        return { text = texts.you:format(entry.text), tone = entry.tone }
    elseif addon.ItemSteps.owned(core, id) then
        return { text = texts.have, tone = "less" }
    end
    return entry.text and { text = texts.less, tone = "less" } or nil
end

-- Who of the guild in the group gains most from the piece: { name, percent }, and how
-- many of them have shared their gear.
local function inGroup(core, link, id)
    local service, members = core.upgrades, addon.LootGroup.members(core.platform)
    local best, known = nil, 0
    for _, other in ipairs(members) do
        local member = core.roster.members[other.guid]
        if member and other.guid ~= core.character then
            addon.breathe()
            local loadout = service:loadout(member)
            if loadout and loadout.equipment and loadout.context then
                known = known + 1
                local result = addon.LootFit.usable(core.platform, id, member.classID)
                    and service:measure(link, loadout)
                local percent = addon.Upgrade.isRecommendation(result) and result.gainPercent
                if percent and percent > 0 and (not best or percent > best.percent) then
                    best = { name = Widgets.memberName(member), percent = percent }
                end
            end
        end
    end
    return best, known
end

-- The own gain as a number, to compare it with that of the others.
local function share(entry)
    return entry.tone == "gain" and entry.percent or 0
end

--- What the line says of an item: { you, tone, bis, other, gain, group }, nil with
--- nothing to say, and whether something is still on its way. To be run in slices.
function Hint:read(link)
    local core = self.core
    local id = type(link) == "string" and tonumber(link:match("item:(%d+)"))
    local facts = addon.isInteger(id, 1, 9999999) and addon.DungeonCatalogue.itemFacts(core.platform, id)
    local member = core.roster and core.roster.members[core.character]
    if not facts or not member then
        return nil, facts == nil and id ~= nil
    elseif not facts.invType or facts.invType == "INVTYPE_BAG" then
        return nil, false
    end
    local entry = self.gains:read(link, id)
    if not entry or entry.pending then
        return nil, true
    end
    local own = forPlayer(core, entry, id, member.classID)
    local best, known = inGroup(core, link, id)
    local line = { you = own and own.text, tone = own and own.tone }
    if entry.bis and addon.BisRoad.open(core) and not addon.ItemSteps.owned(core, id) then
        line.bis = true
    end
    if best and best.percent > share(entry) then
        line.group, line.gain = texts.other:format(best.name), Presentation.percent(best.percent)
    elseif known > 0 and own then
        line.group = own.tone == "less" and texts.useless or texts.nobody
    end
    return (line.you or line.bis or line.group) and line or nil, false
end

--- An empty line. Outside the client's window: it only stands under it.
function Hint.box(parent)
    local box = CreateFrame("Frame", nil, parent or UIParent)
    box:SetFrameStrata("DIALOG")
    Theme.roundBox(box, colors.railSolid, colors.frame)
    local function line(y, color, right)
        local text = Theme.textLine(box, "meta", color, right)
        text:SetPoint(right and "TOPRIGHT" or "TOPLEFT", right and -10 or 10, y)
        return text
    end
    box.you, box.bis = line(-6, colors.text), line(-6, colors.goldTitle, true)
    box.group, box.gain = line(-20, colors.text), line(-20, colors.successText, true)
    box:Hide()
    return box
end

--- Draws a line in a box of this width.
function Hint.fill(box, line, width)
    local two = (line.you or line.bis) and line.group
    local first = two and -6 or -5
    box:SetSize(width, two and TWO or ONE)
    for region, y in pairs({
        [box.you] = first,
        [box.bis] = first,
        [box.group] = two and -20 or first,
        [box.gain] = two and -20 or first,
    }) do
        local right = region == box.bis or region == box.gain
        region:SetPoint(right and "TOPRIGHT" or "TOPLEFT", right and -10 or 10, y)
    end
    box.you:SetTextColor(unpack(colors[tones[line.tone] or "text"]))
    box.bis:SetText(line.bis and (line.you and texts.bis or texts.onlyBis) or "")
    box.gain:SetText(line.gain or "")
    local function room(right)
        local text = right:GetText() or ""
        return width - 24 - (text ~= "" and math.ceil(Theme.textWidth(right, 6)) or 0)
    end
    for text, right in pairs({ [box.you] = box.bis, [box.group] = box.gain }) do
        text:SetWidth(room(right))
    end
    Theme.fitText(box.you, line.you or "", "meta", room(box.bis))
    Theme.fitText(box.group, line.group or "", "meta", room(box.gain))
    box:Show()
end

function Hint:show(index, line, window)
    local box = self.boxes[index] or Hint.box()
    self.boxes[index] = box
    box:SetPoint("TOP", window, "BOTTOM", 0, 2)
    box:SetFrameLevel(math.max(1, (window:GetFrameLevel() or 2) - 1))
    Hint.fill(box, line, math.floor((window:GetWidth() or 277) - 2 * INSET))
end

function Hint:hide(index)
    self.open[index] = nil
    if self.boxes[index] then
        self.boxes[index]:Hide()
    end
    if not next(self.open) and self.clock then
        self.clock:Hide()
    end
end

function Hint:wanted()
    local core = self.core
    return core.settings.rollHint ~= false
        and not addon.releaseBlocked
        and core:ready()
        and not addon.GameWindows.gamepad(core.platform)
end

-- Reads a roll; what is not known yet, or what a fight keeps waiting, is asked again.
function Hint:look(index, roll)
    local core = self.core
    if core.platform:inCombat() then
        return
    end
    roll.tries = roll.tries + 1
    roll.busy = true
    core.slices:run("roll" .. index, function()
        return self:read(roll.link)
    end, function(line, pending)
        roll.busy = nil
        if self.open[index] ~= roll then
            return
        end
        roll.done = not pending or roll.tries >= TRIES
        if line then
            self:show(index, line, roll.window)
        end
    end)
end

function Hint:tick()
    for index, roll in pairs(self.open) do
        if not roll.done and not roll.busy then
            self:look(index, roll)
        end
    end
end

-- A window of the client opened for a roll.
function Hint:opened(index, window)
    local platform = self.core.platform
    local id = platform:plain(window.rollID)
    self:hide(index)
    if not self:wanted() or type(id) ~= "number" then
        return
    end
    local link = platform:read(platform.api.GetLootRollItemLink, id)
    if type(link) ~= "string" then
        return
    end
    local roll = { window = window, link = link, tries = 0 }
    self.open[index] = roll
    if not self.clock then
        self.clock = CreateFrame("Frame", nil, UIParent)
        self.clock.since = 0
        self.clock:SetScript("OnUpdate", function(clock, elapsed)
            clock.since = clock.since + elapsed
            if clock.since >= PERIOD then
                clock.since = 0
                self:tick()
            end
        end)
    end
    self.clock:Show()
    self:look(index, roll)
end

--- Follows the windows of the rolls, once; `before` is what an earlier call gave.
function Hint.attach(ui, before)
    if before and before.attached then
        return before
    end
    local platform = ui.core.platform
    local self = Hint.new(ui.core, ui.wishCapture.gains)
    if addon.GameWindows.gamepad(platform) then
        return self
    end
    for index = 1, Hint.windows do
        local window = platform.api["GroupLootFrame" .. index]
        if type(window) == "table" and type(window.HookScript) == "function" then
            platform:read(window.HookScript, window, "OnShow", function()
                self:opened(index, window)
            end)
            platform:read(window.HookScript, window, "OnHide", function()
                self:hide(index)
            end)
            self.attached = true
        end
    end
    return self
end
