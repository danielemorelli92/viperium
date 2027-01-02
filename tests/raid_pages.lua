-- The pages of the guild raids with the window of the addon: who else is on the way to
-- each access (AccessGuild).
local addon, World, equal, test = ...
local Game = assert(loadfile("tests/game.lua"))()

-- The guild of the previews, where each one has said its accesses.
local function start()
    local game = Game.start(addon, World, { guild = true })
    Game.fixtures.entries(game.core)
    return game
end

test("accesses: the column of the guild names who is at the same step and who has the item", function()
    local game = start()
    local ui, L = game.ui, game.runtime.L
    ui:openFromOutside("rewardAccess", "onyxia")
    local view = ui.rewardAccess
    local side = view.guildSide
    assert(side.frame:IsShown() and side.box:IsShown())
    equal(side.rows[1].name:GetText(), "Giulia Estense")
    equal(side.rows[1].value:GetText(), L.accessGuild.online)
    equal(side.total:GetText(), "6")
    equal(view.cards.onyxia.data.foot, L.accessGuild.count.amulet:format(6))
    -- Two at the step under way, one at the last.
    equal(view.steps.rows[3].people:GetText(), L.accessGuild.here[2]:format(2))
    equal(view.steps.rows[4].people:GetText(), L.accessGuild.here[1]:format(1))
    assert(not view.steps.rows[1].people:IsShown())
    -- The name opens the profile.
    side.rows[1]:Click()
    equal(ui.page, "members")
    Game.fixtures.noEntries()
    -- Nobody has said anything: the page is the one of before.
    ui:navigate("rewardAccess", nil, "onyxia")
    view:refresh()
    assert(not side.frame:IsShown() and view.side:IsShown())
    equal(view.cards.onyxia.data.foot, nil)
end)

test("accesses: «Cerca insieme» opens the form with the dungeon and sends nothing", function()
    local game = start()
    local ui, core = game.ui, game.core
    ui:openFromOutside("rewardAccess", "ubrs")
    local view, sent = ui.rewardAccess, 0
    core.groups.publish = function()
        sent = sent + 1
    end
    assert(view.guildSide.find:IsShown(), "no button")
    local searched = view.guildSide.searched
    equal(searched.dungeon, "lowerBlackrockSpire")
    view.guildSide.find:Click()
    equal(ui.page, "groups")
    equal(ui.groups.screen, "form")
    local activity = game.runtime.SignalReader.activity(core.platform, ui.groups.input.activity)
    equal(activity.name, "Lower Blackrock Spire")
    equal(sent, 0)
    -- A dungeon the client does not list has no button, and no error.
    ui:openGroupSearch({ dungeon = "barrowDeeps" })
    equal(ui:canSearchGroup({ dungeon = "barrowDeeps" }), false)
    Game.fixtures.noEntries()
end)

test("accesses: the next quest of a chain is the first one not done before it", function()
    local world = World.new()
    local player = world:player("Member", 1)
    local core = world:connect(player)
    local done = { [98325] = true, [4903] = true, [4941] = true }
    core.platform.api.C_QuestLog = {
        IsQuestFlaggedCompleted = function(id)
            return done[id] == true
        end,
    }
    local Access = addon.RewardAccess
    equal(Access.toward(core.platform, 4903), 4903)
    local first = Access.toward(core.platform, 6569)
    assert(first ~= 6569 and not done[first], "it says " .. first)
    for _, id in ipairs(addon.DungeonCatalogue.quest(first).all or {}) do
        assert(done[id], first .. " comes after " .. id)
    end
end)
