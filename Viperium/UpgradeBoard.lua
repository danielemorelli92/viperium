local _, addon = ...
-- Equipaggiamento: the first look, the worn pieces with their best choices, and
-- the way to the guide of a piece and to the longer lists.
local L = addon.L
local View = addon.UpgradeView
local ui = View.ui
local flatten, personalRowCurrent = ui.flatten, ui.personalRowCurrent

--- The first look at the page: the worn pieces and their best choices.
function View:showBoard()
    self.listOpen, self.guideID = nil, nil
    self:load("personal")
    self:changed()
end

--- The menu and any link lead to the worn pieces, not to the list or to the
--- guide last open.
function View:toStart(card)
    local away = self.screen ~= "personal" or self.guideID ~= nil or self.board and self.listOpen
    self.listOpen, self.guideID = nil, nil
    if away or card then
        self:load("personal", true)
    end
end

--- The worn pieces open on a slot, with one of its choices when it is there.
function View:openSlot(slot, piece)
    self:showBoard()
    if self.board then
        self.board:select(slot, piece)
    end
end

--- The longer lists: every upgrade, the offers of the guild, the artisans.
function View:showLists()
    self.listOpen, self.guideID = true, nil
    self:load("personal")
    self:changed()
end

-- Tells the shell that the path of the page may be another one.
function View:changed()
    if self.onTab then
        self.onTab()
    end
end

function View:onBoard()
    return self.board ~= nil and self.screen == "personal" and not self.listOpen
end

--- The step guide of an item, from the board or from a followed guide.
function View:openGuide(id, choice)
    self.listOpen = nil
    if self.screen ~= "personal" then
        self:load("personal", true)
    end
    self.guideID, self.guideChoice = id, choice
    self:refresh()
    self:changed()
end

--- The path of the bar: nothing on the first look, else the way back to it.
function View:shellPath()
    local text, crafts
    if self.guideID and self:onBoard() then
        text = self.guide:title()
    elseif self.board and (self.screen ~= "personal" or self.listOpen) then
        text = self.screen == "gear" and L.upgradeChipGuild
            or self.screen == "offers" and L.upgradeChipArtisans
            or self.screen == "personal" and L.upgradeChipMine
            or self.screen == "compare" and L.upgradeComparePath
            or L.upgradeRecipientsPath
        -- Who could use a craft was opened from the list of the crafts.
        if self.screen == "recipients" then
            crafts = {
                text = text,
                open = function()
                    self:load("crafts")
                    self:changed()
                end,
            }
            text = self:recipientName()
        end
    end
    return text
        and {
            {
                text = L.navigationNames.equipment,
                open = function()
                    self:showBoard()
                end,
            },
            crafts or { text = text },
            crafts and { text = text } or nil,
        }
end

-- The craft whose recipients are listed.
function View:recipientName()
    local link = self.recipientItem and self.recipientItem.link
    local name = link and addon.DeliveryReader.itemInfo(self.core.platform, link)
    return addon.Widgets.display(addon.GameNames.item(name) or L.pickerUnknownItem)
end

-- The entry of a choice while it may be acted on: the source of the last list,
-- with nothing changed since.
local function choiceSource(choice)
    for _, option in ipairs(choice.entry.sourceChoices or {}) do
        local action = option.action
        if action.offer or action.gearListing then
            return option
        end
    end
    local way = choice.ways[1]
    return way and way.who and way.choice or nil
end

function View:actOnChoice(choice, option)
    self:dispatchPersonalSource(
        choice.entry,
        option,
        self.personalProjection,
        self.pilotKind,
        self.pilotProjection
    )
end

