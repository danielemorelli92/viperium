local _, addon = ...
-- How the pages are reached: from the menu, from the links of other pages,
-- from the cards of Home, from a notice and from the small windows outside.
local UI = addon.UI

--- The invite of a channel, ready to copy.
function UI:openLink(channel)
    local discord = self.core.discord
    self.linkWindow = self.linkWindow
        or addon.LinkWindow.new(self.frame, function(...)
            local status = discord:setLink(...)
            self:refresh()
            return status
        end)
    self.linkWindow:open(channel, discord:link(channel), self.managesLinks)
end

--- Opens a page from a control that lives outside the main window, which may
--- be closed or never opened in this session.
function UI:openFromOutside(page, target)
    self:navigate(page, nil, target)
    if not self:onScreen() then
        self:show()
    end
end

-- What happens to a page before a link opens it: the target can decide what it
-- draws first, and without one it goes back to its beginning.
local prepare = {}

function prepare.activities(ui)
    local view = ui:viewOf("activities")
    if view then
        view.exactRecommendation = nil
    end
end

-- A link to a quest opens Esperienza also at the level cap.
function prepare.rewardExperience(ui, target)
    local view = ui:viewOf("rewardExperience")
    if view then
        view.exactRecommendation = nil
    end
    if type(target) == "table" and target.kind == "quest" and ui.core:ready() then
        view = ui:readyView("rewardExperience")
        if view then
            view.questLink = true
        end
    elseif view then
        view.questLink = nil
    end
end

function prepare.rewardAccess(ui, target)
    if type(target) == "string" and ui.core:ready() then
        local view = ui:readyView("rewardAccess")
        if view and view.target ~= target then
            view.target, view.fresh = target, nil
        end
    end
end

function prepare.upgrades(ui, target, card)
    if not target and ui.upgrades then
        ui.upgrades:toStart(card)
    end
end

-- Without a dungeon the page is the list of them.
function prepare.dungeonLoot(ui, target)
    if ui.dungeonLoot and not target and not ui.dungeonLoot.picking then
        ui.dungeonLoot:openList()
    end
end

-- The menu and any link lead to the orders, not to the tab last open.
function prepare.crafting(ui)
    local view = ui:viewOf("crafting")
    if view and view:shellTab() then
        view:leaveTab()
    end
end

function prepare.groups(ui)
    local view = ui:viewOf("groups")
    if view and view:shellTab() then
        view:open()
    end
end

-- What the page of a link does with its target, once it is on screen.
local arrive = {}

function arrive.members(view, target)
    view:openMember(target)
end

function arrive.activities(view, target)
    view:showRecommendation(target)
end
arrive.rewardExperience = arrive.activities

function arrive.rewardRecipeMaterials(view, target)
    view:showSkill(target.id, target.specialization)
end

function arrive.dungeonLoot(view, target)
    view:open(target.key, target.group, target.item, target.chapter)
end
arrive.dungeonGuide = arrive.dungeonLoot

function arrive.dungeonQuests(view, target)
    view:open(target.key, target.quest)
end

-- A quest of the class, or a chapter of the guide by its name.
function arrive.classGuide(view, target)
    if type(target) == "string" then
        view:open(target)
    else
        view:openQuest(target)
    end
end

function arrive.worldEvents(view, target)
    view:open(target)
end

-- An event, or the soft reserves of a raid: { reserves = key }.
function arrive.calendar(view, target)
    if type(target) == "table" then
        view:openReserves(target.reserves)
    else
        view:openEvent(target)
    end
end

function arrive.competitions(view, target)
    view:open(target)
end

function arrive.upgrades(view, target)
    if target.guide then
        view:openGuide(target.guide)
    elseif target.slot then
        view:openSlot(target.slot, target)
    else
        local result = target.result
        view:compare(result and result.item.link or target.id, nil, nil, target.source, nil, result)
    end
end

-- The same for a link that may name only a card of Home, without a target.
local arriveByCard = {}

function arriveByCard.collection(view, target)
    view:showRecommendation(target)
end

function arriveByCard.reputations(view, target)
    if type(target) == "table" then
        view:selectReward(target.faction, target.reward)
    else
        view:select(target)
    end
end

function arriveByCard.goals(view, target)
    view:choose(target)
end

function arriveByCard.bisRoad(view, target)
    view:choose(target)
end

function arriveByCard.groups(view, target, card)
    if target then
        view:select(target)
    elseif card == "matches" then
        view:openShellTab("help")
    else
        view.kind = card == "help" and "help" or nil
        view:open()
    end
end

function arriveByCard.crafting(view, target, card)
    view.filter = card == "personal" and "mine" or "forMe"
    view:show("board")
    -- An order chosen on Home opens on its detail.
    if type(target) == "table" and target.owner and target.id then
        view:previewOrder(target)
    end
end

-- A page opened from the menu that has something to begin again.
local begin = {}

function begin.goals(view)
    view:choose(nil)
end

function begin.bisRoad(view)
    view:choose("todo")
end

function begin.search(view)
    view:start()
end

