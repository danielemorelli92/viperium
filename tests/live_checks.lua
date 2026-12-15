local addon, World, equal, test = ...
local Network, Checks = addon.LiveCheckNetwork, addon.LiveChecks

local function start(core, symbol)
    local report = {
        ticket = string.rep(symbol, 16),
        started = core.platform:serverTime(),
        network = {},
        version = addon.version,
        counts = {},
    }
    core.liveCheckNetwork:start(report)
    return report.network, report
end

test("three opted-in clients recover a fragmented synthetic record with its author offline", function()
    local world = World.new()
    local first, second, third = world:player("Origin", 6), world:player("Cache", 6), world:player("Check", 6)
    local bystander = world:player("Inactive", 6)
    local a, b, c = world:connect(first), world:connect(second), world:connect(third)
    local other = world:connect(bystander)
    world:step(4)
    local an, savedReport = start(a, "a")
    local bn, cn = start(b, "b"), start(c, "c")
    world:step(45)
    equal(an.role, 1)
    equal(bn.role, 2)
    equal(cn.role, 3)
    equal(an.peers, 2)
    equal(bn.peers, 2)
    equal(cn.peers, 2)
    assert(an.ready and bn.cached and cn.cacheReady)
    equal(cn.recovered, nil)
    equal(cn.sourceOffline, nil)
    equal(other.liveCheckNetwork.report, nil)

    local group = c.liveCheckNetwork.group
    for _, packet in ipairs(group.frames) do
        local forged = "L|" .. group.id .. "|" .. packet
        c:receive(Network.prefix, forged, "WHISPER", bystander.name)
        c:receive(Network.prefix, forged, "WHISPER", first.name)
        c:receive(Network.prefix, forged, "GUILD", second.name)
    end
    equal(next(group.parts), nil)
    equal(cn.recovered, nil)

    local lost, tainted = false, false
    world.drop = function(packet)
        if packet.prefix == Network.prefix and packet.message:match("^L|") then
            assert(packet.from == second and packet.target == third.name)
            assert(addon.RecordWire.packet(packet.message))
            if not lost then
                lost = true
                return true
            elseif not tainted then
                tainted = true
                local changed = packet.message:sub(1, -2) .. "!"
                c:receive(Network.prefix, changed, "WHISPER", second.name)
            end
        end
        return false
    end
    first.core, first.presence = nil, 3
    for _, core in ipairs({ b, c }) do
        core:rosterChanged()
    end
    world:step(45)
    assert(lost and tainted)
    assert(cn.sourceOffline and cn.recovered)
    assert(bn.relaySent and bn.delivered)
    equal(an.recovered, nil)
    equal(b.crafting:data(false), nil)
    equal(c.calendar:data(), nil)
    local sends = 0
    for _, packet in ipairs(world.traffic) do
        if packet.prefix == Network.prefix then
            sends = sends + 1
            if packet.from == first and packet.message:match("^F|") then
                equal(packet.target, second.name)
            end
            assert(packet.from ~= bystander)
        end
    end
    assert(sends < 80)
    local since = #world.traffic
    first.presence = 1
    a = world:connect(first, a.db)
    local restored = assert(Checks.attach(savedReport))
    a.liveCheckNetwork:start(restored)
    world:step(32)
    equal(restored.network.role, 1)
    equal(restored.network.ready, true)
    for index = since + 1, #world.traffic do
        local packet = world.traffic[index]
        assert(packet.prefix ~= Network.prefix or packet.from ~= first)
    end
end)