-- The board and the step guide with what their buttons do.
function View:addBoard()
    local core, go = self.core, self.go
    self.board = addon.EquipmentBoard.new(core, self.pane, {
        guide = function(choice)
            self:openGuide(choice.id, choice)
        end,
        dungeon = go.dungeon,
        lists = function()
            self:showLists()
        end,
        wear = core.platform:canWear()
                and function(choice, again)
                    -- That very piece, with its enchant; any of its kind when that did
                    -- nothing.
                    return core.platform:wear(not again and choice.link or choice.id, choice.slot)
                end
            or nil,
        current = function(choice)
            return personalRowCurrent(self, choice.entry)
        end,
        action = function(choice)
            if choice.owned then
                return nil
            end
            local option = choiceSource(choice)
            if option and choice.effort == "guild" then
                return option.action.gearListing and L.itemStepWriteAction or L.itemStepOrderAction,
                    function()
                        self:actOnChoice(choice, option)
                    end
            end
            local way = choice.ways[1]
            local data = way and type(way.data) == "table" and way.data or {}
            if data.dungeon and go.can("group", data.dungeon) then
                return L.equipmentCompanions,
                    function()
                        go.group(data.dungeon)
                    end
            end
            -- The merchant is of no use before the rank: first how to raise it.
            local raise = way and way.kind == "reputation" and data.state ~= "ready"
            if raise and go.can("reputation", data.number) then
                return L.itemStepReputation,
                    function()
                        go.reputation(data.number)
                    end
            end
            local how = way and not way.who and addon.ItemSources.describe(core, choice.id, data)
            if how and how.place then
                return L.howToMap,
                    function()
                        addon.ItemSources.show(
                            core,
                            how,
                            nil,
                            addon.NameCatalog.itemName(core.platform, choice.id)
                        )
                    end
            end
        end,
    })
    self.guide = addon.ItemGuideView.new(
        core,
        self.pane,
        setmetatable({
            choice = function(option, _, choice)
                self:actOnChoice(choice, option)
            end,
        }, { __index = go })
    )
end

-- The worn pieces by slot, from the last reading of the character.
function View:wornPieces()
    local profile = self.core.profiles and self.core.profiles:localProfile(self.core.character)
    local worn = {}
    for slot, row in pairs(profile and profile.equipment or {}) do
        if type(row) == "table" and addon.Profile.id(row.id) then
            worn[slot] = { id = row.id, link = type(row.link) == "string" and row.link or nil }
        end
    end
    return worn
end

-- The pieces of the bags to put on now (OwnedGear.toWear), the same table while
-- they stay the same. What was just put on is being read, first on the
-- character and then in the bags: until then the former ones stay.
function View:readyPieces()
    local core, selection, kept = self.core, self.manualSelection, self.ready
    local key = selection and selection.key or ""
    local reading = core.profiles.equipmentComparisonPending or core.private and core.private.due.bags
    if not kept or kept.key ~= key or kept.owner ~= core.character or not reading then
        local rows, set = addon.OwnedGear.toWear(core, selection)
        if not kept or kept.set ~= set or kept.key ~= key or kept.owner ~= core.character then
            kept = { rows = rows, set = set, key = key, owner = core.character }
            self.ready = kept
        end
    end
    return kept.rows
end

