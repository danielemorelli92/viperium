local _, addon = ...
-- The service of the orders: what is saved of them, the registrations of the
-- artisans, who can make what, a new order. It goes on in CraftingSync,
-- CraftingActions and CraftingDelivery.
local Order, Codec = addon.Order, addon.OrderWire
local Crafting = {}
Crafting.__index = Crafting
addon.Crafting = Crafting

local integer = addon.isInteger
local maxID = 4294967295
local day = 86400
local maxActive = 16
Crafting.maxActive = maxActive

function Crafting.new(core)
    return setmetatable({
        core = core,
        pending = {},
        claims = {},
        publicClaims = {},
        replies = {},
        served = {},
        queries = {},
        retries = {},
        outcomes = {},
        catalogueRevision = 0,
        deliveries = addon.DeliveryObservations.new(core),
    }, Crafting)
end

function Crafting:reset()
    self.transport, self.pingAt, self.registerAt, self.maintenanceAt = nil, nil, nil, nil
    self.probeAt = nil
    self.pending, self.claims, self.replies, self.queries, self.retries = {}, {}, {}, {}, {}
    self.outcomes, self.nextCompaction, self.reconcileAt = {}, nil, nil
    self.publicClaims, self.served, self.sharedAt = {}, {}, nil
    self.audit, self.auditReplies = nil, nil
    self.preparedBags, self.preparedCounts = nil, nil
    self.deliveries = addon.DeliveryObservations.new(self.core)
end

function Crafting:start(now)
    if not self.transport and now >= (self.registerAt or 0) then
        if self.core.platform:register(Codec.prefix) then
            self.transport = addon.OrderTransport.new(self.core, self)
            local data = self:data(false)
            if data then
                data.intents = data.intents or {}
                self.pending = data.intents[self.core.character] or {}
                self:touch()
                -- Who was away when they were made refuses the claims of this
                -- artisan until it knows them.
                local registrations = self:registrationPackets()
                if #registrations > 0 then
                    self.transport:enqueue(registrations)
                end
            else
                self.probeAt = now + self.core.platform:probeDelay()
            end
        else
            self.registerAt = now + 30
        end
    end
end

-- Shared records and locally addressed personal copies have distinct keys.
-- Switching characters on an installation never changes personal visibility.
function Crafting:data(create)
    local guild = self.core.guild
    if not guild then
        return nil
    end
    if type(guild.crafting) ~= "table" and create then
        guild.crafting = { shared = {}, personal = {}, artisans = {}, intents = {} }
    end
    return guild.crafting
end

function Crafting:personal(data, create)
    local guid = self.core.character
    if not data.personal[guid] and create then
        data.personal[guid] = {}
    end
    return data.personal[guid]
end

function Crafting:closedOrders(data, personal, create)
    if not personal then
        if create then
            data.closed = data.closed or {}
        end
        return data.closed
    end
    local guid = self.core.character
    if create then
        data.closedPersonal = data.closedPersonal or {}
        data.closedPersonal[guid] = data.closedPersonal[guid] or {}
    end
    return data.closedPersonal and data.closedPersonal[guid]
end

function Crafting:compact(data, storage, personal, at)
    for key, order in pairs(storage or {}) do
        if not self.pending[key] and Order.canArchive(order, at) then
            addon.Finalizations.order(self.core, order)
            self:closedOrders(data, personal, true)[key] = {
                owner = order.owner,
                artisan = order.assignee,
                at = order.changed,
                state = Order.state(order, at),
                history = order.owner == self.core.character and order.history or nil,
                auditHistory = order.owner == self.core.character and order.auditHistory or nil,
            }
            storage[key] = nil
            self.listCache = nil
        end
    end
end

function Crafting:get(owner, id)
    local data = self:data(false)
    local key = Order.key(owner, id)
    local personal = data and self:personal(data, false)
    return data and (data.shared[key] or (personal and personal[key]))
end

-- The archive with the closed copy of an order.
function Crafting:archiveOf(data, key)
    for _, personal in ipairs({ true, false }) do
        local archive = self:closedOrders(data, personal, false)
        if archive and archive[key] then
            return archive
        end
    end
