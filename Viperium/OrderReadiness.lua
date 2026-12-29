local _, addon = ...
-- For the artisan: the objects made for an order are in the bags, and who asked for
-- them is online.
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
        previous = previous and previous.generation == matching.generation and previous or nil
        prepared[key] = {
            owner = matching.owner,
            id = matching.id,
            guid = guid,
            quantity = quantity,
            at = at,
            generation = matching.generation,
            reminded = previous and previous.reminded,
            online = previous and previous.online,
        }
    end
end

local function onlineMainCharacters(core)
    local online = {}
    local profiles = core.guild.remoteProfiles or {}
    for guid, member in pairs(core.roster.members) do
        if member.presence == "memberStatusOnline" then
            online[guid] = true
            local link = profiles[guid] and profiles[guid].link
            if link and link.direct and link.main and core.roster.members[link.main] then
                online[link.main] = true
            end
        end
    end
    return online
end

function Readiness.check(self, at)
    local core = self.core
    local prepared = preparedOrders(self, false)
    if not prepared or not next(prepared) or core.private.due.bags then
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
    local online
    local profiles = core.guild.remoteProfiles or {}
    for key, job in pairs(prepared) do
        local order = self:get(job.owner, job.id)
        if
            not order
            or order.assignee ~= core.character
            or (job.generation and job.generation ~= order.generation)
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
            local reachable = false
            if available > 0 then
                online = online or onlineMainCharacters(core)
                local link = profiles[order.owner] and profiles[order.owner].link
                local main = link and link.direct and link.main
                reachable = online[order.owner] == true or (main and online[main] == true) or false
            end
            if available > 0 and not job.reminded then
                job.reminded = true
                core:notify("noticeOrderPrepared", true, nil, order.id)
            end
            if reachable and job.online == false then
                core:notify("noticeOrderRequesterOnline", false, nil, order.id)
            end
            job.online = reachable
        end
    end
end