-- The board as a list with a heading for each slot, to be kept.
local function boardPages(model)
    local page = {}
    for _, row in ipairs(model.slots) do
        if row.choices[1] then
            page[#page + 1] = { section = L.equipmentSlots[row.slot] or L.upgradeBagSlot }
            for _, choice in ipairs(row.choices) do
                page[#page + 1] = choice.entry
            end
        end
    end
    return { page }
end

--- The pieces of the pre-raid list for the build the page compares with.
function View:preRaidPieces()
    return addon.PreRaid.mine(self.core, self.manualSelection)
end

-- What is compared for one of these slots answers for both.
local pairedSlots = {
    Finger0Slot = "Finger1Slot",
    Finger1Slot = "Finger0Slot",
    Trinket0Slot = "Trinket1Slot",
    Trinket1Slot = "Trinket0Slot",
    SecondaryHandSlot = "MainHandSlot",
}

-- A slot for which no piece was compared (a low level, a build the client does
-- not tell yet) says nothing of the worn one: EquipmentChoices does not call it
-- good.
local function nothingCompared(states)
    local silent = {}
    for _, slot in ipairs(addon.EquipmentChoices.slots) do
        silent[slot] = not states[slot] and not (pairedSlots[slot] and states[pairedSlots[slot]])
    end
    for slot, value in pairs(silent) do
        states[slot] = value and addon.EquipmentChoices.nothingCompared or states[slot]
    end
end

-- The board in place of the list. The rows on it are the visible ones for
-- everything that acts on a row.
function View:refreshBoard()
    local buildPending = self.core.profiles.buildTransition
    local pages = self.snapshotPages or self:personalPilotPages(self.personalProjection)
    local rows, states = flatten(pages or {}), {}
    local pilot = self.personalProjection and self.personalProjection.pilot
    for slot, group in pairs(not self.snapshotPages and type(pilot) == "table" and pilot or {}) do
        local state = type(group) == "table" and group.state or nil
        -- A piece the client never answered for does not hide the answer of
        -- the others once the reading is over.
        if state == "rewardComparisonIncomplete" and group.settled and (self.pending or 0) == 0 then
            state = "upgradePilotNoGain"
        end
        states[slot] = state
    end
    if not self.snapshotPages then
        nothingCompared(states)
    end
    self.visible, self.groupEntries = {}, {}
    for _, entry in ipairs(rows) do
        if not entry.section then
            self.visible[#self.visible + 1] = entry
        end
    end
    local working = (self.pending or 0) > 0 or buildPending and true or false
    local key, wear = pages, self:readyPieces()
    if
        not self.boardModel
        or self.boardKey ~= key
        or self.boardStates ~= pilot
        or self.boardWorking ~= working
        or self.boardWorn ~= self.core.upgrades.revision
        or self.boardWear ~= wear
    then
        self.boardKey, self.boardStates, self.boardWorking = key, pilot, working
        self.boardWorn, self.boardWear = self.core.upgrades.revision, wear
        local inventory = not self.snapshotPages
            and self.personalProjection
            and self.personalProjection.inventory
        self.boardModel = addon.EquipmentChoices.build(
            self.core,
            rows,
            self:wornPieces(),
            states,
            self:preRaidPieces(),
            inventory and inventory.worth,
            wear
        )
        if not working and not self.snapshotPages and pages then
            self:saveSnapshot(boardPages(self.boardModel), true)
        end
    end
    self.board:draw(self.boardModel, working, self.core.platform:time() or 0)
end

-- The first look, or the step guide open over it.
function View:refreshFirstLook()
    self:hideList()
    if self.itemDetail then
        self.itemDetail:close()
    end
    self.tip:Hide()
    self.vacant:say(nil)
    if self.detailEmpty then
        self.detailEmpty:Hide()
    end
    local guided = self.guideID ~= nil
    self.loading:set(not guided and self.initial or nil)
    self:placeBuildMenu()
    if self.initial then
        self.board.frame:Hide()
    else
        self:refreshBoard()
        self.board.frame:SetShown(not guided)
    end
    self.pilotBuildMenu:SetShown(not guided)
    if guided then
        local choice = self.guideChoice
        if not choice or self.guideModel ~= self.boardModel then
            choice = self:choiceFor(self.guideID, choice and choice.slot) or choice
            self.guideChoice, self.guideModel = choice, self.boardModel
        end
        self.guide:open(self.guideID, choice, self.core.platform:time() or 0)
    else
        self.guide:close()
    end
end

--- The choice of the last list for an item, for `slot` when the item fits
--- more than one; nil when the scan has none.
function View:choiceFor(id, slot)
    local other
    for _, row in ipairs(self.boardModel and self.boardModel.slots or {}) do
        for _, choice in ipairs(row.all) do
            if choice.id == id and choice.result then
                if not slot or choice.slot == slot then
                    return choice
                end
                other = other or choice
            end
        end
    end
    return other
end