end

-- An archived order stays closed, but for the one that had expired and that its
-- customer has extended since.
local function extended(closed, order, at)
    return closed.state == "expired" and at and order.changed > closed.at and Order.open(order, at)
end

function Crafting:save(order)
    local data = self:data(true)
    local key = Order.key(order.owner, order.id)
    local personal = self:personal(data, order.target ~= nil)
    local storage = order.target and personal or data.shared
    local archive = self:archiveOf(data, key)
    if archive and not extended(archive[key], order, self.core.platform:serverTime()) then
        return false
    end
    if not storage[key] then
        local total = 0
        for _ in pairs(storage) do
            total = total + 1
        end
        if total >= 1024 then
            local at = self.core.platform:serverTime()
            if at then
                self:compact(data, storage, order.target ~= nil, at)
                total = 0
                for _ in pairs(storage) do
                    total = total + 1
                end
            end
            if total >= 1024 then
                return false
            end
        end
    end
    storage[key] = order
    self.listCache = nil
    if archive then
        archive[key] = nil
    end
    if not order.target and personal then
        personal[key] = nil
    end
    return true
end

function Crafting:publish(order, recipient)
    local key = not recipient and order.id or nil
    if order.target then
        recipient = order.target
    end
    if self.transport then
        return self.transport:enqueue(Codec.fragments(order), recipient, key)
    end
end

function Crafting:touch()
    local now = self.core.platform:time()
    if now and self.transport and now >= (self.pingAt or 0) and self.transport:enqueue({ "H" }) then
        self.pingAt = now + 60
    end
end

function Crafting:registered(guid, profession)
    local data = self:data(false)
    local rows = data and data.artisans[guid]
    return rows and rows[profession] and rows[profession].active or false
end

function Crafting:invalidateCatalogue()
    self.catalogueRevision = self.catalogueRevision + 1
end

function Crafting:acceptRegistration(guid, profession, revision, active)
    local data = self:data(true)
    local rows = data.artisans[guid]
    if not rows then
        rows = {}
        data.artisans[guid] = rows
    end
    local previous = rows[profession]
    if not previous then
        local count = 0
        for _ in pairs(rows) do
            count = count + 1
        end
        if count >= 32 then
            return
        end
    end
    if not previous or revision > previous.revision then
        rows[profession] = { revision = revision, active = active }
        self:invalidateCatalogue()
        self.core.upgrades:dirty()
        if active and guid ~= self.core.character then
            self.core.profiles:invalidateRemote(guid, revision)
        end
    end
end

-- The revision of a registration is its date.
local function laterRevision(core, row)
    return math.max(core.platform:serverTime() or 0, (row and row.revision or 0) + 1)
end

--- The recipes of a profession changed: who is online hears it from the profile,
--- who is not from the newer date of the registration, asked for at every login.
function Crafting:renewRegistration(profession)
    local data, guid = self:data(false), self.core.character
    local row = data and data.artisans[guid] and data.artisans[guid][profession]
    if row and row.active then
        self:acceptRegistration(guid, profession, laterRevision(self.core, row), true)
    end
end

function Crafting:setRegistration(profession, active)
    local core = self.core
    if not integer(profession, 1, maxID) or not core:verified() then
        return "unavailable"
    end
    local profile = core.profiles:localProfile(core.character)
    local found = false
    for _, row in ipairs((profile and profile.professions and profile.professions.values) or {}) do
        if row.id == profession then
            found = true
            break
        end
    end
    if active and not found then
        return "craftNoProfession"
    end
    local data = self:data(true)
    local rows = data.artisans[core.character]
    local previous = rows and rows[profession]
    if previous and previous.active == active then
        return "craftSaved"
    end
    local revision = laterRevision(core, previous)
    self:acceptRegistration(core.character, profession, revision, active)
    if self.transport then
        self.transport:enqueue(
            { table.concat({ "R", profession, revision, active and 1 or 0 }, "|") },
            nil,
            "R/" .. profession
        )
    end
    return "craftSaved"
end