test("the test prefix remains idle without opt-in and stops on expiry or guild access loss", function()
    local world = World.new()
    local first = world:player("Opted in", 1)
    local a = world:connect(first)
    world:step(3)
    local state = start(a, "a")
    world:step(5)
    assert(state.prefix)
    assert(#world.traffic > 0)
    local function probes()
        local count = 0
        for _, packet in ipairs(world.traffic) do
            if packet.prefix == Network.prefix then
                count = count + 1
            end
        end
        return count
    end
    local previous = probes()
    world.now = world.now + Checks.duration + 1
    world:step(35)
    equal(probes(), previous)
    start(a, "b")
    first.guild = nil
    a:invalidate(true)
    world:step(35)
    equal(probes(), previous)
end)

test("test report restores only known events and anonymous timings", function()
    local stored = {
        version = addon.version,
        started = 1800000001,
        ticket = string.rep("a", 16),
        counts = { trade_complete = 2, ["Private event or member"] = 17 },
        timeline = {
            { code = "trade_complete", elapsed = 2, player = "Private player" },
            { code = "private", elapsed = 5 },
        },
        models = { access = false, profile = true, unknown = "private" },
        network = { role = 3, recovered = true, peers = 2, name = "Private member", delivered = 1 },
    }
    local report = assert(Checks.attach(stored))
    equal(report.models, nil)
    equal(report.network.role, 3)
    equal(report.network.name, nil)
    equal(report.network.delivered, nil)
    equal(report.counts.trade_complete, 2)
    equal(report.counts["Private event or member"], nil)
    equal(#report.timeline, 1)
    equal(report.timeline[1].player, nil)
    stored.ticket = nil
    report = assert(Checks.attach(stored))
    equal(report.network, nil)
    equal(report.ticket, nil)
end)

test("surface probes distinguish readiness, records and user-triggered native outcomes", function()
    local world = World.new()
    local core = world:connect(world:player("Reader", 1))
    local seller = world:player("Partner", 6)
    core:rosterChanged()
    world:step(4)
    local api = core.platform.api
    local report = assert(Checks.attach({
        version = addon.version,
        started = core.platform:serverTime(),
        ticket = string.rep("a", 16),
        extended = true,
        counts = {},
    }))
    local actual = report.surfaces

    local function step(event, first, second)
        if event then
            Checks.observe(report, core, event, first, second)
        end
        world:step(1)
        core.private:tick()
        Checks.sampleSurfaces(report, core)
    end
    local function unchanged()
        error("The diagnostic must not dispatch actions or replace draft fields")
    end

    local pending = true
    api.GetInboxNumItems = function()
        return 0, pending and 1 or 0
    end
    api.GetInboxHeaderInfo = function() end
    api.GetInboxItem = function() end
    api.GetInboxItemLink = function() end
    api.C_Mail = {
        IsCommandPending = function()
            return pending
        end,
    }
    local field = {
        GetText = function()
            return "Private draft"
        end,
        SetText = unchanged,
    }
    api.SendMailFrame = {
        IsShown = function()
            return true
        end,
    }
    api.SendMailNameEditBox, api.SendMailSubjectEditBox, api.SendMailBodyEditBox = field, field, field
    api.HasSendMailItem = function(slot)
        return slot == 1
    end
    api.GetSendMailItem = function()
        return "Private item", 123, nil, 2
    end
    api.GetSendMailItemLink = function()
        return "|Hitem:123:4|h"
    end
    api.SendMail, api.TakeInboxItem = unchanged, unchanged
    step("MAIL_SHOW")
    equal(actual.mailInbox, "pending")
    equal(actual.mailDraft, "ok")
    equal(actual.mailSlots, "ok")
    pending = false
    step("MAIL_INBOX_UPDATE")
    equal(actual.mailInbox, "empty")
    step("MAIL_SEND_SUCCESS")
    equal(actual.mailSent, "observed")
    equal(actual.mailSendEvidence, nil)
    Checks.observeSignal(report, "order_mail_send_observed", core.platform:serverTime())
    equal(actual.mailSendEvidence, "observed")
    equal(actual.mailPickupEvidence, nil)
    core.crafting.deliveries.mail = {}
    core.crafting:observe("MAIL_FAILED")
    step("MAIL_FAILED")
    equal(actual.mailFailureCleared, "ok")

    core.private:enter()
    local tab = 9
    api.Enum.BagIndex = { CharacterBankTab_1 = tab, CharacterBankTab_9 = tab + 8 }
    api.Enum.BankType = { Character = 0 }
    api.C_Bank = {
        CanViewBank = function()
            return true
        end,
        FetchPurchasedBankTabIDs = function()
            return { tab }
        end,
    }
    api.C_Container = {
        GetContainerNumSlots = function()
            return 1
        end,
        GetContainerItemInfo = function()
            return nil
        end,
    }
    core.private:bank(true)
    step("BANKFRAME_OPENED")
    equal(actual.bankTabs, "ok")
    equal(actual.bankSnapshot, "ok")
    equal(actual.bankRecipeCache, "ok")
    core.private:dirty("bank")
    step("PLAYERBANKSLOTS_CHANGED")
    equal(actual.bankRefreshed, "ok")
    core.private:bank(false)
    step("BANKFRAME_CLOSED")
    equal(actual.bankClosed, "ok")

    local browseReady = false
    api.C_AuctionHouse = {
        HasFullBrowseResults = function()
            return browseReady
        end,
        GetBrowseResults = function()
            return browseReady and { { owner = "Private seller" } } or {}
        end,
        IsThrottledMessageSystemReady = function()
            return true
        end,
        GetNumOwnedAuctions = function()
            return 0
        end,
        GetNumBids = function()
            return 0
        end,
        PlaceBid = unchanged,
        PostItem = unchanged,
        SendBrowseQuery = unchanged,
    }
    step("AUCTION_HOUSE_SHOW")
    equal(actual.auctionTransport, "ok")
    equal(actual.auctionBrowse, "pending")
    equal(actual.auctionOwned, "pending")
    browseReady = true
    step("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
    equal(actual.auctionBrowse, "ok")
    step("OWNED_AUCTIONS_UPDATED")
    equal(actual.auctionOwned, "empty")
    equal(actual.auctionBids, "pending")
    step("ITEM_SEARCH_RESULTS_UPDATED")
    equal(actual.auctionSearch, "observed")
    step("AUCTION_HOUSE_CLOSED")

    local visible, unreadable = false, false
    api.GetUnitName = function()
        return seller.name
    end
    api.GetTradePlayerItemInfo = function() end
    api.GetTradePlayerItemLink = function() end
    api.GetTradeTargetItemInfo = function(slot)
        if slot == 1 and visible then
            return "Private item", nil, not unreadable and 2 or nil
        end
    end
    api.GetTradeTargetItemLink = function(slot)
        if slot == 1 and visible then
            return "|Hitem:123:4|h"
        end
    end
    api.AcceptTrade, api.CancelTrade = unchanged, unchanged
    api.LE_GAME_ERR_TRADE_COMPLETE = 345
    step("TRADE_SHOW")
    equal(actual.tradePartner, "ok")
    equal(actual.tradeOffer, "empty")
    visible, unreadable = true, true
    step("TRADE_TARGET_ITEM_CHANGED")
    equal(actual.tradeOffer, "pending")
    unreadable = false
    step("TRADE_TARGET_ITEM_CHANGED")
    equal(actual.tradeOffer, "ok")
    step("TRADE_ACCEPT_UPDATE", 1, 0)
    equal(actual.tradeAcceptance, "observed")
    equal(actual.tradeCompleted, nil)
    core.crafting.deliveries.trade = { complete = true }
    core.crafting:observe("TRADE_REQUEST_CANCEL")
    step("TRADE_REQUEST_CANCEL")
    equal(actual.tradeCancelled, "observed")
    equal(actual.tradeCancelCleared, "ok")
    step("TRADE_SHOW")
    step("TRADE_CLOSED")
    step("UI_INFO_MESSAGE", api.LE_GAME_ERR_TRADE_COMPLETE)
    equal(actual.tradeCompleted, "observed")
    equal(actual.tradeEvidence, nil)

    local exported = Checks.export(report, core, core.platform:serverTime())
    assert(exported:find(addon.L.liveSurfaceTitles.bank, 1, true))
    assert(not exported:find("mail_return_observed |", 1, true))
    assert(not exported:find("fishing_loot_ready", 1, true))
    assert(not exported:find(addon.L.liveChecksProfessionSpec, 1, true))
    assert(not exported:find("Private", 1, true))
    assert(not exported:find(seller.name, 1, true))
    local restored = assert(Checks.attach(report))
    equal(restored.surfaces.mailSendEvidence, "observed")
    equal(restored.surfaces.bankSnapshot, "ok")
end)

test("a focused live report omits unopened surfaces and unobserved event counters", function()
    local world = World.new()
    local core = world:connect(world:player("Reader", 1))
    world:step(4)
    local at = core.platform:serverTime()
    local report = assert(Checks.attach({ version = addon.version, started = at, counts = {} }))
    Checks.observe(report, core, "LOOT_CLOSED")
    Checks.observe(report, core, "AUCTION_HOUSE_SHOW")
    Checks.observe(report, core, "GUILD_ROSTER_UPDATE")
    Checks.observePage(report, "crafting", 700, at)
    Checks.observePage(report, "crafting", 980, at)
    Checks.observePage(report, "Private title", 980, at)
    local text = Checks.export(report, core, at)
    for _, title in pairs(addon.L.liveSurfaceTitles) do
        assert(not text:find(title, 1, true))
    end
    assert(not text:find("loot_closed", 1, true))
    assert(not text:find("roster_update", 1, true))
    assert(not text:find("Private title", 1, true))
    equal(report.pages.crafting, 3)
    assert(text:find(addon.L.liveChecksPagesWide:format(addon.L.crafting), 1, true))
    assert(not text:find("trade_open", 1, true))
    assert(text:find(addon.L.liveChecksNoErrors, 1, true))
    assert(not text:find("EVENT ", 1, true))
    Checks.observe(report, core, "TRADE_SKILL_SHOW")
    assert(not Checks.export(report, core, at):find(addon.L.liveChecksProfessionSpec, 1, true))
end)

test("the named debug coordinator can start and read a passive numeric snapshot", function()
    local world = World.new()
    local owner = world:player("Muzio Visconti", 6)
    local tester = world:player("Fixture Tester", 6)
    local outsider = world:player("Other Member", 1)
    local a, b, c = world:connect(owner), world:connect(tester), world:connect(outsider)
    world:step(6)
    local share = addon.LiveCheckShare
    local originalOpen, originalShow = Checks.open, addon.DebugLog.showReport
    local summaries = {}
    Checks.open = function(core)
        local api = core.platform.api
        api.ViperiumTestReport = assert(Checks.attach({
            version = addon.version,
            started = core.platform:serverTime(),
            counts = {},
        }))
        return "liveChecksActive"
    end
    addon.DebugLog.showReport = function(text)
        summaries[#summaries + 1] = text
    end
    local denied = c.liveCheckShare:request(tester.name, true)
    local requested = a.liveCheckShare:request(tester.name, true)
    world:step(11)
    local report = b.platform.api.ViperiumTestReport
    if report then
        report.counts.profile_received = 2
        report.counts.private = 19
        report.timing.samples, report.timing.peak = 120, 41500
        report.timing.over16 = 3
    end
    local forgedRequest = c:sendAddon("Q|" .. string.rep("a", 16), tester.guid, share.prefix)
    world:step(3)
    local read = a.liveCheckShare:request(tester.name)
    world:step(4)
    Checks.open, addon.DebugLog.showReport = originalOpen, originalShow

    equal(denied, "liveShareDenied")
    equal(requested, "liveShareStartRequested")
    equal(forgedRequest, "sent")
    equal(read, "liveShareRequested")
    assert(report and report.remote and report.remote.owner == tester.guid)
    equal(#summaries, 2)
    assert(summaries[2]:find("profile_received | OSSERVATO x2", 1, true))
    assert(summaries[2]:find("120 campioni · picco 41.50 ms", 1, true))
    assert(not summaries[2]:find("private", 1, true))
    assert(not summaries[2]:find(tester.name, 1, true))
    assert(not summaries[2]:find(world.guildName, 1, true))
    for _, packet in ipairs(world.traffic) do
        if packet.prefix == share.prefix then
            equal(packet.channel, "WHISPER")
            if packet.from == tester then
                equal(packet.target, owner.name)
            end
        end
    end
end)
