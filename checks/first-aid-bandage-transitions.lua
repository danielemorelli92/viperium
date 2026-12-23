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
local skill = { id = 129, name = "Primo Soccorso", rank = 1, maximum = 75 }
local profile = { professions = { values = { skill } } }
local bags = {}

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
            GetItemCount = function(id)
                return bags[id]
            end,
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

local model = addon.RewardRecipeMaterials
local function progress()
    return model.progress(profile, faction, 35, 129)
end

local bands = {
    { 40, 79, 3276, "Heavy Linen Bandage", "2 × Linen Cloth" },
    { 80, 114, 3277, "Wool Bandage", "1 × Wool Cloth" },
    { 115, 149, 3278, "Heavy Wool Bandage", "2 × Wool Cloth" },
    { 150, 179, 7928, "Silk Bandage", "1 × Silk Cloth" },
    { 180, 209, 7929, "Heavy Silk Bandage", "2 × Silk Cloth", 16112 },
    { 210, 224, 10840, "Mageweave Bandage", "1 × Mageweave Cloth", 16113 },
}
for _, band in ipairs(bands) do
    local first, last, spell, name, cloth, manual = table.unpack(band)
    for _, rank in ipairs({ first, last }) do
        skill.rank, skill.maximum = rank, rank < 75 and 75 or rank < 150 and 150 or 225
        local step = progress()
        assert(
            step.recipe and step.recipe.id == spell,
            ("missing bandage at %d/%d"):format(rank, skill.maximum)
        )
        assert(step.recipe.pattern == manual)
        refreshGuide()
        assert(
            view.recipeRow.shown
                and view.body.text:find(name, 1, true)
                and view.body.text:find(cloth, 1, true)
        )
        if manual then
            assert(view.patternRow.shown and view.mapID == 1445 and view.body.text:find("Balai", 1, true))
        else
            assert(not view.patternRow.shown and view.body.text:find("istruttore", 1, true))
        end
    end
end

skill.rank, skill.maximum = 75, 150
assert(progress().recipe.id == 3276)
for _, row in ipairs({ { 75, "trainer" }, { 150, "book" }, { 225, "quest" } }) do
    skill.rank, skill.maximum = row[1], row[1]
    local step = progress()
    assert(step.state == row[2] and not step.recipe)
    refreshGuide()
    assert(not view.recipeRow.shown)
end
skill.rank, skill.maximum = 180, 225
profile.recipes = { [129] = { values = { [7929] = { name = "Heavy Silk Bandage" } } } }
refreshGuide()
assert(not view.patternRow.shown and view.mapID == nil and not view.body.text:find("Balai", 1, true))
print("PASS sei fasce 40–224, manuali Orda, ricetta osservata e cap 75/150/225")
