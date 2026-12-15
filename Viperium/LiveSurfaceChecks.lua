local _, addon = ...
local Surface = {}
addon.LiveSurfaceChecks = Surface

local sections = {
    {
        key = "mail",
        probes = {
            "mailInbox",
            "mailOrderInbox",
            "mailDraft",
            "mailSlots",
            "mailDraftPrepared",
            "mailSendStaged",
            "mailSent",
            "mailPickupSignal",
            "mailSendEvidence",
            "mailPickupEvidence",
            "mailReturnEvidence",
            "mailFailed",
            "mailFailureCleared",
        },
    },
    {
        key = "bank",
        probes = { "bankTabs", "bankSnapshot", "bankRecipeCache", "bankRefreshed", "bankClosed" },
    },
    {
        key = "auction",
        probes = {
            "auctionTransport",
            "auctionBrowse",
            "auctionFull",
            "auctionSearch",
            "auctionOwned",
            "auctionBids",
        },
    },
    {
        key = "trade",
        probes = {
            "tradePartner",
            "tradeOffer",
            "tradeAcceptance",
            "tradeStaged",
            "tradeCompleted",
            "tradeCancelled",
            "tradeCancelCleared",
            "tradeEvidence",
        },
    },
}

local values =
    { ok = true, pending = true, unavailable = true, empty = true, observed = true, restricted = true }
local flags = setmetatable({}, { __mode = "k" })
local openings =
    { MAIL_SHOW = "mail", BANKFRAME_OPENED = "bank", AUCTION_HOUSE_SHOW = "auction", TRADE_SHOW = "trade" }
local closings = {
    MAIL_CLOSED = "mail",
    BANKFRAME_CLOSED = "bank",
    AUCTION_HOUSE_CLOSED = "auction",
    TRADE_CLOSED = "trade",
}
local auctions = {
    AUCTION_HOUSE_BROWSE_RESULTS_UPDATED = "browse",
    OWNED_AUCTIONS_UPDATED = "owned",
    BIDS_UPDATED = "bids",
    ITEM_SEARCH_RESULTS_UPDATED = "search",
    COMMODITY_SEARCH_RESULTS_UPDATED = "search",
}
Surface.optionalEvents = {
    "AUCTION_HOUSE_SHOW",
    "AUCTION_HOUSE_CLOSED",
    "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED",
    "OWNED_AUCTIONS_UPDATED",
    "BIDS_UPDATED",
    "ITEM_SEARCH_RESULTS_UPDATED",
    "COMMODITY_SEARCH_RESULTS_UPDATED",
}
local signals = {
    order_mail_send_observed = "mailSendEvidence",
    order_mail_pickup_observed = "mailPickupEvidence",
    order_mail_return_observed = "mailReturnEvidence",
    order_trade_observed = "tradeEvidence",
    order_mail_draft_prepared = "mailDraftPrepared",
}

function Surface.attach(saved, extended)
    local result = {}
    if type(saved) == "table" then
        for _, section in ipairs(sections) do
            if extended or section.key ~= "auction" then
                for _, probe in ipairs(section.probes) do
                    local value = saved[probe]
                    if type(value) == "string" and values[value] then
                        result[probe] = value
                    end
                end
            end
        end
    end
    return result
end

function Surface.signal(report, code)
    local key = signals[code]
    if key and report.surfaces then
        report.surfaces[key] = "observed"
    end
end

local function shown(platform, frame)
    return type(frame) == "table" and platform:read(frame.IsShown, frame) == true
end

local function bankSnapshot(core)
    local record = core.private.sessionRecord
    return record and record.bank
end

local function open(state, core, kind, now, existing)
    local run = { due = now, untilAt = now + 5, ready = {} }
    if kind == "bank" then
        run.previous = not existing and bankSnapshot(core) or nil
    end
    state[kind] = run
end

