local _, addon = ...
local L, Theme = addon.L, addon.Theme
local colors, texts = Theme.colors, L.dungeonWalk
local Walk = addon.DungeonWalk
-- The window that follows the group in a dungeon. It speaks with drawings and
-- captions of a few words: the way on the map from the room the player is in
-- and, at a boss, where everyone stands with the abilities to answer. The full
-- words are in the guide. It presents DungeonWalk and never acts.
-- Here what it knows, what happens while the group plays and what its buttons do:
-- DungeonWalkHudCard makes the window, DungeonWalkHudPage writes its parts,
-- DungeonWalkHudMap draws the maps and DungeonWalkHudLayout says what it shows now.
local Hud = {}
Hud.__index = Hud
addon.DungeonWalkHud = Hud

-- The space at the sides of the window, and the side of the face of a boss.
Hud.pad, Hud.face = 12, 38

function Hud.new(ui)
    return setmetatable({ ui = ui, core = ui.core, room = "" }, Hud)
end

-- The character's private data; without it the run lasts until the reload.
function Hud:record()
    local private = self.core.private
    local record = private and type(private.record) == "function" and private:record()
    self.loose = self.loose or {}
    return record or self.loose
end

function Hud:saved()
    local record = self:record()
    if type(record.dungeonWalkHud) ~= "table" then
        record.dungeonWalkHud = {}
    end
    return record.dungeonWalkHud
end

function Hud:now()
    return self.core.platform:serverTime() or 0
end