function Crafting:eligible(guid, order, profile)
    local data = self:data(false)
    if not (data and data.artisans[guid]) then
        return false
    end
    profile = profile or self.core.profiles:memberProfile(guid)
    local recipes = profile and profile.recipes
    for _, skill in ipairs((profile and profile.professions and profile.professions.values) or {}) do
        local profession = skill.id
        if
            (order.profession == 0 or order.profession == profession)
            and self:registered(guid, profession)
            and Order.offerMatches(
                recipes and recipes[profession],
                order.recipe,
                order.item,
                order.service,
                profession
            )
        then
            return true
        end
    end
    return false
end

function Crafting:hasSupplier(order)
    local core, data = self.core, self:data(false)
    for guid in pairs(data and data.artisans or {}) do
        if guid ~= core.character and core.roster.members[guid] and self:eligible(guid, order) then
            return true
        end
    end
    return false
end

local function plain(text, limit)
    return type(text) == "string" and #text <= limit and not text:find("%c")
end

-- What the form asks, and for how long; nil when a field is not valid.
local function readInput(input)
    local wanted = {
        target = input.target,
        service = input.service == true or nil,
        profession = input.profession or 0,
        recipe = input.recipe or 0,
        quantity = input.quantity,
        method = input.method,
        reason = input.reason,
        notes = input.notes,
        materials = Order.materials(input.materials or ""),
    }
    if wanted.service then
        -- A service has no output item and is always delivered in person.
        wanted.item, wanted.method = 0, 1
        if
            wanted.recipe == 0
            or wanted.profession ~= Order.serviceProfession
            or (input.item and input.item ~= "")
        then
            return nil
        end
    else
        wanted.item, wanted.variant = Order.item(input.item)
    end
    local duration = Order.durations[input.duration]
    if
        integer(wanted.profession, 0, maxID)
        and integer(wanted.recipe, 0, maxID)
        and wanted.item
        and integer(wanted.quantity, 1, Order.maxQuantity)
        and integer(wanted.method, 0, 2)
        and duration
        and plain(wanted.reason, 60)
        and plain(wanted.notes, 100)
        and wanted.materials
    then
        return wanted, duration
    end
end

-- Why such an order can not be made now, or nil.
local function refusal(self, wanted, now)
    local core, target = self.core, wanted.target
    if not self.transport then
        return "unavailable"
    elseif
        target
        and (target == core.character or not core.roster.members[target] or not self:eligible(target, wanted))
    then
        return "craftIneligible"
    elseif
        not wanted.service
        and not addon.DeliveryReader.transferable(core.platform, wanted.variant or wanted.item)
    then
        return "craftTransferUnknown"
    elseif not target and not self:hasSupplier(wanted) then
        return "craftIneligible"
    end
    for _, existing in ipairs(self:list()) do
        if existing.owner == core.character and now - existing.created < 10 then
            return "craftCreateCooldown"
        end
    end
    return self:activeCount(now) >= maxActive and "craftLimit" or nil
end

function Crafting:create(input)
    local core = self.core
    local now = core.platform:serverTime()
    if not now or not core:verified() then
        return nil, "unavailable"
    end
    local order, duration = readInput(input)
    if not order then
        return nil, "craftInvalid"
    end
    local refused = refusal(self, order, now)
    if refused then
        return nil, refused
    end
    local id = core.platform:nonce(core.character .. ":order")
    if self:get(core.character, id) then
        return nil, "craftRetry"
    end
    order.owner, order.id = core.character, id
    order.revision, order.generation, order.status = 1, 0, "open"
    order.created, order.changed, order.expires = now, now, now + duration
    order.sent, order.received = 0, 0
    if not self.transport.outbox:canEnqueue() then
        return nil, "syncQueueFull"
    end
    if not Codec.fragments(order) or not self:save(order) then
        return nil, "craftLimit"
    end
    self:publish(order)
    if addon.DebugLog then
        addon.DebugLog.event("order_created")
    end
    return order, "craftSaved"
end

function Crafting:activeCount(now)
    local active = 0
    for _, existing in ipairs(self:list()) do
        if existing.owner == self.core.character and Order.open(existing, now) then
            active = active + 1
        end
    end
    return active