function Surface.begin(report, core, now)
    local state, platform = {}, core.platform
    flags[report] = state
    local api = platform.api
    if shown(platform, api.MailFrame) then
        open(state, core, "mail", now, true)
    end
    if core.private.bankOpen then
        open(state, core, "bank", now, true)
    end
    if report.extended and shown(platform, api.AuctionHouseFrame) then
        open(state, core, "auction", now, true)
    end
    if shown(platform, api.TradeFrame) then
        open(state, core, "trade", now, true)
    end
end

local function mailSlotState(platform)
    local api = platform.api
    local limit = platform:plain(api.ATTACHMENTS_MAX_SEND) or 12
    if
        not addon.isInteger(limit, 1, 16)
        or type(api.HasSendMailItem) ~= "function"
        or type(api.GetSendMailItem) ~= "function"
        or type(api.GetSendMailItemLink) ~= "function"
    then
        return "unavailable"
    end
    local found = false
    for slot = 1, limit do
        local present = platform:read(api.HasSendMailItem, slot)
        if present == true then
            local ok, _, item, _, quantity = pcall(api.GetSendMailItem, slot)
            local linked = addon.Order.item(platform:read(api.GetSendMailItemLink, slot))
            if
                not ok
                or not linked
                or linked ~= platform:plain(item)
                or not addon.isInteger(platform:plain(quantity), 1, addon.Order.maxQuantity)
            then
                return "pending"
            end
            found = true
        elseif present ~= false then
            return "pending"
        end
    end
    return found and "ok" or "empty"
end

local function mail(out, core)
    local platform, delivery = core.platform, core.crafting.deliveries
    local api = platform.api
    local count, total
    if type(api.GetInboxNumItems) == "function" then
        local ok, raw, known = pcall(api.GetInboxNumItems)
        if ok then
            count, total = platform:plain(raw), platform:plain(known)
        end
    end
    if
        type(api.GetInboxNumItems) ~= "function"
        or type(api.GetInboxHeaderInfo) ~= "function"
        or type(api.GetInboxItem) ~= "function"
        or type(api.GetInboxItemLink) ~= "function"
    then
        out.mailInbox = "unavailable"
    elseif api.C_Mail and platform:read(api.C_Mail.IsCommandPending) == true then
        out.mailInbox = "pending"
    elseif addon.isInteger(count, 0, 100) and count == total then
        out.mailInbox = count == 0 and "empty" or "ok"
    else
        out.mailInbox = "pending"
    end
    out.mailOrderInbox = type(delivery.inbox) == "table" and (next(delivery.inbox) and "ok" or "empty")
        or core:ready() and "pending"
        or "restricted"
    for _, key in ipairs({ "SendMailNameEditBox", "SendMailSubjectEditBox", "SendMailBodyEditBox" }) do
        local field = api[key]
        if
            type(field) ~= "table"
            or type(field.GetText) ~= "function"
            or type(field.SetText) ~= "function"
        then
            out.mailDraft, out.mailSlots = "unavailable", "pending"
            return
        end
    end
    out.mailDraft = "ok"
    out.mailSlots = shown(platform, api.SendMailFrame) and mailSlotState(platform)
        or out.mailSlots
        or "pending"
end

local function bank(out, core, run)
    local private, platform = core.private, core.platform
    local api = platform.api
    local snapshot = bankSnapshot(core)
    if not api.C_Bank or not api.C_Container then
        out.bankTabs, out.bankSnapshot, out.bankRecipeCache = "unavailable", "unavailable", "pending"
        return
    end
    local fresh = snapshot and snapshot ~= run.previous and not private.due.bank
    if not fresh then
        out.bankTabs, out.bankSnapshot, out.bankRecipeCache = "pending", "pending", "pending"
        return
    end
    local scan = private.bankScan
    out.bankTabs = (snapshot.complete or scan and scan.snapshot == snapshot and scan.enumerated) and "ok"
        or "pending"
    out.bankSnapshot = snapshot.complete and "ok" or "restricted"
    if snapshot.complete and run.cached ~= snapshot then
        run.cached = snapshot
        run.recipeStatus = core.recipes:bankStatus()
    end
    out.bankRecipeCache = snapshot.complete and run.recipeStatus == "recipeBankScanned" and "ok" or "pending"
    if snapshot.complete and run.changed then
        out.bankRefreshed = "ok"
        run.changed = nil
    end
