local source = assert(arg[1], "Pass the Viperium runtime directory")
local addon = {}
for _, file in ipairs({
    "Base",
    "Locale",
    "Profile",
    "SignalModel",
    "ProfessionAdvice",
    "RewardRecipeMaterials",
}) do
    assert(loadfile(source .. "/" .. file .. ".lua"))("Viperium", addon)
end

local firstAid = { id = 129, name = "Primo Soccorso", rank = 225, maximum = 225 }
local profile = { professions = { values = { firstAid } } }
local model = addon.RewardRecipeMaterials
local function progress(rank, cap, level, faction)
    firstAid.rank, firstAid.maximum = rank, cap
    return model.progress(profile, faction or "Horde", level, firstAid.id)
end

assert(progress(225, 225, 34).state == "level")
assert(progress(225, 225, 35).source.quest == 6622)
assert(progress(224, 300, 35).recipe.id == 10840)
assert(progress(225, 300, 35, "Alliance").state == "unsupported")

local cases = {
    { 225, 10840 },
    { 239, 10840 },
    { 240, 10841 },
    { 259, 10841 },
    { 260, 18629 },
    { 289, 18629 },
    { 290, 18630 },
    { 299, 18630 },
}
for _, case in ipairs(cases) do
    local result = progress(case[1], 300, 35)
    assert(
        result.state == "craft" and result.recipe.id == case[2],
        ("First Aid %d/300 expected spell %d, got %s"):format(case[1], case[2], result.state)
    )
    if case[2] == 10840 then
        assert(result.recipe.source == "known" and result.map == nil)
    else
        assert(
            result.recipe.source == "trainer"
                and result.trainer == "Doctor Gregory Victor"
                and result.map == 1417
        )
    end
end
assert(progress(300, 300, 35).state == "complete")

-- Exercise the real view, including card callbacks, with inert game frames and APIs.
unpack = table.unpack or unpack
local function frame()
    local methods = {
        Show = function(self)
            self.shown = true
        end,
        Hide = function(self)
            self.shown = false
        end,
        SetShown = function(self, shown)
            self.shown = shown
        end,
        IsShown = function(self)
            return self.shown
        end,
        SetEnabled = function(self, enabled)
            self.enabled = enabled
        end,
        SetText = function(self, value)
            self.text = value
        end,
        GetWidth = function()
            return 500
        end,
        GetHeight = function()
            return 500
        end,
        GetStringHeight = function()
            return 20
        end,
        GetVerticalScroll = function()
            return 0
        end,
    }
    methods.CreateTexture = frame
    return setmetatable({ shown = true }, {
        __index = function(_, key)
            return methods[key] or function() end
        end,
    })
end

CreateFrame = frame
local function surface(_, click)
    local widget = frame()
    widget.click, widget.fill = click, frame()
    return widget
end
addon.Theme = {
    surface = surface,
    plate = frame,
    rectangle = frame,
    label = frame,
    colors = { selected = {}, surface = {} },
    button = function(_, _, _, _, click)
        return surface(nil, click)
    end,
    setText = function(widget, value)
        widget:SetText(value)
    end,
}
-- The restyled Professioni page uses more theme helpers: inert frames.
local function inert()
    local widget = surface()
    for _, key in ipairs({
        "title",
        "count",
        "body",
        "header",
        "label",
        "value",
        "meta",
        "caption",
        "edge",
        "lip",
    }) do
        widget[key] = frame()
    end
    widget.buttons, widget.select, widget.rename = {}, function() end, function() end
    return widget
end
addon.Theme.hex = function()
    return {}
end
addon.Theme.font = function(region)
    return region
end
addon.Theme.styleButton = function(control)
    return control
end
addon.Theme.buttonStyles = setmetatable({}, {
    __index = function()
        return {}
    end,
})
addon.Theme.chipStyles = setmetatable({}, {
    __index = function()
        return { {}, {}, {} }
    end,
})
setmetatable(addon.Theme, {
    __index = function()
        return inert
    end,
})
setmetatable(addon.Theme.colors, {
    __index = function()
        return {}
    end,
})
addon.Widgets = {
    display = function(value)
        return value
    end,
    itemIcon = function(parent)
        parent.itemIcon = frame()
    end,
    setItem = function() end,
}
addon.NameCatalog = { zoneName = function() end, itemName = function() end }
assert(loadfile(source .. "/WorldMap.lua"))("Viperium", addon)
assert(loadfile(source .. "/RewardRecipeMaterialsView.lua"))("Viperium", addon)
local faction, verified = "Horde", true
local core = {
    private = {
        farmMissing = function()
            return ""
        end,
    },
    character = "player",
    profiles = {
        localProfile = function()
            return profile
        end,
    },
    platform = {
        read = function(_, fn, ...)
            return fn and fn(...)
        end,
        api = {
            UnitFactionGroup = function()
                return faction
            end,
            GetItemCount = function() end,
        },
    },
    upgrades = {},
    activities = {},
    verified = function()
        return verified
    end,
}

local view = addon.RewardRecipeMaterialsView.new(core, frame(), frame())
local function refreshGuide()
    view:refresh(true)
    if not view.selectedSkill and view.tabs[1] and view.tabs[1].shown then
        view.tabs[1].click(view.tabs[1])
    end
end

for _, case in ipairs({
    { 225, "Mageweave Bandage" },
    { 240, "Heavy Mageweave Bandage" },
    { 260, "Runecloth Bandage" },
    { 290, "Heavy Runecloth Bandage" },
}) do
    firstAid.rank = case[1]
    refreshGuide()
    assert(view.selectedSkill == 129 and view.body.text:find(case[2], 1, true), "missing UI recipe")
    local doctor = view.body.text:find("Doctor Gregory Victor", 1, true)
    assert((doctor ~= nil) == (case[1] >= 240), "unexpected trainer advice")
    assert(view.mapID == (case[1] >= 240 and 1417 or nil))
end
print("PASS First Aid Artisan model and simulated view: Triage, 225, 240, 260, 290 and 300")
