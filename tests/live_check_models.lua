local addon, test = ...

local at = 1800000000
local owner, artisan = "Player-1-A", "Player-1-B"
local id = "1234567890abcdef"

local function verify(condition)
    assert(condition)
end

local function unpackFrames(frames, maxParts, decode)
    local parts = {}
    local expected
    for _, packet in ipairs(frames) do
        verify(addon.RecordWire.packet(packet))
        local digest, index, total, part = addon.RecordWire.fragment(packet, maxParts)
        verify(digest and total == #frames and not parts[index] and (not expected or expected == digest))
        expected, parts[index] = digest, part
    end
    local body = table.concat(parts)
    verify(addon.sha256(body):sub(1, 16) == expected)
    return decode(body, at)
end

local function order()
    return {
        owner = owner,
        assignee = artisan,
        id = id,
        created = at - 100,
        expires = at + 50,
        changed = at - 10,
        reservedAt = at - 10,
        revision = 2,
        generation = 1,
        status = "assigned",
        profession = 197,
        recipe = 12,
        item = 123,
        method = 0,
        quantity = 4,
        sent = 0,
        received = 0,
        reason = "Test | %",
        notes = "",
        materials = {},
    }
end

local cases = {
    {
        key = "access",
        run = function()
            local digest = addon.Auth.nameDigest(" Fixture ")
            verify(addon.Auth.evaluate({ kind = "guild", digest = digest }, digest, at) == "authorized")
            verify(
                addon.Auth.evaluate({ kind = "guild", digest = string.rep("a", 64) }, digest, at) == "denied"
            )
            verify(addon.Auth.evaluate({}, digest, at) == "unknown")
        end,
    },
    {
        key = "store",
        run = function()
            local old = { schemaVersion = 1, preferences = { noticeMode = "off" }, guilds = {} }
            local migrated = assert(addon.Store.open(old))
            verify(migrated.schemaVersion == addon.Store.schema and migrated["local"].noticeMode == "off")
            verify(old.schemaVersion == 1 and old["local"] == nil)
            verify(addon.Store.open({ schemaVersion = 999 }) == nil)
        end,
    },
    {
        key = "ranks",
        run = function()
            local roster = {
                leader = artisan,
                members = { [owner] = { guid = owner, rankKey = "six" }, [artisan] = { guid = artisan } },
                byName = { [addon.asciiLower(addon.administratorName)] = owner },
                automaticRanks = { "two", "three", "four", "five", "six" },
            }
            -- The administrator is the named character, not the native leader.
            verify(addon.Permissions.canManage(roster, nil, owner) == "administrator")
            verify(not addon.Permissions.canManage(roster, nil, artisan))
            verify(addon.Permissions.can(roster, nil, nil, owner, "guildDiagnostics"))
            verify(not addon.Permissions.can(roster, nil, nil, artisan, "guildDiagnostics"))
            verify(addon.Permissions.roleFor(roster, nil, owner) == 6)
            roster.leader = owner
            roster.members[owner], roster.members[artisan] =
                { guid = owner }, { guid = artisan, rankKey = "six" }
            verify(addon.Permissions.roleFor(roster, nil, artisan) == 6)
            verify(addon.Permissions.can(roster, nil, nil, artisan, "participate"))
            verify(not addon.Permissions.can(roster, nil, nil, artisan, "moderatePublic"))
            roster.readOnly = true
            verify(not addon.Permissions.canManage(roster, nil, owner))
        end,
    },
    {
        key = "protocol",
        run = function()
            local packet = addon.Wire.encode("H", id)
            verify(addon.Wire.decode(packet, "GUILD"))
            verify(not addon.Wire.decode(packet, "SAY"))
            verify(not addon.Wire.decode(packet .. string.rep("X", 256), "GUILD"))
        end,
    },
    {
        key = "outbox",
        run = function()
            local core = {
                guild = {},
                character = owner,
                platform = {
                    serverTime = function()
                        return at
                    end,
                },
            }
            local box = addon.Outbox.new(core, "ViperiumFixture")
            for index = 1, 128 do
                verify(box:enqueue({ "fixture " .. index }, nil, index))
            end
            verify(not box:canEnqueue())
            verify(box:canEnqueue(1, 128))
            local restored = addon.Outbox.new(core, "ViperiumFixture")
            verify(#restored.rows == 128 and restored.rows[128].packets[1] == "fixture 128")
        end,
    },
    {
        key = "profile",
        run = function()
            local input = {
                equipment = { HeadSlot = { id = 42, observedAt = at - 4 } },
                combat = { observedAt = at - 5, primary = 2 },
                recipes = {
                    [197] = {
                        name = "Fixture",
                        values = {
                            [12] = { name = "Ricetta", observedAt = at - 8 },
                        },
                    },
                },
            }
            local compact = addon.ProfileCodec.encode(input, nil, 0, nil, true)
            local received = assert(addon.ProfileCodec.decode(compact, at))
            local profile = {}
            addon.Profile.merge(profile, received, false, at)
            verify(profile.equipment.HeadSlot.observedAt == at - 4)
            verify(profile.combat.primary == 2 and profile.syncedAt == at)
            verify(profile.recipes[197].values[12].observedAt == at - 8)
            addon.Profile.merge(profile, {
                professions = {
                    observedAt = at,
                    values = {},
                    removed = { [197] = true },
                },
            }, true, at)
            verify(profile.recipes[197] == nil)
        end,
    },
    {
        key = "orders",
        run = function()
            local Order, Codec = addon.Order, addon.OrderWire
            local sample = order()
            local result = assert(Codec.unpack(Codec.pack(sample), sample.id, sample.revision, owner, at))
            verify(
                result.reason == sample.reason
                    and result.assignee == artisan
                    and result.reservedAt == sample.reservedAt
            )
            local deadline = Order.workUntil(result)
            local amount = { quantity = 4, row = 0 }
            verify(Order.apply(result, artisan, "sent", amount, deadline + 5, false, deadline - 1))
            verify(result.received == 0 and Order.state(result, deadline + 5) == "completed")
            verify(Order.apply(result, owner, "receive", amount, deadline + 5))
            verify(not Order.apply(result, owner, "receive", amount, deadline + 5))
            verify(not Order.boardVisible(result, "Player-1-C", deadline + 5))
        end,
    },
    {
        key = "orderEvidence",
        run = function()
            local Order, Codec = addon.Order, addon.OrderWire
            local sample = order()
            local argument = { quantity = 2, row = 0, source = "mail", token = id }
            local packet = Codec.action(sample.id, sample.revision, "sent", argument, at)
            local _, _, action, received = Codec.readAction(packet)
            verify(action == "sent" and received and received.token == id)
            verify(Codec.readAction((packet:gsub("|mail|", "|trade|"))) == nil)
            verify(Order.apply(sample, artisan, action, received, at))
            Order.recordDelivery(sample, artisan, action, received, at)
            verify(Order.findEvidence(sample, artisan, id).quantity == 2)
        end,
    },
    {
        key = "gear",
        run = function()
            local Upgrade = addon.Upgrade
            local context = Upgrade.context({ classID = 1, level = 30 }, { combat = { role = "DAMAGER" } }, 1)
            local equipped = {
                id = 1,
                identity = "fixture-1",
                invType = "INVTYPE_CHEST",
                stats = { strength = 3 },
                observedAt = at,
            }
            local candidate = {
                id = 2,
                identity = "fixture-2",
                invType = "INVTYPE_CHEST",
                stats = { strength = 7 },
                eligible = true,
                minLevel = 30,
                unique = false,
            }
            local comparison = assert(Upgrade.compare(candidate, { ChestSlot = equipped }, context))
            verify(comparison.delta > 0 and comparison.changes.strength.delta == 4)
            candidate.minLevel = 31
            verify(not Upgrade.compare(candidate, { ChestSlot = equipped }, context))
        end,
    },
    {
        key = "recipes",
        run = function()
            local Model = addon.RecipeExchangeModel
            local packet = Model.encode({
                kind = "W",
                state = "open",
                item = 77,
                spell = 87,
                profession = 197,
                revision = 1,
                changed = at,
                expires = at + 7 * Model.day,
            })
            local received = assert(Model.decode(packet, at))
            verify(Model.active(received, at) and not Model.active(received, received.expires))
            verify(Model.decode(packet .. "|extra", at) == nil)
        end,
    },
    {
        key = "rome",
        run = function()
            local Date = addon.CalendarDate
            local first = assert(Date.parseRome("22/03/2026 20:30"))
            local nextWeek = Date.addRomeWeeks(first, 1)
            verify(nextWeek - first == 7 * 86400 - 3600)
            verify(Date.formatRome(nextWeek) == "29/03/2026 20:30")
            verify(Date.parseRome("29/03/2026 02:30") == nil)
        end,
    },
    {
        key = "calendar",
        run = function()
            local Codec = addon.CalendarWire
            local row = {
                owner = owner,
                id = id,
                revision = 1,
                kind = "dungeon",
                created = at,
                changed = at,
                start = at + 900,
                cutoff = at + 600,
                duration = 60,
                minimum = 0,
                maximum = 0,
                capacity = 5,
                tanks = 1,
                healers = 1,
                damage = 3,
                title = "Evento | %",
                description = ("è"):rep(110),
                location = "",
                cancelled = false,
            }
            local result = assert(unpackFrames(Codec.fragments(row), nil, Codec.unpack))
            verify(result.description == row.description and result.title == row.title)
            local packet = Codec.action("R", row, { at = at, revision = 1, status = "C", role = "D" })
            local lead, choice = Codec.decodeAction(packet, at)
            verify(lead == "R" and choice.role == "D")
        end,
    },
    {
        key = "groups",
        run = function()
            local Codec, Model = addon.SignalWire, addon.SignalModel
            local row = {
                owner = owner,
                id = id,
                revision = 1,
                kind = "pvp",
                level = 55,
                created = at,
                changed = at,
                start = at + 1200,
                activity = Model.pvp.alterac,
                activityName = "",
                zone = 0,
                minimum = 51,
                low = 51,
                high = 60,
                roles = 0,
                closed = false,
                xp = false,
                loot = false,
                quests = {},
                questNames = {},
            }
            local result = assert(unpackFrames(Codec.fragments(row), nil, Codec.unpack))
            verify(result.start == row.start and result.high == 60)
            local _, _, below = Model.relevance(result, 50, {})
            local _, _, eligible = Model.relevance(result, 60, {})
            verify(not below and eligible)
        end,
    },
    {
        key = "competitions",
        run = function()
            local Codec, Model = addon.CompetitionWire, addon.CompetitionModel
            local row = {
                owner = owner,
                id = id,
                kind = 1,
                created = at,
                start = at + 600,
                duration = 30,
                zone = 1,
                teams = 0,
                minimum = 0,
                maximum = 0,
                hidden = false,
                title = "Gara",
                description = ("è"):rep(100),
                prize = "",
                rules = {},
            }
            for index = 1, 50 do
                row.rules[index] = { id = 4294967295 - index, points = index }
            end
            local result = assert(unpackFrames(Codec.event(row), Codec.maxParts, Codec.unpack))
            verify(#result.rules == 50 and Model.rule(result, row.rules[50].id) == 50)
            row.rules[51] = { id = 1, points = 1 }
            verify(not Model.valid(row, at))
        end,
    },
    {
        key = "profileQueue",
        run = function()
            local sync = addon.ProfileSync.new({})
            sync:request(owner, 1, { artisan })
            sync:request(artisan, 1, { owner })
            sync:request(artisan, 2, { owner })
            verify(sync.pending.owner == owner and #sync.requests == 1 and sync.requests[1].owner == artisan)
        end,
    },
    {
        key = "bagSize",
        run = function()
            local Bag = addon.BagUpgrade
            verify(Bag.capacity("Borsa: 16 posti", "Borsa: %d posti") == 16)
            verify(Bag.capacity("Borsa: 129 posti", "Borsa: %d posti") == nil)
        end,
    },
    {
        key = "calendarSeats",
        run = function()
            local event = {
                capacity = 1,
                tanks = 1,
                healers = 0,
                damage = 0,
                minimum = 0,
                maximum = 0,
                cutoff = at + 10,
                created = at - 10,
            }
            local responses = {
                [owner] = { at = at, status = "C", role = "T", revision = 1 },
                [artisan] = { at = at + 1, status = "C", role = "T", revision = 1 },
            }
            local members = { [owner] = { level = 20 }, [artisan] = { level = 20 } }
            local lineup, seats = addon.CalendarEvent.lineup(event, responses, {}, members)
            verify(seats == 1 and lineup[1].guid == owner and lineup[2].status == "W")
            lineup = addon.CalendarEvent.lineup(
                event,
                responses,
                { [artisan] = { response = 1, choice = "P" } },
                members
            )
            verify(lineup[1].guid == artisan and lineup[2].status == "W")
        end,
    },
    {
        key = "competitionTie",
        run = function()
            local record = {
                event = { teams = 0 },
                players = { [owner] = { team = 0 }, [artisan] = { team = 0 } },
                ledger = { { target = owner, delta = 5 }, { target = artisan, delta = 5 } },
            }
            local tied = addon.CompetitionModel.winners(record)
            verify(tied[owner] and tied[artisan])
            local resolved = assert(addon.CompetitionModel.winners(record, owner))
            verify(resolved[owner] and not resolved[artisan])
            verify(addon.CompetitionModel.winners(record, "Player-1-C") == nil)
        end,
    },
    {
        key = "lootScorePacket",
        run = function()
            local Codec = addon.CompetitionWire
            local prefix = Codec.action("N", { owner = owner, id = id }, id .. "|77|41|" .. at)
            local lead, data = Codec.decodeAction(prefix .. "|3", at)
            verify(lead == "N" and data.amount == 3 and data.rule == 77)
            verify(not Codec.decodeAction(prefix .. "|0", at))
            verify(not Codec.decodeAction(prefix .. "|1001", at))
        end,
    },
    {
        key = "observedSpecializations",
        run = function()
            local Codec = addon.ProfileCodec
            local profile =
                { combat = { observedAt = at, specialization = 7, professionSpecs = { [9787] = true } } }
            local precise = assert(Codec.decode(Codec.encode(profile, nil, 0, nil, "V"), at))
            verify(precise.combat.specialization == 7 and precise.combat.professionSpecs[9787])
            local legacy = assert(Codec.decode(Codec.encode(profile, nil, 0, nil, true), at))
            verify(not legacy.combat.specialization and not legacy.combat.professionSpecs)
        end,
    },
    {
        key = "recipeUpgradeNotice",
        run = function()
            local Notice = addon.UpgradeRecipeNotice
            verify(Notice.isPacket(Notice.packet(197, 12, 123, at)))
            verify(not Notice.isPacket("U|197|12|123|" .. at .. "|fixture"))
            verify(not Notice.isPacket("U|197|12|123|-1"))
        end,
    },
    {
        key = "privacy",
        run = function()
            local Core = addon.Core
            local core = {
                transportReady = function()
                    error("Packet reached the game transport")
                end,
            }
            verify(Core.sendAddon(core, "P|fixture", nil, addon.OrderWire.prefix) == "dropped")
            verify(Core.sendAddon(core, "Q|fixture", nil, addon.ProfileSync.prefix) == "dropped")
            verify(Core.sendAddon(core, "F|fixture", nil, addon.RecipeExchange.prefix) == "dropped")
            verify(Core.sendAddon(core, "R|fixture", nil, addon.CompetitionWire.prefix) == "dropped")
        end,
    },
    {
        key = "offlineNotice",
        run = function()
            local session = addon.NoticeSession
            local core = {
                identity = { key = "fixture" },
                character = owner,
                noticeSession = {
                    guild = "fixture",
                    character = owner,
                    entered = at,
                    last = at - 900,
                },
            }
            verify(session.wasOffline(core, at - 10))
            verify(not session.wasOffline(core, at))
            core.character = artisan
            verify(not session.wasOffline(core, at - 10))
        end,
    },
    {
        key = "publicCopy",
        run = function()
            local records = addon.RelayRecords
            local row = {
                owner = owner,
                id = id,
                revision = 2,
                observedAt = at - 5,
                expires = at + 100,
                active = true,
                label = "456:3",
            }
            local copy = assert(records.unpack("O", records.pack(row), at))
            verify(copy.label == row.label and copy.observedAt == row.observedAt)
            row.label = "Unexpected"
            verify(not records.unpack("O", records.pack(row), at))
            row.active, row.label = false, ""
            verify(records.unpack("O", records.pack(row), at).active == false)
            verify(addon.Core.sendAddon({}, "Q|fixture", nil, addon.PublicRelay.prefix) == "dropped")
        end,
    },
    {
        key = "notices",
        run = function()
            local Notice = addon.Notifications
            local settings = { noticeMode = "center" }
            verify(not Notice.add(settings, owner, "noticeCalendarDay", at, "Fixture", id))
            Notice.add(settings, owner, "noticeCalendarDay", at + 1, "Fixture", id)
            verify(#Notice.list(settings, owner, at + 1) == 1)
            verify(#Notice.list(settings, artisan, at + 1) == 0)
        end,
    },
}

for _, case in ipairs(cases) do
    test("model rehearsal: " .. case.key, case.run)
end
