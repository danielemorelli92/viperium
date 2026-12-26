local source = assert(arg[1], "Pass the Viperium runtime directory")
local addon = {}
for _, file in ipairs({ "Base", "Locale", "Profile", "SignalModel", "ProfessionAdvice", "RewardRecipeMaterials" }) do
    assert(loadfile(source .. "/" .. file .. ".lua"))("Viperium", addon)
end

local cooking = { id = 185, name = "Cucina", rank = 175, maximum = 225 }
local fishing = { id = 356, name = "Pesca", rank = 226, maximum = 300 }
local profile = { professions = { values = { cooking } }, recipes = {} }
local model = addon.RewardRecipeMaterials
local function stock() return nil end
local failures = 0
local function probe(label, fn)
    local ok, message = pcall(fn)
    print((ok and "PASS " or "FAIL ") .. label .. (ok and "" or " | " .. message))
    if not ok then failures = failures + 1 end
end

-- Exercise the real view, including card callbacks, with inert game frames and APIs.
unpack = table.unpack or unpack
local function frame()
    local methods = {
        Show = function(self) self.shown = true end,
        Hide = function(self) self.shown = false end,
        SetShown = function(self, shown) self.shown = shown end,
        IsShown = function(self) return self.shown end,
        SetEnabled = function(self, enabled) self.enabled = enabled end,
        SetText = function(self, value) self.text = value end,
        GetText = function(self) return self.text end,
        GetWidth = function() return 500 end,
        GetHeight = function() return 500 end,
        GetStringHeight = function() return 20 end,
        GetVerticalScroll = function() return 0 end,
    }
    methods.CreateTexture = frame
    return setmetatable({ shown = true }, { __index = function(_, key) return methods[key] or function() end end })
end

CreateFrame = frame
local function surface(_, click)
    local widget = frame()
    widget.click, widget.fill = click, frame()
    return widget
end
addon.Theme = {
    surface = surface, plate = frame, rectangle = frame, label = frame,
    colors = { selected = {}, surface = {} },
    button = function(_, _, _, _, click) return surface(nil, click) end,
    setText = function(widget, value) widget:SetText(value) end,
}
-- The restyled Professioni page uses more theme helpers: inert frames.
local function inert()
    local widget = surface()
    for _, key in ipairs({ "title", "count", "body", "header", "label", "value", "meta", "caption", "edge", "lip" }) do
        widget[key] = frame()
    end
    widget.buttons, widget.select, widget.rename = {}, function() end, function() end
    return widget
end
addon.Theme.hex = function() return {} end
addon.Theme.font = function(region) return region end
addon.Theme.styleButton = function(control) return control end
addon.Theme.buttonStyles = setmetatable({}, { __index = function() return {} end })
addon.Theme.chipStyles = setmetatable({}, { __index = function() return { {}, {}, {} } end })
setmetatable(addon.Theme, { __index = function() return inert end })
setmetatable(addon.Theme.colors, { __index = function() return {} end })
addon.Widgets = {
    display = function(value) return value end,
    itemIcon = function(parent) parent.itemIcon = frame() end,
    setItem = function() end,
}
addon.NameCatalog = { zoneName = function() end, itemName = function() end }
assert(loadfile(source .. "/GameNames.lua"))("Viperium", addon)
assert(loadfile(source .. "/WorldMap.lua"))("Viperium", addon)
assert(loadfile(source .. "/ProfessionPairs.lua"))("Viperium", addon)
assert(loadfile(source .. "/ProfessionChoice.lua"))("Viperium", addon)
assert(loadfile(source .. "/Art.lua"))("Viperium", addon)
assert(loadfile(source .. "/PageParts.lua"))("Viperium", addon)
assert(loadfile(source .. "/RewardRecipeMaterialsView.lua"))("Viperium", addon)
local faction, verified = "Horde", true
local core = {
    private = { farmMissing = function() return "" end },
    character = "player",
    profiles = { localProfile = function() return profile end },
    platform = {
        read = function(_, fn, ...) return fn and fn(...) end,
        api = { UnitFactionGroup = function() return faction end, GetItemCount = stock },
    },
    upgrades = {}, activities = {},
    verified = function() return verified end,
}

addon.NameCatalog.questName = function() end
core.roster = { members = { player = { level = 35 } } }
local view = addon.RewardRecipeMaterialsView.new(core, frame(), frame())
local function refreshGuide()
    view:refresh(true)
    if not view.selectedSkill and view.tabs[1] and view.tabs[1].shown then
        view.tabs[1].click(view.tabs[1])
    end
