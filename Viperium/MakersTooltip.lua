local _, addon = ...
-- The line on an item of the game: who in the guild can make it. It is read from the
-- recipes that members already share, a slice at a time, and again only when they
-- change. The client draws a tooltip again several times a second: here it only
-- looks the item up.
local L, Theme, Widgets = addon.L, addon.Theme, addon.Widgets
local colors = Theme.colors
local Makers = {}
Makers.__index = Makers
addon.MakersTooltip = Makers

-- Names at most, recipes read in one step, seconds between two readings: at the
-- login the profiles come one after the other.
local most, slice, rest = 3, 400, 20

function Makers.new(core)
    return setmetatable({ core = core }, Makers)
end

local function enabled(core)
    return not addon.releaseBlocked and core:ready() and core.settings.makersRow ~= false
end

-- { item = { guid, ... } }.
local function collect(core)
    local found, left = {}, slice
    for _, member in ipairs(core.roster.namedMembers) do
        local guid = member.guid
        local profile = core.profiles:memberProfile(guid)
        for _, group in pairs(profile and profile.recipes or {}) do
            for _, recipe in pairs(group.values) do
                local item = recipe.output and addon.Profile.id(recipe.output.item)
                local list = item and (found[item] or {})
                -- Two recipes may make the same thing.
                if item and list[#list] ~= guid then
                    list[#list + 1], found[item] = guid, list
                end
                left = left - 1
                if left <= 0 then
                    left = slice
                    coroutine.yield()
                end
            end
        end
    end
    return found
end

--- Goes on with a reading; called at every beat of the addon.
function Makers:step()
    local scan = self.scan
    if not scan then
        return
    end
    local core = self.core
    if not core:ready() or scan.character ~= core.character then
        self.scan = nil
        return
    end
    local ok, found = coroutine.resume(scan.thread, core)
    if not ok then
        self.scan = nil
        error(found, 0)
    elseif coroutine.status(scan.thread) == "dead" then
        self.scan, self.found = nil, found
        self.revision, self.character, self.at = scan.revision, scan.character, core.platform:time() or 0
    end
end

-- Begins a new reading when there is something new; what was read stays until then.
function Makers:freshen()
    local core = self.core
    if self.character ~= core.character then
        self.found = nil
    end
    local revision, now = core.crafting.catalogueRevision, core.platform:time() or 0
    if self.scan or self.found and (self.revision == revision or now - self.at < rest) then
        return
    end
    self.scan = { thread = coroutine.create(collect), revision = revision, character = core.character }
end

--- Who makes an item, who is online first: { name, online } each. The player is the
--- first of all.
function Makers:of(id)
    local core, rows = self.core, {}
    for _, guid in ipairs(self.found and self.found[id] or {}) do
        local member = core.roster.members[guid]
        if member then
            local own = guid == core.character
            rows[#rows + 1] = {
                own = own,
                online = own or member.presence ~= "memberStatusOffline",
                name = own and L.makersRow.you or Widgets.memberName(member),
            }
        end
    end
    table.sort(rows, function(a, b)
        if a.own ~= b.own then
            return a.own
        elseif a.online ~= b.online then
            return a.online
        end
        return a.name < b.name
    end)
    return rows
end

function Makers:text(id)
    local rows, names = self:of(id), {}
    for index = 1, math.min(most, #rows) do
        local row = rows[index]
        names[index] = Theme.colored(row.name, row.online and colors.successText or colors.muted)
    end
    if #names == 0 then
        return nil
    end
    local text = table.concat(names, ", ")
    local left = #rows - most
    return left > 0 and L.makersRow.more[left == 1 and 1 or 2]:format(text, left) or text, #rows
end

function Makers:describe(tooltip, id)
    local core = self.core
    if not enabled(core) then
        return
    end
    self:freshen()
    local text, count = self:text(id)
    if text then
        local gold, white = colors.goldTitle, colors.text
        tooltip:AddDoubleLine(
            count == 1 and L.makersRow.one or L.makersRow.many,
            text,
            gold[1],
            gold[2],
            gold[3],
            white[1],
            white[2],
            white[3]
        )
    end
end
