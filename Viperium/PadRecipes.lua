local _, addon = ...
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local Mouse, Parts, Sources = addon.RecipeExchangeView, addon.PadParts, addon.RecipeSources
local Catalog = addon.NameCatalog
local colors, display, words = Theme.colors, Widgets.display, L.padRecipes
local moment = addon.CalendarWords.shortMoment
local ui = Mouse.ui

-- Ricette with the joystick: LT and RT turn the missing ones of each profession, the
-- copies of the character, the requests and the offers, each a list with its sheet
-- (PadList.lua). What is missing, where it is found and who has it is of the page of
-- the mouse; only what is drawn is new.
local View = setmetatable({}, { __index = Mouse })
View.__index = View
addon.PadRecipes = View

-- How long a request or an offer made with X lasts, in days; «Altro» has the others.
local LASTS, OFFERED = 14, 7
local lists = { "bags", "W", "O" }

function View.new(core, parent, heading)
    local pane = Parts.pane(parent, heading)
    local self = setmetatable({
        core = core,
        recipes = core.recipes,
        pane = pane,
        signed = true,
        query = "",
        mode = "missing",
        sort = { field = "skill", descending = false },
        does = {},
    }, View)
    self.list = addon.PadList.new(core, pane, function(key)
        self:turn(key)
        self:refresh()
    end)
    self.note = Parts.line(pane, "padNote", colors.goldTitle)
    self.note:SetPoint("BOTTOMLEFT", 0, 4)
    -- Never seen: its words come from the letters (Letters.lua).
    self.search = Theme.textField(pane, 200, L.recipeSearch, 80)
    self.search:Hide()
    self.search.letterTitle = words.search
    local function changed(field)
        local query = Catalog.key(field:GetText() or "")
        if query ~= self.query then
            self.query = query
            self:refresh()
        end
    end
    self.search.wrote = changed
    self.search:HookScript("OnTextChanged", changed)
    return self
end

-- A control of «Altro», made once.
function View:action(key, run)
    self.does[key] = self.does[key] or Parts.hidden(self.pane, run)
    return self.does[key]
end

--- The list `key`: a profession by its number, or one of the three others.
function View:turn(key)
    self.mode = type(key) == "number" and "missing" or key
    self.profession = type(key) == "number" and key or self.profession
    self.status = nil
end

--- Shows a recipe, as when a notice leads to who looks for it.
function View:open(item, owner, row)
    self:turn(row and row.kind or "bags")
    self.query = ""
    self.search:SetText("")
    self.list:point((owner or "") .. ":" .. item)
    self:refresh()
end

-- The sheet --------------------------------------------------------------------------

