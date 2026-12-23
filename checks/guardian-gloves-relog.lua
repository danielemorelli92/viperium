local source = assert(arg[1])
local addon = {}
for _, name in ipairs({
    "Base",
    "Locale",
    "Profile",
    "SignalModel",
    "ProfessionAdvice",
    "RewardRecipeMaterials",
}) do
    assert(loadfile(source .. "/" .. name .. ".lua"))("Viperium", addon)
end
local skill = { id = 165, name = "Conciatura", rank = 165, maximum = 225 }
local materials = {
    { quantity = 4, options = { { id = 4234 } } },
    { quantity = 1, options = { { id = 4236 } } },
    { quantity = 1, options = { { id = 4291 } } },
}
local bags = { [4234] = 43, [4236] = 0, [4291] = 0 }
local function stock(id)
    return bags[id]
end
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
        SetWidth = function(self, value)
            self.width = value
        end,
        SetHeight = function(self, value)
            self.height = value
        end,
        SetPoint = function(self, anchor, x, y)
            if anchor == "TOPLEFT" and type(x) == "number" then
                self.left, self.topOffset = x, y
            end
        end,
        SetVerticalScroll = function(self, value)
            self.scrollY = value
        end,
        Click = function(self)
            self.click(self)
        end,
        SetScript = function(self, key, handler)
            if type(self.scripts) ~= "table" then
                self.scripts = {}
            end
            self.scripts[key] = handler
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
        GetVerticalScroll = function(self)
            return tonumber(self.scrollY) or 0
        end,
    }
    methods.CreateTexture = frame
    return setmetatable({ shown = true }, {
        __index = function(_, key)
            if key ~= "batchColumns" then
                return methods[key] or function() end
            end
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
-- Window bounds use the real shell size tokens.
local tokens = {}
assert(loadfile(source .. "/Theme.lua"))("Viperium", tokens)
addon.Theme.sizes = tokens.Theme.sizes
addon.Widgets = {
    display = function(value)
        return value
    end,
    itemIcon = function(parent)
        parent.itemIcon = frame()
    end,
    setItem = function(row, id)
        row.itemID = id
    end,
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

    platform = {
        read = function(_, fn, ...)
            return fn and fn(...)
        end,
        serverTime = function()
            return 0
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
addon.Theme.colors.gold = {}
addon.ProfileReader = {}
addon.BattlegroundHonor = { maintain = function() end }
for _, name in ipairs({
    "Store",
    "MemberProfiles",
    "RecipeReader",
    "DruidUpgrade",
    "PaladinUpgrade",
    "Upgrade",
    "Upgrades",
    "UI",
}) do
    assert(loadfile(source .. "/" .. name .. ".lua"))("Viperium", addon)
end
addon.Theme.setIcon = function() end
core.state = "authorized"
core.ready = function()
    return true
end
core.platform.time = function()
    return 100
end
local ui = setmetatable({
    core = core,
    frame = frame(),
    page = "overview",
    settingsSelected = false,
    admin = { refreshAccess = function() end },
    refreshNavigation = function() end,
    loading = { set = function() end },
    body = frame(),
    summary = frame(),
    adminStatus = frame(),
    action = frame(),
    discovery = frame(),
    equipCheckButton = frame(),
    summaryScroll = frame(),
    arrangeSummary = function() end,
    heading = frame(),
    pageAccent = frame(),
    pageIcon = frame(),
    applyWindowBounds = function() end,
}, addon.UI)

local main, alt = "Player-1-AAAA", "Player-1-BBBB"
local function enter(db)
    core.character, core.db = main, assert(addon.Store.open(db))
    core.identity = { key = "guild", guid = main }
    core.guild = { members = { [main] = true, [alt] = true } }
    core.roster = { members = { [main] = { nameKey = "main" }, [alt] = { nameKey = "alt" } } }
    core.profiles = addon.MemberProfiles.new(core)
    core.upgrades = addon.Upgrades.new(core)
    core.activities = {}
    ui.page, ui.activeView, ui.rewardRecipeMaterials = "overview", nil, nil
    ui:navigate("rewardRecipeMaterials")
    local view = assert(ui.activeView)
    assert(not view.guide.shown and view.tabs[1].shown)
    assert(view.tabs[1].ranks[1].label.text:find("165/225", 1, true))
    view.tabs[1].click(view.tabs[1])
    assert(view.guide.shown and not view.tabs[1].shown and view.back.shown)
    return view
end
local function snapshot(ingredients)
    return {
        professions = { values = { skill } },
        recipes = {
            [165] = {
                name = "Conciatura",
                values = {
                    [7156] = {
                        name = "Guardian Gloves",
                        observedAt = 90,
                        output = {
                            item = 5966,
                            minimum = 1,
                            maximum = 1,
                            materials = ingredients,
                            requirementsKnown = true,
                            -- These are stale and must never drive the UI.
                            have = 80,
                            stationMet = true,
                        },
                    },
                },
            },
        },
    }
end
local saved = {
    schemaVersion = 2,
    ["local"] = {
        profiles = {
            guild = {
                [main] = snapshot(materials),
                [alt] = { professions = { values = { skill } } },
            },
        },
    },
    guilds = {},
}
local function batch(view)
    assert(view.recipeRow.label.text:find("Fino a 185 · 20 da creare", 1, true))
    for row, expected in ipairs({ { "80", "43", "37" }, { "20", "0", "20" }, { "20", "0", "20" } }) do
        for column, value in ipairs(expected) do
            local label = view.reagentRows[row].batchColumns[column]
            assert(label.shown and label.text:match("\n(.+)$") == value)
        end
    end
end
local view = enter(saved)
batch(view)
assert(view.body.text:find("postazione", 1, true))
assert(view.stepCaption.text == "Indicazioni")
view.back.click()
assert(not view.guide.shown and view.tabs[1].shown)
view.tabs[1].click(view.tabs[1])
batch(view)
view = enter(saved)
batch(view)

core.character = alt
ui:refresh()
assert(not view.guide.shown)
view.tabs[1].click(view.tabs[1])
assert(not view.recipeRow.label.text:find("20 da creare", 1, true))
core.character = main
ui:refresh()
view.tabs[1].click(view.tabs[1])
batch(view)
local current = saved["local"].profiles.guild[main]
local complete = current.recipes
current.recipes = snapshot({ materials[1], materials[2] }).recipes
ui:refresh()
assert(not view.recipeRow.label.text:find("20 da creare", 1, true))
current.recipes = complete
bags[4234] = nil
core.upgrades:bagChanged()
ui:refresh()
assert(view.reagentRows[1].batchColumns[3].text:match("\n(.+)$") == "—")
bags[4234] = 43
core.upgrades:bagChanged()
ui:refresh()
batch(view)

-- A partial native read must preserve the previously learned complete schematic.
local function owned()
    return { professionID = 165, professionName = "Conciatura" }
end
core.platform.plain = function(_, value)
    return value
end
core.platform.api.C_TradeSkillUI = {
    IsTradeSkillReady = function()
        return true
    end,
    IsTradeSkillLinked = function()
        return false
    end,
    IsTradeSkillGuild = function()
        return false
    end,
    IsTradeSkillGuildMember = function()
        return false
    end,
    IsNPCCrafting = function()
        return false
    end,
    GetChildProfessionInfo = owned,
    GetProfessionInfoByRecipeID = owned,
    GetAllRecipeIDs = function()
        return { 7156 }
    end,
    GetRecipeInfo = function(id)
        return id == 7156 and { learned = true, name = "Guardian Gloves" } or nil
    end,
    GetRecipeSchematic = function()
        return {
            recipeID = 7156,
            outputItemID = 5966,
            quantityMin = 1,
            quantityMax = 1,
            reagentSlotSchematics = {
                { required = true, quantityRequired = 4, reagents = { { itemID = 4234 } } },
            },
        }
    end,
}
current.recipes = assert(addon.RecipeReader.scan(core.platform, 100, current.recipes))
assert(current.recipes[165].values[7156].output.materials == materials)
view = enter(saved)
batch(view)

-- A complete current scan takes precedence; a subsequent partial scan
-- can still use the saved schematic without asserting live requirements.
local function capture(materialsObserved)
    core.activities.professionOwner = main
    core.activities.professionRecipes = {
        [165] = {
            rank = 165,
            maximum = 225,
            recipes = {
                {
                    id = 7156,
                    name = "Guardian Gloves",
                    difficulty = "optimal",
                    gates = "clear",
                    skillUpConfirmed = true,
                    materials = materialsObserved,
                },
            },
        },
    }
    ui:refresh()
end
capture(materials)
batch(view)
assert(not view.body.text:find("Ricetta salvata", 1, true))
capture(nil)
batch(view)
assert(view.body.text:find("Ricetta salvata", 1, true))
current.recipes = snapshot({ materials[1] }).recipes
ui:refresh()
assert(not view.recipeRow.label.text:find("20 da creare", 1, true))
print("PASS Guardian Gloves from saved own profile, current bags, incomplete read and alt isolation")

local previousRuntime = arg[2]
if previousRuntime then
    local oldAddon = { Profile = addon.Profile }
    assert(loadfile(previousRuntime .. "/Base.lua"))("Viperium", oldAddon)
    assert(loadfile(previousRuntime .. "/RecipeReader.lua"))("Viperium", oldAddon)
    local trades = core.platform.api.C_TradeSkillUI
    trades.GetRecipeSchematic = function()
        local slots = {}
        for index, slot in ipairs(materials) do
            slots[index] = {
                required = true,
                quantityRequired = slot.quantity,
                reagents = { { itemID = slot.options[1].id } },
            }
        end
        return {
            recipeID = 7156,
            outputItemID = 5966,
            quantityMin = 1,
            quantityMax = 1,
            reagentSlotSchematics = slots,
        }
    end
    current.recipes = assert(oldAddon.RecipeReader.scan(core.platform, 90))
    view = enter(saved)
    batch(view)
    print("PASS compatible upgrade using the frozen 2.25.0 recipe writer")
end

-- Use the real page bounds with an undersized and with a normal viewport.
local viewportWidth, viewportHeight = 1200, 900
UIParent = {
    GetWidth = function()
        return viewportWidth
    end,
    GetHeight = function()
        return viewportHeight
    end,
}
local bounds
ui.frame.SetResizeBounds = function(_, ...)
    bounds = { ... }
end
ui.preferredWidth, ui.preferredHeight = 680, 440
addon.UI.applyWindowBounds(ui)
assert(bounds[1] == 884 and bounds[2] == 622 and bounds[3] == 1200 and bounds[4] == 900)
viewportWidth, viewportHeight = 750, 480
addon.UI.applyWindowBounds(ui)
assert(bounds[1] == 750 and bounds[2] == 480 and bounds[3] == 750 and bounds[4] == 480)
print("PASS Professioni chooser, Back and window bounds")

local leatherProfessions = current.professions
current.professions = { values = { { id = 393, name = "Scuoiatura", rank = 1, maximum = 75 } } }
ui:refresh()
assert(not view.guide.shown and view.tabs[1].skillID == 393)
view.tabs[1].click(view.tabs[1])
assert(view.guide.shown and not view.recipeRow.shown and view.body.text:find("Durotar", 1, true))
current.professions = leatherProfessions
print("PASS Skinning opens a gathering step without a craft")

-- Follow is automatic. Next/previous explicitly select a route entry.
current.recipes = snapshot(materials).recipes
ui:refresh()
assert(not view.guide.shown)
view.tabs[1].click(view.tabs[1])
batch(view)
local function click(control)
    assert(control.enabled ~= false)
    control.click(control)
end
assert(view.routeNav.shown and view.route.index == view.route.current)
click(view.routeButtons[3])
assert(view.recipeRow.label.text:find("Thick Armor Kit", 1, true))
assert(view.body.text:find("Non risulta che tu conosca questa ricetta", 1, true))
assert(view.body.text:find("Istruttore", 1, true) and not view.reagentRows[1].shown)
click(view.routeButtons[3])
assert(view.recipeRow.label.text:find("Nightscape Pants", 1, true))
local inspected = view.route.index
local priorCurrent = view.route.current
bags[4234] = 9
core.upgrades:bagChanged()
ui:refresh()
assert(view.route.index == inspected and view.route.current == priorCurrent)
skill.rank = 185
current.professions = { values = { skill } }
ui:refresh()
assert(view.route.index == inspected and view.route.current == priorCurrent + 1)
assert(view.recipeRow.label.text:find("Nightscape Pants", 1, true))
click(view.routeButtons[3])
assert(view.recipeRow.label.text:find("Rugged Armor Kit", 1, true))
assert(view.body.text:find("225", 1, true))
click(view.routeButtons[1])
assert(view.route.index == inspected)
click(view.routeButtons[2])
assert(view.route.current == priorCurrent + 1 and not view.inspectedStage)
assert(view.recipeRow.label.text:find("Thick Armor Kit", 1, true))

-- Thick Armor Kits only have a documented exact count until 195.
-- Following the live rank swaps to the next existing recommendation at 205.
local function setRank(value, difficulty)
    skill.rank = value
    current.professions = { values = { skill } }
    core.activities.professionOwner = main
    core.activities.professionRecipes = {
        [165] = {
            rank = value,
            maximum = 225,
            recipes = {
                {
                    id = 10487,
                    name = "Thick Armor Kit",
                    difficulty = difficulty,
                    gates = "clear",
                    skillUpConfirmed = true,
                    materials = { { quantity = 5, options = { { id = 4304 } } } },
                },
            },
        },
    }
    ui:refresh()
end
setRank(185, "optimal")
assert(view.recipeRow.label.text:find("Fino a 195 · 10 da creare", 1, true))
setRank(195, "medium")
assert(view.recipeRow.label.text:find("Quantità ancora da calcolare", 1, true))
setRank(205)
assert(view.route.current == inspected and view.recipeRow.label.text:find("Nightscape Pants", 1, true))
assert(not view.inspectedStage)
print(
    "PASS Leatherworking navigation, pinned preview, cap, advancing recommendation and 195–205 coverage gap"
)

skill.rank = 165
current.professions = { values = { skill } }
current.recipes = snapshot(materials).recipes
bags[4234], bags[4236], bags[4291] = 43, 0, 0
view = enter(saved)
batch(view)
local api = core.platform.api
for _, name in ipairs({ "GetMerchantNumItems", "GetMerchantItemLink", "GetMerchantItemInfo" }) do
    api[name] = function()
        error("Static catalog must never read the merchant")
    end
end
assert(view.merchantSources.text:find("Orgrimmar · Tamar · Silken Thread", 1, true))
assert(view.merchantSources.text:find("450 rame per pezzo", 1, true))
assert(view.merchantSources.text:find("20 mancanti · 9000 rame", 1, true))
assert(view.gatheringSources.text:find("Raccolta e asta", 1, true))
bags[4291] = 7
core.upgrades:bagChanged()
ui:refresh()
assert(view.merchantSources.text:find("13 mancanti · 5850 rame", 1, true))
bags[4291] = nil
core.upgrades:bagChanged()
ui:refresh()
assert(view.merchantSources.text:find("Apri le borse", 1, true))
assert(not view.merchantSources.text:find("Costo a listino per", 1, true))
print("PASS static Tamar price, known and unknown stock, no merchant API calls")

-- Exercise context events after entering Professioni through the normal route.
assert(loadfile(source .. "/NameCatalog.lua"))("Viperium", addon)
local currentMap, bind, instance = 9001, "Orgrimmar", false
local mapInfo = {
    [1454] = { name = "Orgrimmar", mapType = 3 },
    [1456] = { name = "Picco del Tuono", mapType = 3 },
    [1458] = { name = "Sepulcra", mapType = 3 },
    [9001] = { name = "Radura degli Anziani", mapType = 5, parentMapID = 1456 },
    [9002] = { name = "Istanza", mapType = 4, parentMapID = 1456 },
    [1412] = { name = "Mulgore", mapType = 3, parentMapID = 1414 },
}
api.C_Map = {
    GetBestMapForUnit = function(unit)
        assert(unit == "player")
        return currentMap
    end,
    GetMapInfo = function(id)
        return mapInfo[id]
    end,
}
api.Enum = { UIMapType = { Zone = 3, Dungeon = 4, Micro = 5 } }
api.GetBindLocation = function()
    return bind
end
api.IsInInstance = function()
    return instance
end
bags[4291] = 0
view = enter(saved)
batch(view)
local function shows(text)
    assert(view.merchantSources.text:find(text, 1, true), view.merchantSources.text)
end
shows("Picco del Tuono (qui)")
shows("Shadi Mistrunner")
assert(not view.merchantSources.text:find("rame per pezzo", 1, true))
assert(not view.merchantSources.text:find("Costo a listino", 1, true))

local eventFrame, dispatch = frame()
eventFrame.SetScript = function(_, script, fn)
    assert(script == "OnEvent")
    dispatch = fn
end
CreateFrame = function()
    return eventFrame
end
addon.Platform = {
    new = function()
        return core.platform
    end,
}
assert(loadfile(source .. "/Main.lua"))("Viperium", addon)
CreateFrame = frame
local function upvalue(fn, name, replacement)
    for index = 1, math.huge do
        local key, value = debug.getupvalue(fn, index)
        assert(key, name)
        if key == name then
            if replacement then
                debug.setupvalue(fn, index, replacement)
            end
            return value
        end
    end
end
upvalue(dispatch, "core", core)
local handlers = upvalue(dispatch, "handlers")
-- Wire the UI into the shared refresh reached by the real zone handler.
local craftingContextChanged = upvalue(handlers.ZONE_CHANGED, "craftingContextChanged")
upvalue(craftingContextChanged, "ui", ui)
core.activities.invalidate = function() end
local function contextEvent(name)
    local recipeLabel = view.recipeRow.label.text
    dispatch(eventFrame, name)
    assert(view.recipeRow.label.text == recipeLabel)
    batch(view)
end
local beforeZone = view.merchantSources.text
currentMap = 1412
contextEvent("ZONE_CHANGED_NEW_AREA")
assert(view.merchantSources.text ~= beforeZone)
shows("Orgrimmar (Pietra del Ritorno)")
shows("450 rame per pezzo")
currentMap = 9001
contextEvent("ZONE_CHANGED")
shows("Picco del Tuono (qui)")
currentMap = 1412
contextEvent("ZONE_CHANGED")
shows("Orgrimmar (Pietra del Ritorno)")
bind = "Picco del Tuono"
contextEvent("HEARTHSTONE_BOUND")
shows("Picco del Tuono (Pietra del Ritorno)")
assert(not view.merchantSources.text:find("rame per pezzo", 1, true))
assert(not view.merchantSources.text:find("526", 1, true))
bind = "Sepulcra"
contextEvent("HEARTHSTONE_BOUND")
shows("Sepulcra (Pietra del Ritorno)")
shows("Alternativa · Orgrimmar · Tamar")
bind = "Locanda di Bloodhoof"
contextEvent("HEARTHSTONE_BOUND")
shows("Orgrimmar (predefinita)")
bind = nil
currentMap = 9002
contextEvent("ZONE_CHANGED_INDOORS")
shows("Orgrimmar (predefinita)")
currentMap, instance = 1456, true
contextEvent("ZONE_CHANGED_INDOORS")
shows("Orgrimmar (predefinita)")
instance = false
print(
    "PASS capital hierarchy, localized capital bind, alternatives, fallback and event-only merchant refresh"
)

-- Separate checklist: two non-contiguous selections, with a shared reagent.
currentMap = 1412
bags[4291], bags[4304] = 24, nil
view = enter(saved)
click(view.routeButtons[3])
local selectedStage = view.route.index
assert(view.recipeRow.label.text:find("Thick Armor Kit", 1, true))
local counts = {}
api.GetItemCount = function(id)
    counts[id] = (counts[id] or 0) + 1
    return bags[id]
end
click(view.openMaterialPlan)
local function prep(text)
    local summary = view.materialPlan.summary
    assert(view.materialPlan.frame.shown and summary.text:find(text, 1, true), summary.text)
end
local function chooseInterval(text)
    for _, row in ipairs(view.materialPlan.rows) do
        if row.shown and row.label.text:find(text, 1, true) then
            click(row)
            return
        end
    end
    error(text)
end
prep("Seleziona le fasce")
assert(next(counts) == nil and not view.guide.shown)
chooseInterval("Guardian Gloves · 165–185")
counts = {}
chooseInterval("Nightscape Pants · 205–225")
prep("Inclusa 165–185")
prep("Inclusa 205–225")
prep("Silken Thread · Totale 100 · In borsa 24 · Da procurare 76")
prep("Thick Leather · Totale 280 · In borsa — · Da procurare —")
for _, id in ipairs({ 4234, 4236, 4291, 4304 }) do
    assert(counts[id] == 1)
end
assert(not view.materialPlan.summary.text:find("Thick Armor Kit", 1, true))
bags[4291] = 28
core.upgrades:bagChanged()
ui:refresh()
assert(view.route.index == selectedStage)
prep("Silken Thread · Totale 100 · In borsa 28 · Da procurare 72")
skill.rank = 170
current.professions = { values = { skill } }
ui:refresh()
prep("Guardian Gloves · 170–185")
prep("Silken Thread · Totale 95 · In borsa 28 · Da procurare 67")
click(view.materialPlan.back)
assert(view.guide.shown and not view.materialPlan.frame.shown)
assert(view.route.index == selectedStage and view.recipeRow.label.text:find("Thick Armor Kit", 1, true))
click(view.routeButtons[2])
assert(not view.inspectedStage)
skill.rank = 165
current.professions = { values = { skill } }
print("PASS explicit non-contiguous selections, one stock subtraction, unknown and retained preview")

local nativeSource = arg[3]
if nativeSource then
    local build, combat, learned = "71542", false, true
    local open, selected, response, openings = false, nil, nil, 0
    local trades = core.platform.api.C_TradeSkillUI or {}
    C_TradeSkillUI = trades
    trades.GetTradeSkillLineForRecipe = function(id)
        assert(id == 7156)
        return 165, "Leatherworking"
    end
    trades.GetRecipeInfo = function(id)
        if id ~= 7156 then
            return nil
        end
        return { recipeID = id, learned = learned }
    end
    trades.GetBaseProfessionInfo = function()
        return open and { professionID = 165 } or nil
    end
    trades.GetChildProfessionInfo = trades.GetBaseProfessionInfo
    trades.OpenTradeSkill = function(id)
        assert(id == 165 and not open)
        assert(response == 7156)
        open, selected, openings = true, response, openings + 1
        return true
    end
    ProfessionsFrame_LoadUI = function() end
    ProfessionsFrame = {
        recipesTabID = 1,
        SetTab = function(_, id)
            assert(id == 1)
        end,
        SetOpenRecipeResponse = function(_, skillLine, recipe)
            assert(skillLine == 165 and recipe == 7156)
            response = recipe
        end,
    }
    EventRegistry = {
        TriggerEvent = function(_, event, info)
            assert(event == "ProfessionsRecipeListMixin.Event.OnRecipeSelected")
            selected = info.recipeID
        end,
    }
    assert(loadfile(nativeSource))()
    api.ProfessionsUtil = ProfessionsUtil
    api.C_TradeSkillUI = trades
    api.WOW_PROJECT_ID = addon.project
    api.GetBuildInfo = function()
        return "1.60.1", build
    end
    api.InCombatLockdown = function()
        return combat
    end
    bags[4291] = 0

    -- The unobserved suggestion and unsupported build expose no shortcut.
    current.recipes = {}
    view = enter(saved)
    assert(not view.nativeRecipe.shown)
    current.recipes = snapshot(materials).recipes
    build = "71427"
    view = enter(saved)
    assert(not view.nativeRecipe.shown)
    build = "71542"
    view = enter(saved)
    assert(view.nativeRecipe.shown)
    combat = true
    view.nativeRecipe.click()
    assert(not open and not selected and view.nativeRecipeStatus.shown)
    combat = false
    assert(not open, "Click in combat must not queue a native operation")
    learned = false
    view.nativeRecipe.click()
    assert(not open and not selected)
    learned = true
    view.nativeRecipe.click()
    assert(open and selected == 7156 and openings == 1)
    selected = 10487
    view.nativeRecipe.click()
    assert(open and selected == 7156 and openings == 1)
    batch(view)
    assert(view.merchantSources.shown)
    print(
        "PASS Blizzard 71542 helper from the learned card, closed/open profession, combat and unknown recipe"
    )
end

local leather = { id = 165, name = "Conciatura", rank = 165, maximum = 225 }
local firstAid = { id = 129, name = "Primo Soccorso", rank = 200, maximum = 225 }
local skinning = { id = 393, name = "Scuoiatura", rank = 100, maximum = 150 }
local cooking = { id = 185, name = "Cucina", rank = 225, maximum = 300 }
local fishing = { id = 356, name = "Pesca", rank = 91, maximum = 150 }
api.InCombatLockdown = function()
    return false
end
current.professions = { values = { leather, firstAid, skinning, cooking, fishing } }
ui.page, ui.activeView, ui.rewardRecipeMaterials = "overview", nil, nil
ui:navigate("rewardRecipeMaterials")
view = assert(ui.activeView)
local function viewport(width, height)
    view.scroll.GetWidth = function()
        return width
    end
    view.scroll.GetHeight = function()
        return height
    end
    view:layout()
end
viewport(755, 590) -- Useful area from the 1050 × 723 screenshot.
local first, second, third, fourth = unpack(view.tabs, 1, 4)
assert(#view.skills == 4 and not view.guide.shown)
assert(first.left == third.left and second.left == fourth.left and first.left + first.width < second.left)
assert(first.topOffset == second.topOffset and third.topOffset == fourth.topOffset)
assert(first.bottom < third.top and first.height >= 146)
assert(second.left + second.width <= 755)
local combined = third
assert(combined.skillID == "combined")
assert(combined.ranks[1].label.text:find("91/150", 1, true))
assert(combined.ranks[2].label.text:find("225/300", 1, true))
assert(combined.ranks[1].track.shown and combined.ranks[2].track.shown)
assert(combined.ranks[1].fraction ~= combined.ranks[2].fraction)
combined.scripts.OnEnter(combined)
assert(combined.marker.shown and combined.focusLine.shown)
combined.scripts.OnLeave(combined)
assert(not combined.marker.shown)
combined.click(combined)
assert(view.guide.shown and not combined.shown and view.selectedSkill == "combined")
view.back.click()
assert(
    not view.guide.shown
        and combined.shown
        and combined.marker.text == "|TInterface\\RaidFrame\\ReadyCheck-Ready:0|t"
)
local previousRank = combined.ranks[1]
fishing.rank = 92
current.professions = { values = { leather, firstAid, skinning, cooking, fishing } }
ui:refresh()
assert(view.tabs[3] == combined and combined.ranks[1] == previousRank)
assert(previousRank.label.text:find("92/150", 1, true))

viewport(358, 410)
assert(first.left == second.left and second.left == third.left and third.left == fourth.left)
assert(first.bottom < second.top and second.bottom < third.top and third.bottom < fourth.top)
assert(view.content.height > 410)
for _ = 1, 4 do
    view.choiceKeys.scripts.OnKeyDown(view.choiceKeys, "TAB")
end
assert(view.choiceFocus == 4 and fourth.focusLine.shown and view.scroll:GetVerticalScroll() > 0)
view.choiceKeys.scripts.OnKeyDown(view.choiceKeys, "ENTER")
assert(view.selectedSkill == 393 and view.guide.shown)
view.back.click()
local tailoring = { id = 197, name = "Sartoria", rank = 5, maximum = 75 }
for _, cases in ipairs({
    { leather },
    { leather, firstAid },
    { leather, firstAid, skinning, cooking, fishing, tailoring },
}) do
    current.professions = { values = cases }
    ui:refresh()
    local expected = #cases == 6 and 5 or #cases
    assert(#view.skills == expected)
    for index, card in ipairs(view.tabs) do
        assert(card.shown == (index <= expected))
    end
end
print("PASS Professioni cards at 755 px and 358 px, layout, ranks, focus, scroll, selection and reuse")

skill.rank = 185
current.professions = { values = { skill } }
current.recipes = snapshot(materials).recipes
bags[4291], bags[4304] = 10, 29
view.back.click()
ui:refresh()
view.tabs[1].click(view.tabs[1])
core.activities.professionOwner = main
local kit = {
    id = 10487,
    item = 8173,
    name = "Thick Armor Kit",
    difficulty = "optimal",
    gates = "clear",
    skillUpConfirmed = true,
    materials = {
        { quantity = 5, options = { { id = 4304 } } },
        { quantity = 1, options = { { id = 4291 } } },
    },
}
core.activities.professionRecipes = { [165] = { rank = 185, maximum = 225, recipes = { kit } } }
ui:refresh()
local function liveKit()
    assert(
        view.recipeRow.itemID == 8173,
        tostring(view.recipeRow.itemID) .. " " .. tostring(view.recipeRow.label.text)
    )
    assert(view.recipeRow.label.text:find("Fino a 195 · 10 da creare · +10 competenza", 1, true))
    for row, expected in ipairs({ { "10", "10", "0" }, { "50", "29", "21" } }) do
        for column, value in ipairs(expected) do
            local label = view.reagentRows[row].batchColumns[column]
            assert(label.shown and label.text:match("\n(.+)$") == value)
        end
    end
end
liveKit()
click(view.routeButtons[3])
click(view.routeButtons[1])
assert(view.inspectedStage == view.route.current)
liveKit()
print("PASS Thick Armor Kit remains live on manual return to the current step")

local requested, icons = {}, {}
api.C_Item = {
    GetItemIconByID = function(id)
        return icons[id]
    end,
    RequestLoadItemDataByID = function(id)
        requested[id] = (requested[id] or 0) + 1
    end,
}
local tradeAPI = api.C_TradeSkillUI
local openBook = false
tradeAPI.IsTradeSkillReady = function()
    return openBook
end
tradeAPI.GetRecipeInfo = function(id)
    return { recipeID = id, learned = false }
end
tradeAPI.GetChildProfessionInfo = owned
tradeAPI.GetProfessionInfoByRecipeID = owned
click(view.routeButtons[3])
assert(
    view.recipeRow.itemID == 8193
        and view.body.text:find("Non risulta che tu conosca questa ricetta", 1, true)
)
assert(view.body.text:find("Hahrana Ironhide · Feralas · Conciatura 205", 1, true))
assert(view.materials.text:find("Thick Leather ×14", 1, true))
assert(view.materials.text:find("Silken Thread ×4", 1, true))
assert(view.recipeRow.itemIcon.texture == 133611 and requested[8193] == 1)
openBook = true
view:refresh(true)
assert(view.body.text:find("Ricetta non appresa.", 1, true))
assert(requested[8193] == 1 and not view.nativeRecipe.shown)
icons[8193] = 123456
dispatch(eventFrame, "ITEM_DATA_LOAD_RESULT", 8173, true)
assert(view.recipeRow.itemIcon.texture == 133611)
dispatch(eventFrame, "ITEM_DATA_LOAD_RESULT", 8193, true)
assert(view.recipeRow.itemIcon.texture == 123456 and requested[8193] == 1)
for _, expected in ipairs({
    { 15564, "Rugged Armor Kit", "Hahrana Ironhide", "Rugged Leather ×5" },
    { 15083, "Wicked Leather Gauntlets", "Werg Thickblade", "Rugged Leather ×8" },
    { 15086, "Wicked Leather Headband", "Jadefire Trickster", "Rugged Leather ×12" },
    { 15094, "Runic Leather Headband", "Jase Farlane", "Runecloth ×10" },
}) do
    click(view.routeButtons[3])
    assert(view.recipeRow.itemID == expected[1] and view.recipeRow.label.text:find(expected[2], 1, true))
    assert(view.body.text:find(expected[3], 1, true) and view.materials.text:find(expected[4], 1, true))
    local _, sourceLines = view.body.text:gsub("Dove impararla", "")
    assert(sourceLines == 1 and not view.nativeRecipe.shown and not view.reagentRows[1].shown)
end
assert(view.body.text:find("Conciatura 265", 1, true) and view.body.text:find("Schema #15756", 1, true))
print("PASS future recipe products, learn sources, recipe observation and one delayed native icon request")

local runicStage = view.route.index
click(view.openMaterialPlan)
assert(view.materialPlan.title.text:find("185/225", 1, true))
chooseInterval("Thick Armor Kit · 185–195")
chooseInterval("Thick Armor Kit · 195–205")
chooseInterval("Runic Leather Headband · 275–285")
prep("Inclusa 185–195")
prep("Da stimare 195–205")
prep("Da sbloccare 275–285")
prep("Subtotale delle fasce incluse")
prep("Silken Thread · Totale 10 · In borsa 10 · Da procurare 0")
prep("Thick Leather · Totale 50 · In borsa 29 · Da procurare 21")
assert(not view.materialPlan.summary.text:find("300", 1, true))
assert(not view.materialPlan.summary.text:find("Rugged Leather", 1, true))
click(view.materialPlan.back)
assert(view.route.index == runicStage and view.guide.shown and view.recipeRow.itemID == 15094)
print("PASS live 185/225 selection ending at 285, limited subtotal and return to Runic Headband")