end

function Crafting:list()
    local data = self.core:verified() and self:data(false)
    if data and self.listCache and self.listRoster == self.core.roster and self.listData == data then
        return self.listCache
    end
    local orders = {}
    if data then
        for _, storage in ipairs({ data.shared, self:personal(data, false) or {} }) do
            for _, order in pairs(storage) do
                if self.core.roster.members[order.owner] then
                    orders[#orders + 1] = order
                end
            end
        end
    end
    table.sort(orders, function(a, b)
        if a.created == b.created then
            return Order.key(a.owner, a.id) < Order.key(b.owner, b.id)
        end
        return a.created > b.created
    end)
    self.listCache, self.listRoster, self.listData = orders, self.core.roster, data
    return orders
end

function Crafting:maintain(now)
    if not self.transport or now < (self.maintenanceAt or 0) then
        return
    end
    self.maintenanceAt = now + 2
    local server = self.core.platform:serverTime()
    if not server then
        return
    end
    self.deliveries:advanceMaterials(server)
    if now >= (self.reconcileAt or 0) then
        self.reconcileAt = now + (next(self.claims) and 2 or 15)
        addon.OrderLifecycle.reconcile(self, server)
        addon.OrderReadiness.check(self, server)
        self:checkCompatibility(server)
    end
    if now >= (self.nextCompaction or 0) then
        self.nextCompaction = now + 600
        local data = self:data(false)
        if data then
            self:compact(data, data.shared, false, server)
            self:compact(data, self:personal(data, false), true, server)
        end
    end
    for key, entry in pairs(self.outcomes) do
        if now >= entry.expires then
            self.outcomes[key] = nil
        end
    end
    for key, job in pairs(self.pending) do
        local order = self:get(job.owner, job.id)
        if
            not order
            or not self.core.roster.members[job.owner]
            or (job.evidence and server - job.at > 7 * day)
            or (job.action == "claim" and server - job.at >= day)
            or (
                not job.evidence
                and (
                    job.revision ~= order.revision
                    or (not Order.open(order, server) and job.action ~= "returned" and job.action ~= "sent")
                    or (job.action == "sent" and server - job.at > 7 * 86400)
                )
            )
        then
            self.pending[key], self.retries[key] = nil, nil
        elseif now >= (self.retries[key] or 0) then
            self.retries[key] = now + 12
            local member = self.core.roster.members[job.owner]
            if member.presence ~= "memberStatusOffline" then
                self.transport:enqueue({ job.packet }, job.owner)
            end
            if job.action == "claim" and not order.target and server >= (job.nextPublicAt or 0) then
                if self.transport:enqueue({ "T|" .. job.owner .. "|" .. job.packet }) then
                    job.nextPublicAt = server + (member.presence == "memberStatusOffline" and 120 or 60)
                end
            end
        end
    end
end

function Crafting:tick(now, canSend)
    if self.probeAt and now >= self.probeAt then
        self.probeAt = nil
        self:touch()
    end
    self:maintain(now)
    return self.transport and self.transport:tick(now, canSend)
end

function Crafting:observe(event, first, second)
    self.deliveries:observe(event, first, second)
end

function Crafting:availableCount()
    local now, count = self.core.platform:serverTime(), 0
    local profile = self.core.profiles:localProfile(self.core.character)
    if not profile then
        return 0
    end
    for _, order in ipairs(self:list()) do
        if
            order.owner ~= self.core.character
            and Order.state(order, now) == "open"
            and not self:publicClaim(order, now)
            and self:eligible(self.core.character, order, profile)
        then
            count = count + 1
        end
    end
    return count
end

function Crafting:isArtisan(guid)
    local data = self:data(false)
    for _, registration in pairs((data and data.artisans[guid]) or {}) do
        if registration.active then
            return true
        end
    end
    return false
end

function Crafting:hasArtisanRecipes(guid)
    local profile = self.core.profiles:memberProfile(guid)
    for profession, group in pairs((profile and profile.recipes) or {}) do
        if self:registered(guid, profession) then
            for _, recipe in pairs(group.values) do
                if recipe.output and recipe.output.item or Order.serviceRecipe(recipe, profession) then
                    return true
                end
            end
        end
    end
    return false
end

-- The name of the recipe of an order in the profile that a member shared.
local function sharedName(core, guid, order)
    local profile = guid and core.profiles:memberProfile(guid)
    local group = profile and profile.recipes and profile.recipes[order.profession]
    local entry = group and group.values and group.values[order.recipe]
    return entry and addon.Profile.validText(entry.name, 160) and entry.name or nil
end

-- A service order stores no item, so its title comes from the recipe name
-- an involved artisan shared, then from the client spell name.
function Crafting:recipeName(order)
    local core = self.core
    local name = sharedName(core, order.assignee, order)
        or sharedName(core, order.target, order)
        or sharedName(core, core.character, order)
    if name then
        return name
    end
    local data = self:data(false)
    for guid in pairs(data and data.artisans or {}) do
        name = sharedName(core, guid, order)
        if name then
            return name
        end
    end
    local spells = core.platform.api.C_Spell
    name = spells and core.platform:read(spells.GetSpellName, order.recipe)
    return addon.Profile.validText(name, 160) and name or nil
end

-- Coherent evidence that an artisan can no longer fulfil an order: their
-- own profile retired the order's profession after it had been observed and
-- the current profession list no longer contains it. A recipe is never
-- forgotten without its profession, so a missing recipe alone proves nothing.
function Crafting:lostProfession(guid, profession, profile)
    profile = profile or self.core.profiles:memberProfile(guid)
    local retired = profile and profile.retiredProfessions and profile.retiredProfessions[profession]
    if not retired or profession == 0 then
        return false
    end
    for _, skill in ipairs((profile.professions and profile.professions.values) or {}) do
        if skill.id == profession then
            return false
        end
    end
    return true
end

-- The artisan who holds or is asked for an open order.
local function responsibleArtisan(order)
    return order.assignee or order.target
end

function Crafting:incompatible(order, now)
    local guid = responsibleArtisan(order)
    return guid ~= nil
        and Order.open(order, now or self.core.platform:serverTime())
        and self:lostProfession(guid, order.profession)
end

-- An artisan who loses a profession loses its registration, and orders they
-- hold for it return to open through the ordinary release intent, which the
-- issuer applies and publishes. Delivered materials stay recorded with the
-- artisan as for any release. An order with a recorded shipment or receipt
-- cannot be released and keeps the "Incompatibile" flag. The artisan is told
-- once per lost profession; the marker survives a relog.
function Crafting:checkCompatibility(now)
    local core = self.core
    local data = self:data(false)
    local guid = core.character
    local profile = data and core.profiles:localProfile(guid)
    if not profile or not now then
        return
    end
    local lost = {}
    for profession, registration in pairs(data.artisans[guid] or {}) do
        if registration.active and self:lostProfession(guid, profession, profile) then
            lost[profession] = profile.retiredProfessions[profession]
            self:setRegistration(profession, false)
        end
    end
    for _, order in ipairs(self:list()) do
        if responsibleArtisan(order) == guid and Order.open(order, now) then
            local retired = self:lostProfession(guid, order.profession, profile)
                and profile.retiredProfessions[order.profession]
            if retired then
                lost[order.profession] = retired
                if
                    order.assignee == guid
                    and not self.pending[Order.key(order.owner, order.id)]
                    and Order.canApply(order, guid, "release", { quantity = 0, row = 0 }, now)
                then
                    self:act(order, "release")
                end
            end
        end
    end
    data.incompatible = data.incompatible or {}
    local noticed = data.incompatible[guid] or {}
    data.incompatible[guid] = noticed
    for profession, at in pairs(lost) do
        if noticed[profession] ~= at then
            noticed[profession] = at
            local key = "lost/" .. profession
            core:notify("noticeArtisanIncompatible", false, nil, key, "crafting", nil, at)
        end
    end
    for profession in pairs(noticed) do
        if not lost[profession] then
            noticed[profession] = nil
        end
    end
end
