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

local model = addon.RewardRecipeMaterials
local cooking = { id = 185, name = "Cooking", rank = 1, maximum = 75 }
local fishing = { id = 356, name = "Fishing", rank = 50, maximum = 75 }
local learned, bags = {}, {}
local profile =
    { professions = { values = { cooking, fishing } }, recipes = { [185] = { values = learned } } }
local function stock(id)
    return bags[id]
end

assert(not model.combinedAvailable(profile, "Alliance"))
assert(model.combinedStep(profile, "Alliance", 35, stock).state == "unavailable")
local function expect(rank, cap, state, raw, recipe, spell, vendor)
    cooking.rank, cooking.maximum = rank, cap
    local result = model.combinedStep(profile, "Horde", 35, stock)
    assert(result.state == state, ("%d/%d expected %s, got %s"):format(rank, cap, state, result.state))
    if raw then
        local stage = assert(result.stage)
        assert(result.map == 1456 and stage.raw == raw and stage.recipe == recipe and stage.spell == spell)
        assert(stage.npcID == vendor)
    else
        assert(result.stage == nil)
    end
    return result
end

expect(1, 75, "verifyRecipe", 6291, 6325, 7751, 3029)
bags[6325] = 1
expect(49, 75, "learn", 6291, 6325, 7751, 3029)
learned[7751] = {}
expect(49, 75, "verifyStock", 6291, 6325, 7751, 3029)
bags[6291] = 0
expect(49, 75, "fish", 6291, 6325, 7751, 3029)
bags[6291] = 1
expect(49, 75, "cook", 6291, 6325, 7751, 3029)
expect(50, 75, "verifyRecipe", 6289, 6328, 7753, 3027)
learned[7753], bags[6289] = {}, 1
expect(99, 150, "cook", 6289, 6328, 7753, 3027)
assert(expect(75, 75, "cap").unlock.trainer == "Aska Mistrunner")
expect(300, 300, "outside")
local function extended(rank, cap, state, level)
    cooking.rank, cooking.maximum = rank, cap
    local result = model.combinedStep(profile, "Horde", level or 35, stock)
    assert(result.state == state, ("%d/%d expected %s, got %s"):format(rank, cap, state, result.state))
    return result
end
local catfish = extended(100, 150, "bridgeCook")
assert(catfish.stage.spell == 7753)
bags[6289] = 0
catfish = extended(100, 150, "verifyRecipe")
assert(catfish.stage.raw == 6308 and catfish.stage.recipe == 6330 and catfish.stage.spell == 7755)
assert(catfish.map == 1442 and table.concat(catfish.stage.difficulty, ",") == "100,140,160,180")
learned[7755], bags[6308] = {}, 1
assert(extended(174, 225, "cook").stage.spell == 7755)
assert(extended(175, 225, "bridgeCook").stage.spell == 7755)
assert(extended(180, 225, "verifyRecipe").stage.spell == 20916)
bags[6308] = 0
local trout = extended(175, 225, "verifyRecipe")
assert(
    trout.map == 1445
        and trout.stage.raw == 8365
        and trout.stage.recipe == 17062
        and trout.stage.vendor == "Wulan"
        and table.concat(trout.stage.difficulty, ",") == "175,215,235,255"
)
bags[17062] = 1
assert(extended(175, 225, "learn").stage.spell == 20916)
learned[20916], bags[8365] = {}, 0
fishing.rank, fishing.maximum = 150, 150
local missing = extended(175, 225, "fish")
assert(missing.fishingUnlock.book.item == 16083 and missing.fishingUnlock.target == 225)
bags[8365] = 1
assert(extended(175, 225, "cook").fishingUnlock == nil)
fishing.rank, fishing.maximum = 50, 75
local cookingCap = extended(150, 150, "cap")
assert(cookingCap.unlock.book.item == 16072 and cookingCap.bookCount == nil)
bags[16072] = 1
assert(extended(150, 150, "cap").bookCount == 1)