end


probe("Cucina 175/225, ricetta non osservata", function()
    local result = model.progress(profile, faction, 35, 185)
    assert(result.recipe and result.recipe.id == 15855 and result.recipe.pattern == 12228, "Roast Raptor assente")
    refreshGuide()
    assert(view.selectedSkill == 185 and view.patternRow.shown and view.mapID == 1445)
    assert(pathText(view):find("Ogg", 1, true) and pathText(view):find("fuoco da cucina", 1, true))
end)

probe("Pesca 226/300, destinazione senza ricetta", function()
    profile.professions.values = { fishing }
    local result = model.progress(profile, faction, 35, 356)
    assert(result.state == "fishingPractice" and result.map == 1445 and not result.recipe, "azione di pesca assente")
    refreshGuide()
    assert(view.selectedSkill == 356 and view.mapID == 1445 and not craftShown(view))
    assert(pathText(view):find("Dustwallow Marsh", 1, true))
end)

if failures > 0 then os.exit(1) end

profile.professions.values = { cooking }
cooking.rank = 224
profile.recipes[185] = { values = { [15855] = { name = "Roast Raptor" } } }
refreshGuide()
assert(not view.patternRow.shown and view.mapID == nil and not pathText(view):find("Ogg", 1, true))
assert(pathText(view):find("Roast Raptor", 1, true))
assert(not model.progress(profile, faction, 35, 185).recipe.pattern)
cooking.rank = 174
assert(model.progress(profile, faction, 35, 185).recipe.id == 3376)
cooking.rank = 175
cooking.maximum = 300
assert(model.progress(profile, faction, 35, 185).recipe.id == 15855)

profile.professions.values = { cooking, fishing }
for _, rank in ipairs({ 225, 299 }) do
    fishing.rank = rank
    assert(model.progress(profile, faction, 35, 356).state == "fishingPractice")
end
fishing.rank = 300
assert(model.progress(profile, faction, 35, 356).state == "complete")
fishing.rank, fishing.maximum = 225, 225
cooking.rank, cooking.maximum = 225, 225
assert(model.progress(profile, faction, 34, 185).state == "level")
assert(model.progress(profile, faction, 34, 356).state == "level")
assert(model.progress(profile, faction, 35, 185).source.quest == 6610)
assert(model.progress(profile, faction, 35, 356).source.quest == 6607)
profile.professions.values = { cooking }
refreshGuide()
assert(pathText(view):find("Clamlette Surprise", 1, true) and not craftShown(view))
profile.professions.values = { fishing }
refreshGuide()
assert(pathText(view):find("Nat Pagle", 1, true) and not craftShown(view))
refreshGuide()
profile.professions.values = { cooking, fishing }
refreshGuide()
assert(view.combined and view.selectedSkill == "combined" and pathText(view):find(addon.L.rewardProfessionCombinedCap, 1, true))
print("PASS appresa, confini delle fasce, quest al cap, selettore combinato")

fishing.rank = 210
view.back.click(view.back)
refreshGuide()
local nextStep = pathText(view)
assert(view.combined and view.selectedSkill == "combined")
for _, fact in ipairs(addon.L.rewardFishingExpertPractice) do
    assert(nextStep:find(fact[1] .. ": " .. fact[2], 1, true), nextStep)
end
assert(nextStep:find("Clamlette Surprise", 1, true) and not craftShown(view), nextStep)
print("PASS combined Cooking 225/225, Fishing 210/225: fishing first, Cooking unlock preserved")

fishing.rank, cooking.rank = 225, 200
profile.recipes[185] = { values = { [20916] = { name = "Mithril Headed Trout" } } }
core.platform.api.GetItemCount = function(id) return id == 8365 and 15 or 0 end
refreshGuide()
local cookingStep = pathText(view)
cooking.rank = 225
refreshGuide()
local cappedStep = pathText(view)
probe("Combinata: Cucina sotto cap con pesce e ricetta, sblocco Pesca visibile", function()
    assert(cookingStep:find("Crea ", 1, true) == 1 and cookingStep:find("Nat Pagle", 1, true), cookingStep)
end)
probe("Combinata: entrambi al cap, solo sblocchi", function()
    assert(cappedStep:find("Clamlette Surprise", 1, true)
        and cappedStep:find("Nat Pagle", 1, true), cappedStep)
    assert(not cappedStep:find("Crea ", 1, true) and not craftShown(view))
end)
assert(failures == 0)
