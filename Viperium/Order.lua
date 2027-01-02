local _, addon = ...
-- The rules of an order: its states, who may do what to it and when, what is
-- received, handed over and given back, and the record of it all. No client calls.
local Order = {}
addon.Order = Order

Order.durations = { 43200, 86400, 259200, 604800, 1209600, 1814400 }
Order.defaultDuration = #Order.durations
Order.maxQuantity = 65535
Order.maxMaterials = 8
-- Only Enchanting (skill line 333) offers services. Other tradeskill entries
-- without an output item (Cooking's Basic Campfire places a world object) are
-- not orderable at all.
Order.serviceProfession = 333
Order.actions = {
    claim = true,
    confirm = true,
    release = true,
    extend = true,
    method = true,
    cancel = true,
    moderate = true,
    public = true,
    wait = true,
    work = true,
    sent = true,
    receive = true,
    material = true,
    refund = true,
    returned = true,
}

local integer = addon.isInteger

function Order.key(owner, id)
    return owner .. "/" .. id
end

function Order.item(value)
    if type(value) ~= "string" then
        return nil
    end
    -- The link of a crafted item carries the GUID of who made it: it says
    -- nothing about the item.
    if value:find(":Player-", 1, true) then
        value = value:gsub(":Player%-%d+%-%x+", ":")
    end
    local variant = value:match("|H(item:[%d:%-]+)|h") or value:match("^(item:[%d:%-]+)$")
    if variant then
        -- Level and specialization (9th and 10th field) are those of who writes the link.
        variant = variant:gsub("^(item:%d+:[^:]*:[^:]*:[^:]*:[^:]*:[^:]*:[^:]*:[^:]*:)%d*(:?)%d*", "%1%2")
    end
    if variant and #variant > 120 then
        return nil
    end
    local id = tonumber(variant and variant:match("^item:(%d+)[:]?") or value:match("^%d+$"))
    if integer(id, 1, 4294967295) then
        return id, variant
    end
end

function Order.materials(text)
    local rows, seen = {}, {}
    if text == "" then
        return rows
    end
    for entry in (text .. ","):gmatch("([^,]*),") do
        local item, needed, promised = entry:match("^%s*(%d+):(%d+):(%d+)%s*$")
        item, needed, promised = tonumber(item), tonumber(needed), tonumber(promised)
        if
            #rows == Order.maxMaterials
            or not integer(item, 1, 4294967295)
            or not integer(needed, 1, Order.maxQuantity)
            or not integer(promised, 0, needed)
            or seen[item]
        then
            return nil
        end
        seen[item] = true
        rows[#rows + 1] = { item = item, needed = needed, promised = promised, received = 0, returned = 0 }
    end
    return rows
end

function Order.recipeMaterials(output, quantity)
    local totals, ids = {}, {}
    local partial = not output.materials or output.minimum ~= output.maximum or output.minimum < 1
    local batches = math.ceil(quantity / math.max(1, output.minimum))
    for _, ingredient in ipairs(output.materials or {}) do
        local option = #ingredient.options == 1 and ingredient.options[1]
        if option and not option.currency then
            local id = option.id
            if not totals[id] then
                ids[#ids + 1] = id
            end
            totals[id] = (totals[id] or 0) + ingredient.quantity * batches
        else
            partial = true
        end
    end
    local fields = {}
    for _, id in ipairs(ids) do
        if #fields >= Order.maxMaterials or totals[id] > Order.maxQuantity then
            partial = true
        else
            fields[#fields + 1] = ("%d:%d:0"):format(id, totals[id])
        end
    end
    return table.concat(fields, ", "), partial
end

function Order.workUntil(order)
    return math.max(order.expires, order.reservedAt and order.reservedAt + 86400 or order.expires)
end

-- Services (enchants applied in person) have no item to ship. They are
-- delivered by trade and complete only on the requester's confirmation.
-- Remote profiles do not carry the recipe type, so an Enchanting recipe with
-- a readable schematic and no output item counts as an enchant.
function Order.serviceRecipe(entry, profession)
    local output = type(entry) == "table" and entry.output
    return profession == Order.serviceProfession
            and type(output) == "table"
            and not addon.Profile.id(output.item)
            and (output.enchant == true or integer(output.maximum, 1, 65535))
        or false
end

-- Evidence sources each order kind accepts: mail never carries a service and a
-- trade enchant slot never carries an item.
function Order.sourceAllowed(order, source)
    if source == nil or source == "manual" or source == "expiry" then
        return true
    end
    if order.service then
        return source == "enchant"
    end
    return source ~= "enchant"
end

function Order.state(order, now)
    if order.status == "completed" or order.status == "cancelled" then
        return order.status
    elseif not order.service and order.method ~= 1 and order.sent == order.quantity then
        return "completed"
    elseif now and now >= Order.workUntil(order) then
        return "expired"
    elseif order.received > 0 then
        return "partial"
    elseif order.sent > 0 then
        return "shipped"
    end
    return order.status
end

function Order.revivable(order, now)
    return Order.state(order, now) == "expired"
end

function Order.open(order, now)
    local state = Order.state(order, now)
    return state ~= "cancelled" and state ~= "completed" and state ~= "expired"
end

function Order.boardVisible(order, viewer, now)
    local state = Order.state(order, now)
    local involved = viewer == order.owner or viewer == order.assignee or viewer == order.materialHolder
    if state == "completed" then
        return involved and (not now or now - order.changed < 86400)
    elseif state == "cancelled" or state == "expired" then
        return involved
    end
    return true
end

--- What the artisan holds of a material: what arrived and was not given back.
function Order.held(material)
    return material.received - material.returned
end

function Order.materialBalance(order)
    local pending = 0
    for _, material in ipairs(order.materials) do
        pending = pending + Order.held(material)
    end
    return pending
end

-- Nothing of the order is still in the hands, or in the mail, of somebody else.
local function settled(order, at)
    return (order.sent <= order.received or Order.state(order, at) == "completed")
        and Order.materialBalance(order) == 0
end

function Order.canArchive(order, at)
    return integer(order.changed, 1, at - 30 * 86400) and not Order.open(order, at) and settled(order, at)
end

--- A cancelled order leaves the lists after three days, unless something is still
--- to be given back. It stays in the data, and in the register.
function Order.faded(order, now)
    return order.status == "cancelled" and now - order.changed >= 3 * 86400 and settled(order, now)
end

--- Who may find an order in the register, for whom has the register: the public
--- ones all, a direct one only who asked for it and its artisan.
function Order.recorded(order, viewer)
    return not order.target
        or viewer == order.owner
        or viewer == order.target
        or viewer == order.assignee
        or viewer == order.materialHolder
end

function Order.offerMatches(group, recipe, item, service, profession)
    if not group or not group.values then
        return false
    end
    if service then
        return recipe ~= 0 and Order.serviceRecipe(group.values[recipe], profession)
    end
    if recipe ~= 0 then
        local entry = group.values[recipe]
        return entry and entry.output and entry.output.item == item or false
    end
    for _, entry in pairs(group.values) do
        if entry.output and entry.output.item == item then
            return true
        end
    end
    return false
end

function Order.receivable(order, now)
    return order.assignee
        and (Order.open(order, now) or order.status ~= "cancelled" and order.sent > order.received)
end

-- The issuer applies participant intents to one revision at a time.
-- Receiver-authored confirmations are explicit manual evidence.
function Order.apply(order, actor, action, argument, now, canModerate, reportedAt)
    local owner = actor == order.owner
    local artisan = actor == order.assignee
    local manager = owner or (not order.target and canModerate)
    -- The issuer may revive an expired order; completed or cancelled orders stay closed.
    local revive = action == "extend" and owner and Order.revivable(order, now)
    if not Order.sourceAllowed(order, argument.source) then
        return false
    end
    if not revive and not Order.open(order, now) then
        local lateShipment = action == "sent"
            and Order.state(order, now) == "expired"
            and integer(reportedAt, math.max(order.created, now - 7 * 86400), Order.workUntil(order) - 1)
        local recordedAfterReceipt = action == "sent"
            and order.status == "completed"
            and argument.source == "mail"
        if
            not lateShipment
            and not recordedAfterReceipt
            and action ~= "refund"
            and action ~= "returned"
            and action ~= "receive"
        then
            return false
        end
    end
    local quantity = argument.quantity
    local material = order.materials[argument.row]
    local count = integer(quantity, 1, Order.maxQuantity)
    if
        action == "confirm"
        and owner
        and order.status == "open"
        and argument.candidate
        and Order.materialBalance(order) == 0
    then
        order.assignee = argument.candidate
        order.generation = order.generation + 1
        order.status = "assigned"
    elseif action == "release" and artisan and order.sent == 0 and order.received == 0 then
        order.assignee, order.status = nil, "open"
    elseif action == "extend" and manager and Order.durations[quantity] then
        local expires = now + Order.durations[quantity]
        if expires <= order.expires then
            return false
        end
        order.expires = expires
    elseif
        action == "method"
        and manager
        and not order.service
        and integer(quantity, 0, 2)
        and quantity ~= order.method
        and order.sent == 0
        and order.received == 0
    then
        order.method = quantity
    elseif action == "cancel" and owner or action == "moderate" and not order.target and canModerate then
        order.status = "cancelled"
    elseif action == "public" and owner and order.target and order.status == "open" then
        order.target = nil
    elseif action == "wait" and artisan and order.sent == 0 and order.received == 0 then
        order.status = "materials"
    elseif action == "work" and artisan and order.sent == 0 and order.received == 0 then
        order.status = "working"
    elseif action == "sent" and artisan and count and quantity <= order.quantity - order.sent then
        order.sent = order.sent + quantity
    elseif
        action == "receive"
        and owner
        and Order.receivable(order, now)
        and count
        and quantity <= order.quantity - order.received
        and (Order.open(order, now) or quantity <= order.sent - order.received)
    then
        order.received = order.received + quantity
        if order.received == order.quantity then
            order.status = "completed"
        end
    elseif
        action == "material"
        and artisan
        and material
        and count
        and quantity <= material.needed - Order.held(material)
        and material.received + quantity <= Order.maxQuantity
    then
        material.received = material.received + quantity
        order.materialHolder = actor
    elseif
        action == "refund"
        and owner
        and order.materialHolder
        and material
        and count
        and quantity <= Order.held(material)
    then
        material.returned = material.returned + quantity
    elseif
        action == "returned"
        and artisan
        and count
        and quantity <= order.sent - math.min(order.received, order.sent)
    then
        order.sent = order.sent - quantity
    else
        return false
    end
    order.revision = order.revision + 1
    order.changed = now
    order.lastAction = action
    return true
end

function Order.canApply(order, actor, action, argument, now, canModerate)
    local candidate = {}
    for key, value in pairs(order) do
        candidate[key] = value
    end
    candidate.materials = {}
    for index, row in ipairs(order.materials) do
        if index == argument.row then
            local copy = {}
            for key, value in pairs(row) do
                copy[key] = value
            end
            candidate.materials[index] = copy
        else
            candidate.materials[index] = row
        end
    end
    return Order.apply(candidate, actor, action, argument, now, canModerate)
end

local evidenceSources = {
    sent = { mail = true, enchant = true },
    receive = { trade = true, mail = true, enchant = true },
    material = { trade = true, mail = true },
    refund = { trade = true, mail = true },
    returned = { ["return"] = true },
}
local historyActions = {
    confirm = true,
    release = true,
    extend = true,
    method = true,
    cancel = true,
    moderate = true,
    public = true,
    wait = true,
    work = true,
}

function Order.acceptsHistory(action, source)
    if source == "manual" then
        return evidenceSources[action] ~= nil or historyActions[action] == true
    end
    return Order.acceptsEvidence(action, source) or (action == "release" and source == "expiry")
end

function Order.acceptsEvidence(action, source)
    return evidenceSources[action] and evidenceSources[action][source] == true
end

function Order.findEvidence(order, actor, token)
    for _, entry in ipairs(order.history or {}) do
        if entry.token == token and entry.actor == actor then
            return entry
        end
    end
end

function Order.recordDelivery(order, actor, action, argument, reportedAt)
    local source = argument.source or "manual"
    if not Order.acceptsHistory(action, source) then
        return
    end
    local journal = historyActions[action] and action ~= "moderate" and "auditHistory" or "history"
    local rows = order[journal] or {}
    order[journal] = rows
    if #rows >= 64 then
        table.remove(rows, 1)
    end
    rows[#rows + 1] = {
        actor = actor,
        action = action,
        row = argument.row,
        quantity = argument.quantity,
        source = source,
        token = argument.token,
        at = order.changed,
        reportedAt = reportedAt,
        revision = order.revision,
        shared = order.target == nil,
    }
end

function Order.auditRows(order)
    local rows = {}
    for _, journal in ipairs({ order.history or {}, order.auditHistory or {} }) do
        for _, row in ipairs(journal) do
            rows[#rows + 1] = row
        end
    end
    table.sort(rows, function(a, b)
        return a.revision < b.revision
    end)
    return rows
end
