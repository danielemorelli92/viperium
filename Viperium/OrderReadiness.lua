local _, addon = ...
local Order, day = addon.Order, 86400
local Readiness = {}
addon.OrderReadiness = Readiness

local function preparedOrders(self, create)
    local data = self:data(create)
    if not data then
        return nil
    end
    if create then
        data.prepared = data.prepared or {}
        data.prepared[self.core.character] = data.prepared[self.core.character] or {}
    end
    return data.prepared and data.prepared[self.core.character]
end

function Readiness.record(self, guid, item, variant, quantity, at)
    local matching
    for _, order in ipairs(self:list()) do
        if
            order.assignee == self.core.character
            and order.item == item
            and (not order.variant or order.variant == variant)
            and order.sent < order.quantity
            and Order.open(order, at)
        then
            if matching then
                return
            end
            matching = order
        end
    end
    if not matching then
        return
    end
    local prepared = preparedOrders(self, true)
    local key = Order.key(matching.owner, matching.id)
    local previous = prepared[key]
    if previous and previous.guid == guid then
        return
    end
    local count = 0
    for _ in pairs(prepared) do
        count = count + 1
    end
    if previous or count < 32 then
        prepared[key] =
            { owner = matching.owner, id = matching.id, guid = guid, quantity = quantity, at = at }
    end
end

local function requesterOnline(core, owner)
    local member = core.roster.members[owner]
    if member and member.presence == "memberStatusOnline" then
        return true
    end
    local profiles = core.guild.remoteProfiles or {}
    local link = profiles[owner] and profiles[owner].link
    local main = link and link.direct and link.main or owner
    local primary = core.roster.members[main]
    if primary and primary.presence == "memberStatusOnline" then
        return true
    end
    for guid, profile in pairs(profiles) do
        local alt = core.roster.members[guid]
        if
            alt
            and alt.presence == "memberStatusOnline"
            and profile.link
            and profile.link.direct
            and profile.link.main == main
        then
            return true
        end
    end
    return false
end

function Readiness.check(self, at)
    local core = self.core
    local prepared = preparedOrders(self, false)
    if not prepared then
        return
    end
    local record = core.private.sessionRecord
    local bags = record and record.bags
    if type(bags) ~= "table" or not bags.complete or type(bags.observedAt) ~= "number" then
        return
    end
    if self.preparedBags ~= bags then
        self.preparedBags, self.preparedCounts = bags, {}
    end
    for key, job in pairs(prepared) do
        local order = self:get(job.owner, job.id)
        if
            not order
            or order.assignee ~= core.character
            or at - job.at > 7 * day
            or not Order.open(order, at)
            or order.sent >= order.quantity
        then
            prepared[key] = nil
        elseif bags.observedAt >= job.at then
            local itemKey = order.variant or order.item
            local available = self.preparedCounts[itemKey]
            if available == nil then
                available = 0
                for _, container in pairs(bags.containers or {}) do
                    for _, item in pairs(container.slots or {}) do
                        if item.id == order.item and item.bound == false then
                            local _, variant = Order.item(item.link)
                            if not order.variant or order.variant == variant then
                                available = available + item.count
                            end
                        end
                    end
                end
                self.preparedCounts[itemKey] = available
            end
            local online = available > 0 and requesterOnline(core, order.owner)
            if available > 0 and not job.reminded then
                job.reminded = true
                core:notify("noticeOrderPrepared", true, nil, order.id)
            end
            if online and job.online == false then
                core:notify("noticeOrderRequesterOnline", false, nil, order.id)
            end
            job.online = online
        end
    end
end
