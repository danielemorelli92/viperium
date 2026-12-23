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

refreshGuide()
assert(progress().recipe and progress().recipe.id == 3275, "Linen Bandage assente a 1/75")
assert(view.recipeRow.shown and view.body.text:find("Linen Bandage", 1, true))
assert(view.body.text:find("1 Linen Cloth", 1, true))
assert(
    view.body.text:find("Se non è tra le tue ricette", 1, true)
        and not view.body.text:find("Puoi provare", 1, true)
)
skill.rank = 39
assert(progress().recipe.id == 3275)
skill.rank = 40
refreshGuide()
assert(
    progress().recipe.id == 3276
        and view.recipeRow.shown
        and view.body.text:find("Heavy Linen Bandage", 1, true)
)

skill.rank = 1
profile.recipes = { [129] = { values = { [3275] = { name = "Linen Bandage" } } } }
refreshGuide()
assert(not view.body.text:find("istruttore", 1, true) and not view.body.text:find("Puoi provare", 1, true))
core.activities = {
    professionOwner = core.character,
    professionRecipes = {
        [129] = {
            rank = 1,
            maximum = 75,
            recipes = {
                {
                    id = 3275,
                    name = "Linen Bandage",
                    difficulty = "medium",
                    skillUpConfirmed = true,
                    gates = "clear",
                    materials = { { quantity = 1, options = { { id = 2589 } } } },
                },
            },
        },
    },
}
refreshGuide()
assert(view.body.text:find(addon.L.rewardProfessionStretchUnknown, 1, true))
assert(not view.body.text:find("istruttore", 1, true) and not view.body.text:find("Puoi provare", 1, true))
bags[2589] = 1
refreshGuide()
assert(view.recipeRow.label.text:find("45 da creare (stima)", 1, true))
skill.rank = 75
refreshGuide()
assert(progress().state == "trainer" and progress().trainer == "Arnok")
assert(not view.recipeRow.shown and view.body.text:find("Arnok", 1, true))
print("PASS Linen Bandage a 1/75, 39/40, osservazione, borsa ignota e cap 75")