-- A recommendation chosen by its snapshot opens on its page, expeditions in
-- Dungeon & Raid, quests and zones in Esperienza; false when it is gone.
local function selectRecommendation(ui, page, target)
    local core = ui.core
    if not core:ready() or not core.activities:currentRecommendation(target.snapshot, target.source) then
        return false
    end
    local view = ui:pageView(page)
    return view and view:selectExactRecommendation(target.source)
end

--- Opens a page. `card` is the card of Home that leads there, `target` what
--- the page has to show.
function UI:navigate(page, card, target)
    if not addon.pageAvailable(page) then
        return
    end
    self.waitingPage = nil
    if card or target then
        self:leavePreloadScreen()
    end
    if page == "rewardEquipment" then
        page, card, target = "upgrades", "personal", nil
    end
    if self.stage and page == "dungeonLoot" and target then
        -- With the joystick the loot is a chapter: of its boss, or of the dungeon
        -- for what a chest holds.
        local group = target.group
        page = group and group.index and "dungeonGuide" or "activities"
        target = { key = target.key, dungeonKey = target.key, group = group, chapter = "loot" }
    end
    if card == "exactRecommendation" then
        if not selectRecommendation(self, page, target) then
            return
        end
        target = nil
    elseif prepare[page] then
        prepare[page](self, target, card)
    end
    if self.stage then
        -- A map over the whole page would hide the one chosen in the wheel or in a notice.
        addon.PadMap.close()
    end
    local from = self:leaving()
    self.page = page
    if (card or target) and not self:onScreen() then
        -- A hidden window draws nothing: a link from outside it needs the
        -- page made now.
        self:show()
        if not self:onScreen() then
            return
        end
    else
        self:refresh()
    end
    if self.page ~= page then
        return
    end
    if page == "groups" then
        self.core.groups:touch()
    end
    local view, act = self:viewOf(page), begin[page]
    if card or target then
        act = arriveByCard[page] or target and arrive[page]
    end
    if view and act then
        act(view, target, card)
    end
    self:walked(from)
end

--- Back to a page as it was left, without a target.
function UI:returnTo(page)
    self.waitingPage, self.page = nil, page
    self:refresh()
    local view = self:viewOf(page)
    if view and view.returned then
        view:returned()
    end
end

--- Opens a page from the menu's name of it and gives its view, or nil when
--- another one stays on screen.
function UI:goTo(page)
    self:navigate(page)
    return self.page == page and self:viewOf(page) or nil
end

--- Opens Cerca with the words written in chat, or empty. While the addon is
--- still loading, the page takes them when it is made.
function UI:openSearch(text)
    self.typedSearch = text
    self:leavePreloadScreen()
    if not self:onScreen() then
        self:show()
    end
    self:navigate("search")
end

function UI:openMember(guid)
    local members = self:goTo("members")
    if members then
        members:openMember(guid)
    end
end

--- The form of a new order, for something the guild makes.
function UI:openOrderForm(row)
    local crafting = self:goTo("crafting")
    if crafting then
        crafting:openForm(row, true)
    end
end

--- A recipe the guild knows: its page among what can be ordered, or the
--- member who knows it when nobody took orders for it.
function UI:openRecipe(recipe, member)
    if recipe.artisan and (recipe.item or recipe.service) and addon.pageAvailable("crafting") then
        self:openTab("crafting#catalog")
        if self.page == "crafting" then
            self:viewOf("crafting"):selectListing({
                guid = recipe.artisan.guid,
                member = recipe.artisan.target,
                profession = recipe.profession,
                professionName = recipe.professionName,
                recipe = recipe.spell,
                item = recipe.item,
                output = recipe.output,
                name = recipe.original,
                registered = true,
                service = recipe.service,
                count = 1,
            })
        end
    elseif recipe.members[1] then
        member(recipe.members[1].guid)
    else
        self:navigate("rewardRecipeMaterials", nil, { id = recipe.profession })
    end
end

-- What a page shows for the notice that opened it.
local shown = {}

function shown.calendar(ui, notice)
    if notice.key == "noticeReserves" then
        ui:viewOf("calendar"):openReserves(notice.entity)
    else
        ui:viewOf("calendar"):openEvent(notice.entity)
    end
end

function shown.goals(ui, notice)
    ui:viewOf("goals"):choose(notice.entity)
end

function shown.crafting(ui, notice)
    local owner, id = notice.entity:match("^([^/]+)/([^/]+)$")
    local row = owner and ui.core.crafting:get(owner, id)
    if row then
        ui:viewOf("crafting"):selectOrder(row)
    end
end

function shown.groups(ui, notice)
    ui:viewOf("groups"):select(notice.entity)
end

function shown.recipeExchange(ui, notice)
    if notice.key ~= "noticeRecipeWanted" then
        return
    end
    local at = ui.core.platform:serverTime()
    local row, owner, copy = addon.RecipeDemand.wish(ui.core.recipes, notice.entity, at)
    if row then
        ui:viewOf("recipeExchange"):open(copy.item, owner, row)
    end
end