end

local function checkedCount(platform, fn, confirmed)
    if type(fn) ~= "function" then
        return "unavailable"
    end
    local count = platform:read(fn)
    if not addon.isInteger(count, 0, 1000000) then
        return "pending"
    end
    if count > 0 then
        return "ok"
    end
    return confirmed and "empty" or "pending"
end

local function auction(out, core, run)
    local platform = core.platform
    local api = platform.api.C_AuctionHouse
    if type(api) ~= "table" then
        for _, key in ipairs({
            "auctionTransport",
            "auctionBrowse",
            "auctionFull",
            "auctionOwned",
            "auctionBids",
        }) do
            out[key] = "unavailable"
        end
        return
    end
    local function boolean(fn)
        if type(fn) ~= "function" then
            return "unavailable"
        end
        local result = platform:read(fn)
        return result == true and "ok" or result == false and "pending" or "restricted"
    end
    out.auctionTransport = boolean(api.IsThrottledMessageSystemReady)
    out.auctionFull = boolean(api.HasFullBrowseResults)
    local rows = platform:read(api.GetBrowseResults)
    out.auctionBrowse = type(api.GetBrowseResults) ~= "function" and "unavailable"
        or type(rows) == "table" and (#rows > 0 and "ok" or (run.ready.browse or out.auctionFull == "ok") and "empty")
        or "pending"
    out.auctionOwned = checkedCount(platform, api.GetNumOwnedAuctions, run.ready.owned)
    out.auctionBids = checkedCount(platform, api.GetNumBids, run.ready.bids)
    if run.ready.search then
        out.auctionSearch = "observed"
    end
end

local function trade(out, core)
    local platform = core.platform
    if not core:verified() then
        out.tradePartner, out.tradeOffer = "restricted", "restricted"
        return
    end
    local api = platform.api
    if
        type(api.GetUnitName) ~= "function"
        or type(api.GetTradePlayerItemInfo) ~= "function"
        or type(api.GetTradeTargetItemInfo) ~= "function"
        or type(api.GetTradePlayerItemLink) ~= "function"
        or type(api.GetTradeTargetItemLink) ~= "function"
    then
        out.tradePartner, out.tradeOffer = "unavailable", "unavailable"
        return
    end
    local member = addon.RosterReader.resolve(core.roster, platform:read(api.GetUnitName, "NPC"))
    out.tradePartner = member and "ok" or "pending"
    local offered = member and addon.DeliveryReader.trade(core)
    if offered and offered.complete and (#offered.incoming > 0 or #offered.outgoing > 0) then
        out.tradeOffer = "ok"
    elseif offered and offered.complete then
        out.tradeOffer = "empty"
    else
        out.tradeOffer = "pending"
    end
end

local probes = { mail = mail, bank = bank, auction = auction, trade = trade }

function Surface.tick(report, core, now)
    local state = flags[report]
    if not state then
        return
    end
    for kind, probe in pairs(probes) do
        local run = state[kind]
        if run and run.due and now >= run.due then
            probe(report.surfaces, core, run)
            run.due = now + 1 <= run.untilAt and now + 1 or nil
        end
    end
end

function Surface.observe(report, core, event, first, second, now)
    local state = flags[report]
    if not state then
        Surface.begin(report, core, now)
        state = flags[report]
    end
    local out, api = report.surfaces, core.platform.api
    if openings[event] then
        open(state, core, openings[event], now, false)
    elseif closings[event] then
        state[closings[event]] = nil
        if event == "BANKFRAME_CLOSED" then
            out.bankClosed = not core.private.bankOpen and not core.private.due.bank and "ok" or "pending"
        end
    elseif state.auction and auctions[event] then
        local entry = state.auction
        entry.ready[auctions[event]], entry.due, entry.untilAt = true, now + 0.5, now + 2
    elseif state.bank and (event == "PLAYERBANKSLOTS_CHANGED" or event == "BAG_UPDATE_DELAYED") then
        local entry = state.bank
        entry.previous, entry.changed, entry.due, entry.untilAt = bankSnapshot(core), true, now + 0.5, now + 3
    elseif state.mail and (event == "MAIL_INBOX_UPDATE" or event == "MAIL_SEND_INFO_UPDATE") then
        state.mail.due, state.mail.untilAt = now + 0.5, now + 3
    elseif event == "MAIL_SEND_ATTEMPT" or event == "MAIL_LOCK_SEND_ITEMS" then
        if core.crafting.deliveries.mail then
            out.mailSendStaged = "ok"
        end
    elseif event == "MAIL_SEND_SUCCESS" then
        out.mailSent = "observed"
    elseif event == "MAIL_SUCCESS" and addon.isInteger(core.platform:plain(first), 1, 4294967295) then
        out.mailPickupSignal = "observed"
    elseif event == "MAIL_FAILED" then
        local delivery = core.crafting.deliveries
        out.mailFailed = "observed"
        out.mailFailureCleared = not delivery.mail and not delivery.mailPickup and "ok" or "pending"
    elseif state.trade and (event == "TRADE_PLAYER_ITEM_CHANGED" or event == "TRADE_TARGET_ITEM_CHANGED") then
        state.trade.due, state.trade.untilAt = now + 0.5, now + 2
    elseif event == "TRADE_ACCEPT_UPDATE" then
        first, second = core.platform:plain(first), core.platform:plain(second)
        if (first == 0 or first == 1) and (second == 0 or second == 1) then
            out.tradeAcceptance = "observed"
        end
        local staged = core.crafting.deliveries.trade
        if staged then
            out.tradeStaged = staged.complete and "ok" or "pending"
        end
    elseif
        event == "TRADE_REQUEST_CANCEL"
        or (
            (event == "UI_INFO_MESSAGE" or event == "UI_ERROR_MESSAGE")
            and api.LE_GAME_ERR_TRADE_CANCELLED
            and core.platform:plain(first) == api.LE_GAME_ERR_TRADE_CANCELLED
        )
    then
        out.tradeCancelled = "observed"
        out.tradeCancelCleared = not core.crafting.deliveries.trade and "ok" or "pending"
    elseif
        event == "UI_INFO_MESSAGE"
        and api.LE_GAME_ERR_TRADE_COMPLETE
        and core.platform:plain(first) == api.LE_GAME_ERR_TRADE_COMPLETE
    then
        out.tradeCompleted = "observed"
    end
end

function Surface.relevant(event, extended)
    if openings[event] == "auction" or closings[event] == "auction" or auctions[event] then
        return extended == true
    end
    return openings[event]
        or closings[event]
        or auctions[event]
        or event == "BAG_UPDATE_DELAYED"
        or event == "PLAYERBANKSLOTS_CHANGED"
        or event == "UI_INFO_MESSAGE"
        or event == "UI_ERROR_MESSAGE"
        or event:match("^MAIL_")
        or event:match("^TRADE_")
end

function Surface.append(report, lines)
    local L = addon.L
    for _, section in ipairs(sections) do
        local sectionStarted = false
        for _, probe in ipairs(section.probes) do
            local state = report.surfaces[probe]
            if state then
                if not sectionStarted then
                    lines[#lines + 1] = ""
                    lines[#lines + 1] = L.liveSurfaceTitles[section.key]
                    sectionStarted = true
                end
                lines[#lines + 1] = L.liveSurfaceLabels[probe] .. " | " .. L.liveSurfaceStates[state]
            end
        end
    end
end