-- The quests of the player that the steps speak of, and whether they have the
-- item that opens a way.
function Hud:readOwn()
    local platform = self.core.platform
    local api, active, sign = platform.api, {}, {}
    local log = api.C_QuestLog
    for _, id in ipairs(log and Walk.questIDs(self.key) or {}) do
        if platform:read(log.IsOnQuest, id) == true then
            active[id] = platform:read(log.ReadyForTurnIn, id) == true and "ready" or "on"
            sign[#sign + 1] = id .. active[id]
        end
    end
    local count, held = api.C_Item and api.C_Item.GetItemCount or api.GetItemCount, {}
    local function read(item)
        local number = count and platform:read(count, item)
        held[item] = type(number) == "number" and number > 0
        sign[#sign + 1] = item .. tostring(held[item])
    end
    for _, route in ipairs(Walk.data(self.key).routes or {}) do
        if route.item then
            read(route.item)
        end
    end
    for _, step in ipairs(Walk.data(self.key).steps) do
        for _, boss in ipairs(step.bosses) do
            if boss.item then
                read(boss.item)
                if held[boss.item] and self.run then
                    Walk.have(self.run, boss, self:now(), self.held ~= nil and self.held[boss.item] == false)
                end
            end
        end
    end
    self.active, self.held = active, held
    return table.concat(sign, " ")
end

--- The journal or the bags changed: shows it again only if it matters here.
function Hud:owned()
    if self.run and not self.dismissed then
        local before = self.own
        self.own = self:readOwn()
        if self.own ~= before then
            self:refresh()
        end
    end
end

function Hud:group(creature)
    for _, group in ipairs(addon.DungeonCatalogue.lootGroups(self.key).groups) do
        if group.id == creature then
            return group
        end
    end
end

-- What happens ---------------------------------------------------------------

--- The group is in a room of a dungeon; the window opens if it has a walk,
--- unless the player turned that off in the options.
function Hud:arrive(key, room)
    if not Walk.data(key) then
        self:leave()
        return
    end
    local entered = self.key ~= key
    if entered then
        self.key, self.fight, self.listing = key, nil, nil
        -- With the option off it waits for the button beside the minimap.
        local settings = self.core.settings
        self.dismissed = settings ~= nil and settings.dungeonWalk == false or nil
        addon.BossPortrait.stock(self.core, key)
    end
    if self.room ~= (room or "") then
        self.floor = nil
        self.view = self.view ~= "map" and self.view or nil
    end
    self.room = room or ""
    self.run = Walk.run(self:record(), key, self:now())
    Walk.reach(self.run, self.room, self:now(), self.active)
    self.own = self:readOwn()
    self.plan = Walk.plan(self.run, self.room, self.active)
    Walk.note(self.run, self.room, self.plan.step and self.plan.step.id)
    if not self.dismissed then
        self:refresh()
    end
end

--- Every half second. Going in or out may be told before the client knows the
--- new place: it is read again. And a place that stays without a name is no
--- passage (Walk.stand).
function Hud:pass()
    if not self.inside then
        addon.DungeonLootModel.approach(self.core.platform)
    end
    if
        self.pending and self.core:ready()
        or addon.DungeonLootModel.current(self.core.platform) ~= self.inside
    then
        self:look()
    end
    if not self.run then
        return
    end
    local unnamed = self.room == ""
    Walk.stand(self.run, self.room, self:now(), unnamed and self.core.platform:inCombat())
    if unnamed and self.plan and self.plan.room ~= Walk.place(self.run, "") then
        self:arrive(self.key, "")
    end
end

-- The button beside the minimap one: it opens the window again.
local function minimapButton(self)
    local control = self.ui.createMinimapButton(self.ui.minimap:GetParent())
    local icon = Theme.icon(control, "dungeon", 17, colors.goldBright)
    icon:SetPoint("CENTER", control.background, "CENTER")
    control:SetScript("OnClick", function()
        Theme.hideTooltip()
        if self.card and self.card:IsShown() then
            self:dismiss()
        elseif self.key then
            self:open(self.key)
        end
    end)
    Theme.hint(control, function()
        local shown = self.card and self.card:IsShown()
        return texts.minimap, shown and texts.minimapHide or texts.minimapShow
    end)
    control:Hide()
    return control
end

--- Shows that button inside a dungeon with a way to follow, next to the one of
--- the group search while there is one.
function Hud:besideMinimap()
    local wanted = self.run ~= nil and self.inside == self.key and self.ui.minimap ~= nil
    if not wanted then
        if self.minimap then
            self.minimap:Hide()
        end
        return
    end
    self.minimap = self.minimap or minimapButton(self)
    local search = self.ui.groupHud and self.ui.groupHud.minimap
    local step = search and search:IsShown() and 2 or 1
    if self.minimapStep ~= step then
        self.minimapStep = step
        self.ui.positionGroupMinimap(self.minimap, step)
    end
    self.minimap:Show()
end

function Hud:leave()
    if self.run then
        -- Worked out now: a closed window keeps no plan up to date.
        local step = Walk.plan(self.run, self.room, self.active).step
        Walk.leave(self.run, step and step.id)
    end
    self.key, self.run, self.fight, self.room = nil, nil, nil, ""
    -- What was on the window stays outside: the way in starts from its map.
    self.viewStep, self.pagesRoom, self.pagesKey = nil, nil, nil
    if self.card then
        self.card:Hide()
    end
    self:besideMinimap()
end

--- Reads the dungeon and the room; called when the client says they changed.
function Hud:look()
    local platform = self.core.platform
    self.pending = not self.core:ready() or nil
    local before = self:record().dungeonWalk
    if type(before) == "table" and Walk.fresh(before, self:now()) then
        addon.DungeonLootModel.recall(platform, before.key)
    end
    self.inside = addon.DungeonLootModel.current(platform)
    if self.pending and self.key and self.key == self.inside and self.core.state ~= "denied" then
        -- The roster is only being read again: the group is still in here.
        return
    end
    if not self.pending then
        addon.QuestNeeds.remember(self:record(), self.inside)
    end
    local key = not self.pending and self.inside
    if not Walk.data(key) then
        if self.key then
            self:leave()
        elseif not self.key and not self.pending then
            -- Outside after a reload: the next way in is through the portal.
            local saved = self:record().dungeonWalk
            if type(saved) == "table" then
                Walk.leave(saved)
            end
        end
        return
    end
    local room = platform:read(platform.api.GetSubZoneText)
    self:arrive(key, type(room) == "string" and room or "")
end

--- Whether the group is in that dungeon and it has a way to follow: only there
--- the pages offer the window.
function Hud.offered(platform, key)
    local current = Walk.data(key) and addon.DungeonLootModel.current(platform)
    return current ~= nil and (current == key or addon.DungeonLootModel.together(current, key))
end

--- Opens it again after closing it, inside that dungeon only. Where an instance
--- has more than one, the page the player asks from says which it is.
function Hud:open(key)
    if self.key ~= key and Hud.offered(self.core.platform, key) then
        addon.DungeonLootModel.settle(key)
    end
    self:look()
    if self.key == key then
        self.dismissed = nil
        self:refresh()
    end
end

function Hud:dismiss()
    self.dismissed = true
    self.card:Hide()
end

function Hud:update()
    self.run.at = self:now()
    if not self.dismissed then
        self:refresh()
    end
end

-- The step and the boss of a fight. A boss of another part of the same instance: the
-- group is in that one. That part has no run while the roster is read again.
function Hud:meet(id, name)
    if not Walk.encounter(self.key, id, name) then
        for key in pairs(addon.DungeonWalkData) do
            if addon.DungeonLootModel.together(self.key, key) and Walk.encounter(key, id, name) then
                addon.DungeonLootModel.settle(key)
                self:look()
                break
            end
        end
    end
    if self.run then
        return Walk.encounter(self.key, id, name, self.run)
    end
end

function Hud:pulled(id, name)
    if not self.run then
        return
    end
    local step, boss = self:meet(id, name)
    if step then
        Walk.pull(self.run, id, name, self:now())
        self.fight, self.listing, self.phaseOf = boss, nil, nil
        self:update()
    end
end

function Hud:ended(id, name, won)
    if not self.run then
        return
    end
    local step, boss = self:meet(id, name)
    if not self.run then
        return
    end
    self.fight = nil
    if step and won then
        Walk.slay(self.run, step, boss[1], self:now(), self.active)
    end
    self:update()
end

--- LOOT_OPENED: the body of a boss proves that it is dead. It is the only sign
--- of those that are not an encounter for the client.
function Hud:looted()
    local platform = self.core.platform
    if not self.run then
        return
    end
    local slots, found = platform:read(platform.api.GetNumLootItems), false
    for slot = 1, addon.isInteger(slots, 1, 24) and slots or 0 do
        local source = addon.GatheringSource.read(platform, slot)
        local creature = source and source.kind == "Creature" and source.entry
        local step, boss = Walk.of(self.key, creature, self.run)
        if step and not self.run.done[boss[1]] then
            Walk.slay(self.run, step, boss[1], self:now(), self.active)
            found = true
        end
    end
    if found then
        self:update()
    end
end

--- CHAT_MSG_MONSTER_SAY, _YELL and _EMOTE: what a creature says, when the client lets
--- it be read.
function Hud:heard(line)
    if self.run and type(line) == "string" and Walk.hear(self.run, line, self:now()) then
        self:update()
    end
end

--- QUEST_TURNED_IN.
function Hud:handed(quest)
    if self.run and quest and Walk.handed(self.run, quest, self:now()) then
        self:update()
    end
end

-- What its buttons do ---------------------------------------------------------

--- Takes one of the ways of the dungeon, or none to be asked again.
function Hud:choose(route)
    self.listing = nil
    Walk.choose(self.run, route)
    Walk.reach(self.run, self.room, self:now(), self.active)
    self:update()
end

function Hud:tick(boss)
    Walk.tick(self.run, boss[1], self:now())
    self:update()
end

function Hud:finish()
    if self.plan.step then
        Walk.finish(self.run, self.plan.step, self:now())
        self:update()
    end
end

--- Shows the strategy of the next boss in place of the map, or the map again.
function Hud:preview()
    local plan = self.plan
    if type(self.view) == "number" or plan.strategy and self.view ~= "map" then
        self.view = "map"
    else
        self.view = not plan.strategy and plan.boss and plan.boss[1] or nil
    end
    self:refresh()
end

function Hud:skip()
    if self.plan.step then
        Walk.skip(self.run, self.plan.step, self:now())
        self:update()
    end
end

--- Reopens the last step that is over; at the end it starts from the top.
function Hud:back()
    self.run.back = nil
    if not self.plan.step then
        Walk.restart(self.run)
        self.run.route = nil
    else
        local last, at
        for _, step in ipairs(Walk.data(self.key).steps) do
            local latest = self.run.skipped[step.id]
            if latest or Walk.finished(self.run, step) then
                latest = latest or 0
                for _, boss in ipairs(step.bosses) do
                    latest = math.max(latest, self.run.done[boss[1]] or 0)
                end
                if not at or latest >= at then
                    last, at = step, latest
                end
            end
        end
        last = last or self.plan.step
        self.run.skipped[last.id] = nil
        for _, boss in ipairs(last.bosses) do
            self.run.done[boss[1]] = nil
        end
    end
    self:update()
end

--- Shows a page of the way back, also from the strategy; past the last one the
--- group has arrived.
function Hud:turn(index)
    if self.run.back and self.plan.pages then
        self.run.back.page = index
        if index > #self.plan.pages then
            self.run.back = nil
        else
            self.view = nil
        end
        self:update()
    end
end

--- The way from the entrance to the step in front, asked for by hand.
function Hud:fromEntrance()
    Theme.hideTooltip()
    self.listing, self.viewStep, self.pagesRoom = nil, nil, self.room
    self.run.back = { step = self.plan.step and self.plan.step.id, page = 1 }
    self:update()
end

function Hud:openGuide()
    local boss = type(self.view) == "number" and { self.view } or self.plan.boss
    self.ui:openFromOutside("dungeonGuide", { key = self.key, group = boss and self:group(boss[1]) })
end
