local _, addon = ...
local L, Theme, display = addon.L, addon.Theme, addon.Widgets.display
local View, Parts = addon.PadCrafting, addon.PadParts
local Order, Audit, Names = addon.Order, addon.OrderAudit, addon.GameNames
local words = L.padCrafting

-- Artigianato with the joystick, what opens from its two lists: the page of an order
-- and that of a recipe, with what there is to know on the left and the answers on
-- the right (PadCard.lua), and the profile of the artisan, which is a form
-- (PadForm.lua). What can be done, and when, is as with the mouse.

local function card(self, pane)
    return addon.PadCard.new(self.core, pane, self.parent, self.heading)
end

-- The same table for the same profession, so that its picture is drawn once.
local function subject(self, profession)
    local key = profession or 0
    self.subjects = self.subjects or {}
    self.subjects[key] = self.subjects[key]
        or {
            file = profession and addon.Art.professionPicture(profession)
                or addon.Art.picture("BannerCrafting"),
        }
    return self.subjects[key]
end

-- The page of an order ------------------------------------------------------------------

-- What is asked only from «Altro»: it takes something back.
local takesBack = { cancel = true, release = true, moderate = true }
local extensions = { 3, 4, 6 } -- of L.craftDurations

function View:buildDetail(pane)
    self.orderCard = card(self, pane)
    -- How many the step is about: chosen with two buttons, never written.
    self.quantity = {
        GetText = function()
            return tostring(self.amount or "")
        end,
    }
    self.reference = { ClearFocus = function() end }
    self.moreButtons, self.moreActions = {}, {}
end

function View.layoutDetail() end

-- The next step, or the action chosen among the others, with its amount.
local function stepOf(self, order)
    local step = self.chosenAction
        and not self.service:pendingFor(order)
        and self:countedStep(order, self.chosenAction)
    if not step then
        self.chosenAction, step = nil, self:nextStep(order)
    end
    if step and step.quantity then
        local about = table.concat({ order.id, step.action, step.material or 0, step.quantity }, "/")
        if self.quantityFor ~= about then
            self.quantityFor, self.amount = about, step.quantity
        end
    end
    return step
end

-- Another material the same step can be about, or nil.
local function another(self, order, step)
    local selected, many = self.selectedMaterial, #order.materials
    local found
    for away = 1, step.material and many - 1 or 0 do
        local index = (step.material + away - 1) % many + 1
        self.selectedMaterial = index
        local other = self:countedStep(order, step.action)
        if not found and other and other.material == index then
            found = index
        end
    end
    self.selectedMaterial = selected
    return found
end

local function stepActions(self, order, step, put)
    put({ title = L.craftNextStep })
    put({ text = step and step.text or words.nothing })
    if not step then
        return
    end
    if (step.quantity or 1) > 1 then
        local function turn(by)
            return function()
                self.amount = math.max(1, math.min(step.quantity, self.amount + by))
                self:refresh()
            end
        end
        put({ text = words.amount:format(self.amount, step.quantity) })
        put({ words.less, turn(-1), share = 0.5 })
        put({ words.more, turn(1), share = 0.5 })
    end
    local other = another(self, order, step)
    if other then
        put({
            words.another,
            function()
                self.selectedMaterial = other
                self:refresh()
            end,
        })
    end
    put({
        step.caption,
        function()
            -- The step that follows comes on the same button: a second press by
            -- mistake is not for it.
            local now = self.core.platform:time() or 0
            if now >= (self.settled or 0) then
                self.settled = now + 1
                self:runStep(order, step)
            end
        end,
        gold = true,
    })
end