local function add(facts, fact, other)
    if type(fact) == "table" then
        facts[#facts + 1] = { fact[1], addon.joined(fact[2], fact.detail) }
    elseif fact then
        facts[#facts + 1] = { other, fact }
    end
end

-- Who could use a copy of the character.
local function candidatesOf(self, recipe)
    local rows = {}
    for _, candidate in ipairs(self.recipes:candidates(recipe)) do
        rows[#rows + 1] = {
            "members",
            display(candidate.name or L.none),
            addon.joined(
                L["recipeTier" .. candidate.tier],
                candidate.rank and tostring(candidate.rank),
                candidate.evidence and L[candidate.evidence]
            ),
        }
    end
    return rows[1] and { { L.recipeCandidates, rows } } or nil
end

local function sheetOf(self, entry, at)
    local recipe = self.recipes:metadataFor(entry.recipe.item) or entry.recipe
    local facts, lines = {}, {}
    for _, source in ipairs(Sources.all(recipe, self.core)) do
        add(facts, Sources.fact(source), L.recipeSourcesTitle)
    end
    if entry.row then
        local row = entry.row
        facts[#facts + 1] = {
            row.kind == "O" and words.offers or words.wants,
            display(entry.name or L.none),
        }
        facts[#facts + 1] = {
            words.lasts,
            row.expires == 0 and L.recipeNoExpiry or L.recipeUntil:format(moment(row.expires, at)),
        }
    end
    for _, holder in ipairs(entry.holders or {}) do
        facts[#facts + 1] = { words.offers, display(holder.name or L.none) }
    end
    ui.addOwned(self, recipe, lines)
    local bags = self.recipes:inventory("bags")
    if bags.items[recipe.item] and not bags.available[recipe.item] then
        lines[#lines + 1] = L.recipeOfferBound
    end
    if entry.wish then
        lines[#lines + 1] = L.recipeYouWant
    end
    return {
        title = ui.nameOf(recipe),
        color = entry.color,
        text = ui.metaOf(recipe),
        note = lines[1] and table.concat(lines, "\n") or nil,
        facts = facts,
        parts = bags.items[recipe.item] and candidatesOf(self, recipe) or nil,
    }
end

-- The rows ----------------------------------------------------------------------------

-- What X does with a recipe: ask who has it, look for it, offer the copy.
local function goldOf(self, entry)
    local item, own = entry.recipe.item, self.core.character
    local offer = entry.offer or entry.row and entry.active and entry.owner ~= own and entry.row
    if offer and not entry.location then
        local owner = entry.offer and entry.offer.owner or entry.owner
        return {
            entry.row and entry.row.kind == "W" and L.recipeContact or L.recipeAskIt,
            function()
                self:whisper(owner, item)
            end,
        }
    elseif self.mode == "missing" then
        if not entry.location and not entry.wish and entry.recipe.transferable ~= false then
            return {
                L.recipeCreateWish,
                function()
                    self:statusOf(self.recipes:publish("W", item, LASTS))
                end,
            }
        end
    elseif
        self.mode == "bags"
        and self.recipes:inventory("bags").available[item]
        and not self.offered[item]
    then
        return {
            L.recipeCreateOffer,
            function()
                self:statusOf(self.recipes:publish("O", item, OFFERED))
            end,
        }
    end
end

-- The request or the offer of the character that this row speaks of, still open.
local function openOne(self, entry)
    return entry.wish
        or entry.row and entry.active and entry.owner == self.core.character and entry.row
        or self.mode == "bags" and self.offered[entry.recipe.item]
        or nil
end

local function rowOf(self, entry, key, at)
    local recipe = entry.recipe
    local where = ui.whereText(entry, self.mode == "missing", self.core)
    entry.color = Theme.qualityColor(Theme.itemQuality(recipe.item))
    return {
        key = key,
        entry = entry,
        current = openOne(self, entry),
        name = ui.nameOf(recipe),
        text = where,
        color = entry.color,
        value = recipe.rank and tostring(recipe.rank) or nil,
        item = recipe.item,
        primary = goldOf(self, entry),
        sheet = function()
            return sheetOf(self, entry, at)
        end,
    }
end

-- The page ------------------------------------------------------------------------------

-- The offers of the character that are open, by item.
local function offeredOf(self)
    local offered = {}
    for _, entry in ipairs(self.recipes:find("O")) do
        if entry.active and entry.owner == self.core.character then
            offered[entry.recipe.item] = entry.row
        end
    end
    return offered
end

function View:refresh()
    local at = self.core.platform:serverTime()
    if not (at and self.recipes.registered and self.core:verified()) then
        self.list:set({ { "missing", L.recipeMissing } }, "missing", {}, L.unavailable)
        Theme.setText(self.note, "")
        return
    end
    if not self.nextRecovery or at >= self.nextRecovery then
        self.nextRecovery = at + 300
        self.recipes:touch()
    end
    local entries, status, initial = self:missing(at)
    local names = {}
    for index, skill in ipairs(self.professions) do
        names[index] = {
            skill.id,
            display(addon.GameNames.profession(skill.name)),
            skill == self.skill and #entries > 0 and #entries or nil,
        }
    end
    if not names[1] then
        names[1] = { "missing", L.recipeMissing }
    end
    for _, key in ipairs(lists) do
        names[#names + 1] = { key, words.lists[key], #self.recipes:find(key) }
    end
    local missing = self.mode == "missing"
    if not missing then
        entries, status, initial = self.recipes:find(self.mode), "recipeEmpty", nil
    end
    self.offered = offeredOf(self)
    local key = not missing and self.mode or self.skill and self.skill.id or "missing"
    local found = self:arranged(initial and {} or entries, self.query, missing)
    local rows, first = {}, nil
    local rank = missing and self.skill and self.skill.rank
    for index, entry in ipairs(found) do
        local id = (entry.owner or "") .. ":" .. entry.recipe.item
        rows[index] = {
            key = id,
            make = function()
                return rowOf(self, entry, id, at)
            end,
        }
        -- A profession opens where the character is, not on what it is long past.
        first = first or rank and (entry.recipe.rank or 0) >= rank and id
    end
    if missing and not initial and rows[1] and self.opened ~= key then
        self.opened = key
        self.list:point(first or rows[#rows].key)
    elseif not missing then
        self.opened = nil
    end
    local message = initial and L.recipeCatalogReading
        or self.query ~= "" and L.recipeSearchEmpty
        or status and L[status]
    self.list:set(names, key, rows, not rows[1] and message or nil)
    self.unread = missing and status == "recipeLearnedUnknown" and self.skill or nil
    local told = self.status and L[self.status] or rows[1] and missing and status and L[status] or ""
    Theme.setText(self.note, told)
end

--- What «Altro» offers: a search, another length for the request, the listing to take
--- back and the window of the profession to read once.
function View:more()
    local more = {}
    local shown = self.list.shown
    local function chosen()
        return self.list.shown and self.list.shown.entry
    end
    if shown and shown.current then
        more[1] = {
            L.recipeCancel,
            self:action("cancel", function()
                local entry = self.list.shown
                if entry and entry.current then
                    self:statusOf(self.recipes:cancel(entry.current))
                end
            end),
            own = true,
        }
    elseif shown and shown.primary and shown.primary[1] == L.recipeCreateWish then
        for _, days in ipairs({ 30, 0 }) do
            more[#more + 1] = {
                words.wishFor:format(days == 0 and words.forever or L.recipeDays:format(days)),
                self:action("wish" .. days, function()
                    local entry = chosen()
                    if entry then
                        self:statusOf(self.recipes:publish("W", entry.recipe.item, days))
                    end
                end),
                own = true,
            }
        end
    end
    more[#more + 1] = {
        words.search,
        self:action("search", function()
            addon.GamepadPage.write(self.search)
        end),
    }
    if self.query ~= "" then
        more[#more + 1] = {
            words.clear,
            self:action("clear", function()
                self.search:SetText("")
            end),
        }
    end
    if self.unread then
        more[#more + 1] = {
            L.recipeOpenProfession:format(display(addon.GameNames.profession(self.unread.name))),
            self:action("open", function()
                self:openProfession()
            end),
        }
    end
    return more
end
