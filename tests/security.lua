local addon, World, equal, test = ...
-- What a member with a changed client can send, and what the others keep.
local Codec, Removals, Wire = addon.CompetitionWire, addon.Removals, addon.RecordWire

local function inject(core, prefix, frames, sender, channel)
    for _, frame in ipairs(frames) do
        core:receive(prefix, core.release:encode(frame), channel or "GUILD", sender.name)
    end
end

local function setup()
    local world = World.new()
    local p = {
        organizer = world:player("Organizer", 2),
        knight = world:player("Knight", 4),
        novice = world:player("Novice", 6),
        victim = world:player("Victim", 6),
        leader = world:player("Leader", 1),
    }
    local c = {}
    for _, name in ipairs({ "organizer", "knight", "novice", "victim", "leader" }) do
        c[name] = world:connect(p[name])
    end
    world:step(8)
    return world, p, c
end

local function archive(owner, index, at)
    return Codec.archive({
        id = ("%s:%016x"):format(owner.guid, index),
        owner = owner.guid,
        competitionKind = 5,
        teams = 0,
        at = at,
        title = "Gara",
        participants = { [owner.guid] = { team = 0, won = true, attended = true } },
        prizes = { 10000, 0, 0 },
        standings = { { rank = 1, members = { owner.guid } } },
    })
end

test("a member who cannot organize races cannot award themselves Scaglie from the archive", function()
    local _, p, c = setup()
    local at = c.victim.platform:serverTime()
    inject(c.victim, Codec.prefix, archive(p.novice, 1, at), p.novice, "WHISPER")
    equal(addon.Scaglie.balance(c.victim, p.novice.guid), 0)
    equal(#c.victim.competitions:archives(), 0)
    -- The result of an organizer still arrives.
    inject(c.victim, Codec.prefix, archive(p.organizer, 1, at), p.organizer, "WHISPER")
    equal(addon.Scaglie.balance(c.victim, p.organizer.guid), 10000)
end)

test("the archive keeps a bounded number of results of one organizer", function()
    local _, p, c = setup()
    local service = c.victim.competitions
    local at, limit = c.victim.platform:serverTime(), service.archiveLimit
    c.victim.guild.competitionResults = {}
    for index = 1, limit do
        local id = ("%s:%016x"):format(p.organizer.guid, index)
        c.victim.guild.competitionResults[id] = { id = id, owner = p.organizer.guid, at = at }
    end
    inject(c.victim, Codec.prefix, archive(p.organizer, limit + 1, at), p.organizer, "WHISPER")
    equal(c.victim.guild.competitionResults[("%s:%016x"):format(p.organizer.guid, limit + 1)], nil)
    inject(c.victim, Codec.prefix, archive(p.leader, 1, at), p.leader, "WHISPER")
    assert(c.victim.guild.competitionResults[("%s:%016x"):format(p.leader.guid, 1)])
end)

test("one member cannot push the guild's deletions out of the list", function()
    local world, p, c = setup()
    local at = c.victim.platform:serverTime()
    local removals = c.victim.competitions.removals
    local deleted = p.leader.guid .. ":" .. ("a"):rep(16)
    removals:store("C", deleted, p.leader.guid, at - 1000)
    for batch = 0, 15 do
        local rows = {}
        for index = 1, Removals.batch do
            rows[index] = {
                kind = "E",
                key = ("%s:%016x"):format(p.knight.guid, batch * Removals.batch + index),
                at = at,
            }
        end
        inject(c.victim, Codec.prefix, Removals.encode(rows), p.knight)
        world:step(1)
    end
    assert(removals:has("C", deleted))
    local own = 0
    for _, row in pairs(c.victim.guild.removals) do
        own = own + (row.actor == p.knight.guid and 1 or 0)
    end
    equal(own, Removals.ownLimit)
end)

test("one member cannot fill the waiting records of races and calendar", function()
    local world, p, c = setup()
    local at = c.victim.platform:serverTime()
    local function flood(sender, first, last)
        for index = first, last do
            local row = { owner = p.leader.guid, id = ("%016x"):format(index) }
            local join = Codec.action("J", row, ("0|%d|1"):format(at))
            inject(c.victim, Codec.prefix, { join }, sender)
            local answer =
                addon.CalendarWire.action("R", row, { revision = 1, status = "C", role = "D", at = at })
            inject(c.victim, addon.CalendarWire.prefix, { answer }, sender)
        end
    end
    flood(p.novice, 1, 120)
    equal(addon.count(c.victim.competitions.early), 64)
    equal(addon.count(c.victim.calendar.pending), 100)
    flood(p.organizer, 201, 201)
    equal(addon.count(c.victim.competitions.early), 65)
    equal(addon.count(c.victim.calendar.pending), 101)
    world:step(1)
end)

test("received names and notes lose textures, colors and links", function()
    local bad = "|TInterface\\Icons\\X:400|t|cffff0000|Hitem:1|hOro|h|r"
    equal(Wire.clean(bad), "TInterface\\Icons\\X:400tcffff0000Hitem:1hOrohr")
    equal(Wire.clean("||Horo"), "Horo")
    equal(Wire.clean("Tank | cure |"), "Tank | cure |")
    equal(Wire.clean(nil), nil)
    local at = 1800000000
    local profile = assert(addon.ProfileCodec.decode(
        table.concat({
            "P|" .. at,
            ("p|1|165|10|75|%d|%s"):format(at, Wire.escape(bad)),
        }, "~"),
        at
    ))
    equal(profile.professions.values[1].name:find("|", 1, true), nil)
    local function equipment(link)
        local row = ("E|1|%d|5|%d|%s"):format(at, at, Wire.escape(link))
        local _, item = next(assert(addon.ProfileCodec.decode(row, at)).equipment)
        return item.link
    end
    local link = "|cff1eff00|Hitem:5::::::::60:::::|h[Elmo]|h|r"
    equal(equipment(link), link)
    equal(equipment(link .. "|TInterface\\Icons\\X:400|t"), nil)
    equal(equipment(link .. "|Hitem:6:|h[Altro]|h"), nil)
end)