function shown.competitions(ui, notice)
    if notice.key == "noticeCompetitionResult" then
        ui:viewOf("competitions"):openResult(notice.entity)
    else
        ui:viewOf("competitions"):open(notice.entity)
    end
end

function shown.tournaments(ui, notice)
    local record = ui.core.competitions.tournaments:get(notice.entity)
    if record then
        ui:viewOf("tournaments"):select(record)
    end
end

-- The chapter of the specializations of a profession.
function shown.rewardRecipeMaterials(ui, notice)
    ui:navigate("rewardRecipeMaterials", nil, { id = tonumber(notice.entity), specialization = true })
end

function shown.announcements(ui, notice)
    local at = ui.core.platform:serverTime()
    local row = at and ui.core.announcements:get(notice.entity, at)
    if row then
        ui:viewOf("announcements"):select(row)
    end
end

-- The comparison of the recipe's product when it is still the one of the
-- notice, else the list of what the guild offers.
local function openRecipeUpgrade(ui, notice)
    local input = notice.entity
    local id, variant = addon.Order.item(input)
    local service = ui.core.upgrades
    if id and variant and ui.core:verified() and addon.Notifications.visible(ui.core, notice) then
        local result = service:compare(input)
        local link = result and result.item and result.item.link
        local observedID, observedVariant = addon.Order.item(link)
        if
            observedID == id
            and observedVariant
            and observedVariant == variant
            and service:currentPersonalResult(result)
        then
            ui.upgrades:compare(link, nil, nil, nil, nil, result)
            return
        end
    end
    ui.upgrades:load("offers")
end

function UI:openNotice(notice)
    self:leavePreloadScreen()
    local page = addon.Notifications.page(notice.key, notice.page)
    if not page or not addon.pageAvailable(page) or not self:hasPage(page) then
        return
    end
    self:navigate(page)
    if self.page ~= page then
        return
    end
    if notice.key == "noticeCraftOpportunity" and page == "upgrades" and self.upgrades then
        self.upgrades:load("crafts")
    elseif notice.key == "noticeRecipeUpgrade" and page == "upgrades" and self.upgrades then
        openRecipeUpgrade(self, notice)
    elseif notice.entity and shown[page] then
        shown[page](self, notice)
    end
end

function UI:openComparison(guid)
    self:leavePreloadScreen()
    if not addon.pageAvailable("upgrades") then
        return
    end
    local from = self:leaving()
    self.page = "upgrades"
    self:refresh()
    if self.page == "upgrades" then
        self:walked(from)
        local member = guid and self.core.roster and self.core.roster.members[guid]
        local recipient = member and guid ~= self.core.character and { guid = guid, member = member.target }
            or nil
        self.upgrades:compare("", nil, recipient)
    end
end

function UI:openUpgrade(row)
    self:leavePreloadScreen()
    if not addon.pageAvailable("upgrades") then
        return
    end
    local from = self:leaving()
    self.page = "upgrades"
    self:refresh()
    if self.page == "upgrades" then
        self:walked(from)
        self.upgrades:compare(tostring(row.item), row)
    end
end

-- Progressione › Esperienza: "Cerca aiuto in gilda" opens the help request
-- of Dungeon & Raid › Gruppi with the journal quest already chosen.
function UI:openGroupHelp(quest)
    self:leavePreloadScreen()
    if not quest or not addon.Profile.id(quest.id) or not addon.pageAvailable("groups") then
        return
    end
    local groups = self:goTo("groups")
    if not groups then
        return
    end
    groups:begin("help")
    local input = groups.input
    if groups.screen == "form" and input and input.kind == "help" then
        input.quests, input.questNames = { quest.id }, { [quest.id] = quest.name }
        groups:refresh()
    end
end

-- The dungeon of the group finder for one of ours, at the level of the player.
local function activityOf(ui, key)
    local groups, platform = ui.core.groups, ui.core.platform
    local rows = key and addon.SignalReader.dungeons(platform, groups and groups:level(), true)
    return rows and select(2, addon.DungeonCatalogue.forActivities(platform, rows))[key]
end

--- Whether the form of a group search can open on { dungeon, quest }.
function UI:canSearchGroup(search)
    if not addon.pageAvailable("groups") then
        return false
    elseif search.dungeon then
        return activityOf(self, search.dungeon) ~= nil
    end
    return search.quest ~= nil
end

--- The form of a group search with the dungeon and the quest already chosen: nothing is
--- sent until the player publishes it.
function UI:openGroupSearch(search)
    local activity = activityOf(self, search.dungeon)
    if not activity then
        if not search.dungeon then
            self:openGroupHelp(search.quest)
        end
        return
    end
    self:leavePreloadScreen()
    local groups = self:goTo("groups")
    if not groups then
        return
    end
    groups:begin("dungeon", activity)
    local input, quest = groups.input, search.quest
    if groups.screen == "form" and input and input.activity == activity.id and quest then
        if not input.questNames[quest.id] and #input.quests < addon.SignalModel.maxSelected then
            input.quests[#input.quests + 1], input.questNames[quest.id] = quest.id, quest.name
            groups:refresh()
        end
    end
end