assert(extended(224, 225, "cook").stage.spell == 20916)
local artisanCooking = extended(225, 225, "cap", 34)
assert(artisanCooking.unlock.state == "level" and artisanCooking.unlock.requirement == 35)
artisanCooking = extended(225, 225, "cap")
assert(artisanCooking.unlock.source.quest == 6610 and artisanCooking.unlock.target == 300)
assert(artisanCooking.unlock.state == "quest" and artisanCooking.fishingUnlock == nil)
bags[8365] = 0
local yellowtail = extended(225, 300, "verifyRecipe")
assert(yellowtail.map == nil and yellowtail.stage.recipe == 13939 and yellowtail.stage.npcID == 8137)
assert(table.concat(yellowtail.stage.difficulty, ",") == "225,265,285,305")
bags[13939] = 1
assert(extended(225, 300, "learn").map == nil)
learned[18238], bags[4603] = {}, 0
fishing.rank, fishing.maximum = nil, 225
assert(extended(225, 300, "fishingUnknown").map == nil)
fishing.rank = 204
assert(extended(225, 300, "fishingSkill").map == nil)
fishing.rank = 205
yellowtail = extended(225, 300, "fish")
assert(
    yellowtail.stage.raw == 4603
        and yellowtail.stage.fishingMinimum == 205
        and yellowtail.stage.fishingNoEscape == 300
        and yellowtail.map == 1446
)
fishing.rank = 225
local artisanFishing = extended(225, 300, "fish", 34)
assert(artisanFishing.fishingUnlock.state == "level" and artisanFishing.fishingUnlock.requirement == 35)
artisanFishing = extended(225, 300, "fish")
assert(artisanFishing.fishingUnlock.state == "quest" and artisanFishing.fishingUnlock.source.quest == 6607)
fishing.rank, fishing.maximum = 300, 300
assert(extended(225, 300, "fish").fishingUnlock == nil)
fishing.rank, fishing.maximum = 1, 75
bags[4603] = 1
assert(extended(299, 300, "cook").stage.spell == 18238)
assert(extended(300, 300, "outside").stage == nil)
expect(0, 75, "unknown")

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
        SetTexture = function(self, value)
            self.texture = value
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
            GetItemCount = stock,
        },
    },
    upgrades = {},
    activities = {},
    verified = function()
        return verified
    end,
}
cooking.rank, cooking.maximum = 50, 75
local view = addon.RewardRecipeMaterialsView.new(core, frame(), frame())
view:refresh(true)
assert(#view.skills == 1 and not view.selectedSkill)
view.tabs[1].click(view.tabs[1])
assert(view.selectedSkill == "combined" and view.combined)
assert(view.tabs[1].ranks[2].label.text:find("50/75", 1, true) and view.tabs[1].icon.texture == 136245)
assert(view.body.text:find("Raw Longjaw Mud Snapper", 1, true))
cooking.rank = 75
view:refresh(true)
assert(view.body.text:find(addon.L.rewardProfessionCombinedCap, 1, true))
cooking.rank, cooking.maximum = 225, 225
view:refresh(true)
assert(view.body.text:find("#6610", 1, true) == nil) -- Level is unavailable in this fixture.
assert(view.body.text:find(addon.L.rewardProfessionCombinedArtisanLevelUnknown, 1, true))
cooking.maximum, bags[4603] = 300, 0
view:refresh(true)
assert(view.body.text:find("Pesca 205", 1, true) and not view.mapID)
cooking.rank = 300
view:refresh(true)
assert(view.body.text == addon.L.rewardProfessionCombinedOutside)
local leather = { id = 165, name = "Conciatura", rank = 25, maximum = 75, slot = 1 }
cooking.slot, fishing.slot = 5, 6
local function update(values, at, removed)
    addon.Profile.merge(
        profile,
        { professions = { values = values, observedAt = at, removed = removed } },
        true,
        at
    )
    view:refresh(true)
end
profile.professions = { values = { leather, cooking, fishing }, observedAt = 1 }
view:refresh(true)
assert(#view.skills == 2 and view.selectedSkill == "combined")
view.back.click()
view.tabs[1].click(view.tabs[1])
assert(view.selectedSkill == 165)
update({ cooking }, 2)
assert(#view.skills == 2 and view.selectedSkill == 165)
view.back.click()
view.tabs[2].click(view.tabs[2])
assert(view.selectedSkill == "combined")
update({ cooking }, 3, { [356] = true })
assert(#view.skills == 2 and view.selectedSkill == 185 and not view.combined)
update({ fishing }, 4)
assert(#view.skills == 2 and view.selectedSkill == "combined")
update({ fishing }, 5, { [185] = true })
assert(#view.skills == 2 and view.selectedSkill == 356)
update({}, 6, { [185] = true, [356] = true })
assert(#view.skills == 1 and not view.selectedSkill and view.tabs[1].skillID == 165)

local firstProfile = profile
profile = {
    professions = {
        values = {
            { id = 185, name = "Cooking", rank = 12, maximum = 75 },
            { id = 356, name = "Fishing" },
        },
    },
}
core.character = "other"
view:refresh()
assert(#view.skills == 1 and not view.selectedSkill and view.tabs[1].skillID == "combined")
assert(view.tabs[1].ranks[2].label.text:find("12/75", 1, true))
assert(view.tabs[1].ranks[1].label.text:find(addon.L.rewardProfessionSkillUnknown, 1, true))
assert(not view.tabs[1].ranks[1].label.text:find("300/300", 1, true))
profile, core.character = firstProfile, "player"
view:refresh()
assert(#view.skills == 1 and not view.selectedSkill and view.tabs[1].skillID == 165)
print("PASS combined route, exclusive cards, partial profile merge, selection and character switch")