local function otherActions(self, order, step, put)
    local own = self.core.character
    local actions, extend, method = self:otherActions(order, step and step.action)
    local later = {}
    for _, action in ipairs(actions) do
        local function run()
            if action == "mail" then
                self:setStatus(self.service:draftMail(order))
                self:refresh()
            elseif self.countedActions[action] then
                self:choose(action)
            elseif takesBack[action] then
                self.board:askBefore(order, action)
            else
                self:run(action)
            end
        end
        local entry = { action == "mail" and L.craftDraftMail or self:actionName(order, action), run }
        if takesBack[action] then
            later[#later + 1] = entry
        else
            put(entry)
        end
    end
    local other = order.owner == own and order.assignee or order.owner
    if other and other ~= own and self.core.platform.api.ChatFrameUtil then
        put({
            L.craftWriteTo:format(display(self:name(other))),
            function()
                self:contactParty(order)
            end,
        })
    end
    for _, duration in ipairs(extend and extensions or {}) do
        later[#later + 1] = {
            words.extend:format(L.craftDurations[duration]),
            function()
                self:run("extend", duration)
            end,
        }
    end
    for index = 0, method and 2 or -1 do
        if order.method ~= index then
            later[#later + 1] = {
                words.method:format(L.craftMethods[index]),
                function()
                    self:run("method", index)
                end,
            }
        end
    end
    return later
end

local function materialRows(self, order)
    local rows = {}
    for index, material in ipairs(order.materials) do
        local source = material.promised > 0 and L.craftMaterialsFrom:format(display(self:name(order.owner)))
            or L.craftMaterialsArtisan
        local held = Order.held(material)
        rows[index] = {
            tonumber(material.item),
            display(self:itemName(material.item)),
            words.arrived:format(held, material.needed) .. " · " .. source,
            held >= material.needed and Theme.colors.mint or nil,
        }
    end
    return rows
end

function View:refreshDetail()
    local order = self:selectedOrder()
    if not order or not self.core.roster.members[order.owner] then
        self:show("board")
        return
    end
    local now = self.core.platform:serverTime()
    self.board.now = now
    local step = stepOf(self, order)
    local actions = {}
    local function put(action)
        actions[#actions + 1] = action
    end
    stepActions(self, order, step, put)
    self.moreActions = otherActions(self, order, step, put)
    local events, missing = self:eventsOf(order)
    if
        not self.core.rosterStaleAt
        and order.owner ~= self.core.character
        and missing == "craftAuditRetry"
    then
        table.insert(self.moreActions, 1, {
            L.craftAuditRefresh,
            function()
                self:setStatus(Audit.request(self.service, order))
                self:refresh()
            end,
        })
    end
    local history = {}
    for index, event in ipairs(events) do
        history[index] = { "check", event.title, event.when }
    end
    local parts = {}
    if order.materials[1] then
        parts[1] = { L.craftCreateMaterials, materialRows(self, order), 2 }
    end
    parts[#parts + 1] = { L.craftHistoryTitle, history }
    local facts = self:factsOf(order)
    table.insert(facts, 1, { words.state, self.board:stateOf(order) })
    if Order.open(order, now) then
        table.insert(facts, 2, { L.craftCreateDuration, self:remaining(Order.workUntil(order) - now) })
    end
    local said = self.status:GetText()
    local note = self:noteOf(order, now)
    self.orderCard:draw({
        title = self.board:titleOf(order),
        text = order.target and L.craftPersonal or L.craftPublic,
        subject = subject(self, order.profession),
        note = said and said ~= "" and said or note,
        facts = facts,
        parts = parts,
        actions = actions,
    })
end

-- The page of a recipe --------------------------------------------------------------------

function View:buildRecipe(pane)
    self.recipeCard = card(self, pane)
    self.recipeCompare = Parts.hidden(pane, function()
        self.openUpgrade(self.selectedRecipe)
    end)
end

local function outputOf(self, row)
    local output = row.output
    if row.service then
        return L.craftServiceMethod
    elseif not (row.item and output) then
        return L.craftResultUnseen
    end
    local count = output.minimum == output.maximum and output.minimum
        or ("%d–%d"):format(output.minimum, output.maximum)
    return ("%s × %s"):format(display(self:itemName(row.item)), count)
end

function View:refreshRecipe()
    local row, now = self.selectedRecipe, self.core.platform:serverTime()
    local output = row.output or {}
    local facts = {
        { words.result, outputOf(self, row) },
        { L.craftColumnMakers, row.makers and self.catalog:makerNames(row) or display(row.member) },
        { words.profession, display(Names.profession(row.professionName)) },
    }
    if row.observedAt then
        facts[#facts + 1] = { words.read, addon.CalendarWords.shortMoment(row.observedAt, now) }
    end
    local needs, rows = {}, {}
    for index, requirement in ipairs(output.requirements or {}) do
        needs[index] = display(requirement.name)
    end
    if needs[1] then
        facts[#facts + 1] = { words.needs, table.concat(needs, ", ") }
    end
    for index, ingredient in ipairs(output.materials or {}) do
        local names, piece = {}, nil
        for place, option in ipairs(ingredient.options) do
            piece = piece or not option.currency and option.id or nil
            names[place] = option.currency and L.craftRecipeCurrency:format(option.id)
                or display(self:itemName(option.id))
        end
        rows[index] = {
            piece or "crafting",
            L.craftRecipeReagent:format(ingredient.quantity, table.concat(names, " / ")),
        }
    end
    local own = row.guid == self.core.character
    local function order(personal)
        return function()
            self:order(row, personal)
        end
    end
    local open = (row.item ~= nil or row.service == true) and self.service:hasSupplier(row)
    local direct = not own and self.service:eligible(row.guid, row)
    self.recipeCard:draw({
        title = display(Names.recipe(row.name)),
        text = addon.CraftingCatalogView.kindLine(self.core, row),
        subject = subject(self, row.profession),
        note = row.service and L.craftRecipeService or nil,
        facts = facts,
        parts = rows[1] and { { L.craftRecipeMaterials, rows, 2 } } or nil,
        actions = {
            { title = L.craftNew },
            { text = words.ask },
            { L.helpOrder, order(), gold = true, off = not open and L.why.noArtisan or nil },
            {
                L.craftPersonalWith,
                order(true),
                off = not direct and (own and L.why.ownRecipe or L.why.noOrders) or nil,
            },
        },
    })
end

-- The profile of the artisan -------------------------------------------------------------

function View:buildRegistration(pane)
    self.profileForm = addon.PadForm.new(self.core, pane, self.parent, self.heading)
end

local function skillRow(self, skill, profile)
    local active = self.service:registered(self.core.character, skill.id)
    local takes, known = self.orderedSkills[skill.id], self.recipesOf(profile, skill.id)
    local recipes = self.countOf(known)
    return {
        key = skill.id,
        name = display(Names.profession(skill.name)),
        value = active,
        set = function(on)
            self:setStatus(self.service:setRegistration(skill.id, on))
            self:refresh()
        end,
        about = not takes and L.craftNoOrders
            or not known and L.craftRecipesUnread
            or L.craftRecipes[recipes == 1 and 1 or 2]:format(recipes),
    }
end

function View:refreshRegistration()
    local core = self.core
    local skills, profile = self.skillsOf(core)
    local member = core.roster.members[core.character]
    local name = addon.Widgets.memberName(member)
    local able, active = false, false
    local rows, reads = {}, {}
    for _, skill in ipairs(skills) do
        able = able or self.orderedSkills[skill.id] == true
        local registered = self.service:registered(core.character, skill.id)
        active = active or registered
        if self.orderedSkills[skill.id] or registered then
            rows[#rows + 1] = skillRow(self, skill, profile)
        end
        if self.orderedSkills[skill.id] then
            reads[#reads + 1] = {
                key = "read:" .. skill.id,
                name = display(Names.profession(skill.name)),
                value = L.craftReadRecipes,
                about = L.craftRecipesUnread,
                press = function()
                    core.recipes:openProfession(skill.id)
                end,
            }
        end
    end
    if rows[1] then
        table.insert(rows, 1, { title = L.craftSkills })
    end
    table.insert(rows, 1, {
        key = "accept",
        name = L.craftAccept,
        value = active,
        set = function(on)
            self:acceptOrders(on)
        end,
        about = active and L.craftAcceptOn or able and L.craftAcceptOff or L.craftAcceptNone,
        off = not (able or active) and L.craftAcceptNone or nil,
    })
    if reads[1] then
        rows[#rows + 1] = { title = words.recipes }
        for _, row in ipairs(reads) do
            rows[#rows + 1] = row
        end
    end
    local asked = {}
    for index, entry in ipairs(self:mostAsked(profile)) do
        if index <= 3 then
            asked[index] = {
                entry.order.item ~= 0 and tonumber(entry.order.item) or "crafting",
                display(self:orderTitle(entry.order)),
                L.craftOrders[entry.count == 1 and 1 or 2]:format(entry.count),
            }
        end
    end
    self.profileForm:draw({
        title = L.craftOwnProfile,
        text = member and member.level and L.craftProfileWho:format(name, member.level) or name,
        subject = subject(self),
        rows = rows,
        summary = {
            title = L.craftAsked,
            text = not asked[1] and L.craftAskedNone or nil,
            parts = asked[1] and { { nil, asked } } or nil,
        },
    })
end

-- «Altro» ------------------------------------------------------------------------------------

View.screenMore = {
    detail = function(self)
        local more = {}
        for index, action in ipairs(self.moreActions) do
            self.moreButtons[index] = self.moreButtons[index]
                or Parts.hidden(self.groups.detail, function()
                    self.moreActions[index][2]()
                end)
            more[index] = { action[1], self.moreButtons[index] }
        end
        return more
    end,
    recipe = function(self)
        return self.selectedRecipe.item and { { L.upgradeCompare, self.recipeCompare } } or {}
    end,
    registration = function()
        return {}
    end,
}
