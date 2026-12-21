local _, addon = ...
if not addon.debugBuild then
    return
end

local Share = { prefix = "VIPERIUM-QA1" }
Share.__index = Share
addon.LiveCheckShare = Share

local signals = {
    "profile_received",
    "calendar_sync_applied",
    "calendar_notice_start",
    "calendar_notice_end",
    "group_sync_applied",
    "quest_share_match",
    "order_sync_applied",
    "order_received",
    "recipe_sync_applied",
    "recipe_request_notified",
    "gear_offer_received",
    "competition_sync_applied",
    "competition_points_notified",
    "tournament_received",
    "public_copy_received",
    "announcement_received",
    "send_failed",
}

function Share.new(core)
    return setmetatable({ core = core }, Share)
end

function Share:report()
    return self.core.platform.api.ViperiumTestReportPilotC
end

function Share:capturing(report)
    local core = self.core
    local scope = report and report.remote
    local at = scope and core.platform:serverTime()
    local identity = core.identity
    if
        at
        and at >= report.started
        and at <= report.started + addon.LiveChecks.duration
        and identity
        and identity.key == scope.guild
        and identity.guid == scope.owner
    then
        return true
    end
end

function Share:request(name, start)
    local core, now = self.core, self.core.platform:time()
    local coordinator = now and core:transportReady() and addon.DebugRole.coordinator(core)
    if not coordinator or coordinator.guid ~= core.character then
        return "liveShareDenied"
    end
    local member = addon.RosterReader.resolve(core.roster, addon.trim(name or ""))
    if not member or member.guid == core.character or member.presence == "memberStatusOffline" then
        return "liveShareMemberMissing"
    end
    if now < (self.nextRequest or 0) then
        return "liveShareCooldown"
    end
    if not self.registered then
        self.registered = core.platform:register(Share.prefix)
    end
    if not self.registered then
        return "unavailable"
    end
    local ticket = core.platform:nonce("test summary")
    self.nextRequest = now + 12
    if core:sendAddon((start and "A|" or "Q|") .. ticket, member.guid, Share.prefix) ~= "sent" then
        return "liveShareSendFailed"
    end
    self.pending = { ticket = ticket, from = member.guid, expires = now + 10, guild = core.identity.key }
    return start and "liveShareStartRequested" or "liveShareRequested"
end

local function counts(report)
    local result = {}
    for _, code in ipairs(signals) do
        result[#result + 1] = report.counts[code] or 0
    end
    result[#result + 1] = math.min(99999999, report.timing.samples or 0)
    result[#result + 1] = math.min(60000000, report.timing.peak or 0)
    result[#result + 1] = math.min(9999, report.timing.over16 or 0)
    result[#result + 1] = math.min(9999, report.timing.over50 or 0)
    result[#result + 1] = math.min(9999, addon.DebugLog.errorCount(report.started))
    return table.concat(result, ",")
end

function Share.format(payload)
    local fields = {}
    for part in payload:gmatch("[^,]+") do
        local numeric = #part <= 8 and tonumber(part)
        if not numeric or #fields >= #signals + 5 then
            return
        end
        fields[#fields + 1] = numeric
    end
    if #fields ~= #signals + 5 or table.concat(fields, ",") ~= payload then
        return
    end
    local L = addon.L
    local lines = { L.liveShareHeader }
    for index, code in ipairs(signals) do
        if fields[index] > 0 then
            lines[#lines + 1] = L.liveChecksObserved:format(code, fields[index])
        end
    end
    local first = #signals + 1
    lines[#lines + 1] =
        L.liveShareMetrics:format(fields[first], fields[first + 1] / 1000, unpack(fields, first + 2))
    return table.concat(lines, "\n")
end

function Share:receive(message, channel, sender, now)
    if channel ~= "WHISPER" or #message > 160 then
        return
    end
    local kind, ticket = message:match("^([AQ])|([0-9a-f]+)$")
    if kind then
        local core = self.core
        local coordinator = addon.DebugRole.coordinator(core)
        if
            not coordinator
            or coordinator.guid ~= sender
            or not addon.isHex(ticket, 16)
            or now < (self.nextReply or 0)
        then
            return
        end
        local report = self:report()
        if kind == "A" then
            if addon.LiveChecks.open(core, true, false, false, true) ~= "liveChecksActive" then
                return
            end
            report = self:report()
            report.remote = { guild = core.identity.key, owner = core.character }
        end
        if self:capturing(report) then
            self.nextReply = now + 10
            self.reply = { ticket = ticket, to = sender, expires = now + 8, report = report }
        end
        return
    end
    local pending = self.pending
    if
        not pending
        or pending.from ~= sender
        or pending.expires < now
        or pending.guild ~= self.core.identity.key
    then
        return
    end
    local token, payload = message:match("^S|([0-9a-f]+)|([0-9,]+)$")
    local summary = token == pending.ticket and Share.format(payload)
    if summary then
        self.pending = nil
        addon.DebugLog.showReport(summary, addon.L.liveChecksCopy)
    end
end

function Share:tick(now, allowed)
    local report = self:report()
    if self.pending and now > self.pending.expires then
        self.pending = nil
        addon.Widgets.printLine(addon.L.liveShareTimeout)
    end
    local reply = self.reply
    if not reply and (self.registered or now < (self.nextRegister or 0)) then
        return false
    end
    local coordinator = addon.DebugRole.coordinator(self.core)
    if not self.registered and now >= (self.nextRegister or 0) then
        self.nextRegister = now + 30
        if coordinator then
            self.registered = self.core.platform:register(Share.prefix)
        end
    end
    if not reply then
        return false
    end
    if
        not coordinator
        or reply.to ~= coordinator.guid
        or reply.report ~= report
        or not self:capturing(report)
        or now > reply.expires
    then
        self.reply = nil
    elseif self.registered and allowed and now >= (reply.nextSend or 0) then
        local result =
            self.core:sendAddon("S|" .. reply.ticket .. "|" .. counts(report), reply.to, Share.prefix)
        if result == "throttled" then
            reply.nextSend = now + 2
        else
            self.reply = nil
        end
        return true
    end
    return false
end
