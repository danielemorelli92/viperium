local _, addon = ...
-- Shared presentation of Scaglie prizes: the place colors of the mockup, a
-- one-line prize summary and the three prize inputs of the race forms.
local Theme, colors, L = addon.Theme, addon.Theme.colors, addon.L
local Scaglie = addon.Scaglie
local View = {}
addon.ScaglieUI = View

View.placeColors = { Theme.hex("#E6C98A"), Theme.hex("#C9D3C6"), Theme.hex("#C08A5A") }

local function code(color)
    return ("|cff%02x%02x%02x"):format(color[1] * 255, color[2] * 255, color[3] * 255)
end

--- "1° 100   2° 50" with the places in their colors; places worth 0 are
--- left out. Nil without prizes.
function View.prizeLine(prizes)
    local parts = {}
    for place = 1, Scaglie.places do
        local amount = Scaglie.amount(prizes, place)
        if amount > 0 then
            parts[#parts + 1] = ("%s%s|r %s"):format(
                code(View.placeColors[place]),
                L.scagliePlace:format(place),
                View.amount(amount)
            )
        end
    end
    return #parts > 0 and table.concat(parts, "   ") or nil
end

--- Thousands with a dot, as the mockup writes them (1.240).
function View.amount(value)
    local text = tostring(math.floor(value)):reverse():gsub("(%d%d%d)", "%1."):reverse()
    return (text:gsub("^%.", ""))
end

--- The same for an amount that can be less than nothing.
function View.signed(value)
    return (value < 0 and "-" or "") .. View.amount(math.abs(value))
end

--- The Scaglie mark: the scale icon of the atlas.
function View.mark(parent, size, color)
    return Theme.icon(parent, "treasury", size or 18, color or colors.goldTitle)
end

--- Three numeric inputs for the first three places, each led by its place,
--- in a row or, with `vertical`, one per line as in the tournament form.
--- group:set(prizes) fills them; group:values() returns the stored prize
--- table (nil when every place is empty or 0) and whether they are valid.
function View.prizeInputs(parent, vertical)
    local group = CreateFrame("Frame", nil, parent)
    group:SetSize(vertical and 160 or 3 * 108 - 14, vertical and 3 * 44 - 14 or 30)
    group.inputs = {}
    for place = 1, Scaglie.places do
        local label = Theme.text(group, vertical and "panel" or "body", View.placeColors[place])
        label:SetText(L.scagliePlace:format(place))
        if vertical then
            label:SetPoint("TOPLEFT", 0, -(place - 1) * 44 - 7)
        else
            label:SetPoint("LEFT", (place - 1) * 108, 0)
        end
        local input = Theme.input(group, vertical and 110 or 66, 5, 30)
        input:SetNumeric(true)
        input:SetPoint("LEFT", label, "LEFT", vertical and 38 or 26, 0)
        local hint = Theme.text(input, "body", colors.muted)
        hint:SetPoint("LEFT", 9, 0)
        hint:SetText("0")
        input:SetScript("OnTextChanged", function(control)
            hint:SetShown((control:GetText() or "") == "")
        end)
        input.hint, input.place, input.label = hint, place, label
        group.inputs[place] = input
    end
    --- Lays the places out within `width`: in a row when they fit, one per
    --- line otherwise. Returns the height used.
    function group:arrange(width)
        local row = not vertical and (not width or width >= 3 * 108 - 14)
        for place, input in ipairs(self.inputs) do
            input.label:ClearAllPoints()
            if row then
                input.label:SetPoint("LEFT", self, "TOPLEFT", (place - 1) * 108, -15)
            else
                input.label:SetPoint("LEFT", self, "TOPLEFT", 0, -(place - 1) * 38 - 15)
            end
            input:SetWidth(row and 66 or math.max(66, math.min(110, (width or 160) - 40)))
        end
        local height = row and 30 or 3 * 38 - 8
        self:SetSize(row and 3 * 108 - 14 or math.min(width or 160, 150), height)
        return height
    end
    function group:set(prizes)
        for place, input in ipairs(self.inputs) do
            local amount = Scaglie.amount(prizes, place)
            input:SetText(amount > 0 and tostring(amount) or "")
            input.hint:SetShown(amount <= 0)
        end
    end
    function group:values()
        local values = {}
        for place, input in ipairs(self.inputs) do
            local text = addon.trim(input:GetText() or "")
            local amount = text == "" and 0 or tonumber(text)
            if not addon.isInteger(amount, 0, Scaglie.maximum) then
                return nil, false
            end
            values[place] = amount
        end
        return Scaglie.normalize(values), true
    end
    return group
end
