local _, addon = ...
local Store = { schema = 2 }
addon.Store = Store

function Store.open(saved)
    if saved == nil then
        return { schemaVersion = Store.schema, ["local"] = {}, guilds = {} }
    end
    if type(saved) ~= "table" then
        return nil, "invalid"
    end
    if saved.schemaVersion == 1 then
        if
            type(saved.preferences) ~= "table"
            or saved["local"] ~= nil
            or type(saved.guilds) ~= "table"
            or saved.migration ~= nil
        then
            return nil, "invalid"
        end
        -- The prototype schema differs only in the placement of private settings.
        -- Copy the root first so interrupted validation cannot change the source.
        local migrated = {}
        for key, value in pairs(saved) do
            migrated[key] = value
        end
        migrated.schemaVersion = Store.schema
        migrated["local"] = saved.preferences
        migrated.preferences = nil
        migrated.migration = { from = 1 }
        saved = migrated
    end
    if type(saved.schemaVersion) == "number" and saved.schemaVersion > Store.schema then
        return nil, "future"
    end
    if
        saved.schemaVersion ~= Store.schema
        or type(saved["local"]) ~= "table"
        or type(saved.guilds) ~= "table"
    then
        return nil, "invalid"
    end
    local discarded = {}
    for _, guild in pairs(saved.guilds) do
        if type(guild) ~= "table" or type(guild.members) ~= "table" then
            return nil, "invalid"
        end
        for _, name in ipairs({
            "announcements",
            "discord",
            "signals",
            "finalizations",
            "privateFinalizations",
            "finalizationBackfill",
            "pointLedger",
            "privatePointLedger",
            "pointRevisions",
        }) do
            if guild[name] ~= nil and type(guild[name]) ~= "table" then
                return nil, "invalid"
            end
        end
        -- Native leader and deputy policy records predate the administrator
        -- (2.x development builds). They are no longer authoritative, so they are
        -- dropped; the administrator's own record (`admin`) is kept.
        discarded[#discarded + 1] = { guild, "master" }
        discarded[#discarded + 1] = { guild, "deputy" }
        -- Signals expire within hours and can be republished. A row that a
        -- later model no longer accepts is dropped instead of locking the store.
        for key, row in pairs(guild.signals or {}) do
            if
                type(row) ~= "table"
                or not addon.SignalModel.valid(row, 4294967295)
                or key ~= addon.SignalModel.key(row)
            then
                discarded[#discarded + 1] = { guild.signals, key }
            end
        end
        local crafting = guild.crafting
        if crafting ~= nil then
            if type(crafting) ~= "table" then
                return nil, "invalid"
            end
            for _, key in ipairs({ "shared", "personal", "artisans" }) do
                if type(crafting[key]) ~= "table" then
                    return nil, "invalid"
                end
            end
            for _, key in ipairs({ "closed", "closedPersonal", "intents", "observations", "prepared" }) do
                if crafting[key] ~= nil and type(crafting[key]) ~= "table" then
                    return nil, "invalid"
                end
            end
            -- Service support was once announced per artisan; every client has it now.
            discarded[#discarded + 1] = { crafting, "services" }
        end
        for guid, known in pairs(guild.members) do
            if not addon.isGUID(guid) or known ~= true then
                return nil, "invalid"
            end
        end
    end
    for _, entry in ipairs(discarded) do
        entry[1][entry[2]] = nil
    end
    return saved
end

function Store.associate(db, guildKey, guid)
    local guild = db.guilds[guildKey]
    if not guild then
        guild = { members = {} }
        db.guilds[guildKey] = guild
    end
    guild.members[guid] = true
    return guild
end

function Store.profile(db, guildKey, guid, create)
    local settings = db["local"]
    local profiles = settings.profiles
    if type(profiles) ~= "table" then
        if not create then
            return nil
        end
        profiles = {}
        settings.profiles = profiles
    end
    local guild = profiles[guildKey]
    if type(guild) ~= "table" then
        if not create then
            return nil
        end
        guild = {}
        profiles[guildKey] = guild
    end
    local profile = guild[guid]
    if type(profile) ~= "table" then
        if not create then
            return nil
        end
        profile = {}
        guild[guid] = profile
    end
    return profile
end

function Store.remoteProfile(guild, guid, create)
    local profiles = guild.remoteProfiles
    if type(profiles) ~= "table" then
        if not create then
            return nil
        end
        profiles = {}
        guild.remoteProfiles = profiles
    end
    local profile = profiles[guid]
    if type(profile) == "table" then
        return profile
    end
    if create then
        profile = {}
        profiles[guid] = profile
        return profile
    end
end

function Store.removeRemoteProfile(guild, guid)
    if type(guild.remoteProfiles) == "table" then
        guild.remoteProfiles[guid] = nil
    end
end

function Store.retire(db, guid, currentGuildKey, region)
    local prefix = string.format("%d:%d:", addon.project, region)
    for key, guild in pairs(db.guilds) do
        if
            type(key) == "string"
            and key:sub(1, #prefix) == prefix
            and key ~= currentGuildKey
            and guild.members[guid]
        then
            guild.members[guid] = nil
            if guild.outbound then
                guild.outbound[guid] = nil
            end
            local crafting = guild.crafting
            if type(crafting) == "table" then
                crafting.personal[guid] = nil
                crafting.artisans[guid] = nil
                if crafting.prepared then
                    crafting.prepared[guid] = nil
                end
                if crafting.intents then
                    crafting.intents[guid] = nil
                end
                if crafting.observations then
                    crafting.observations[guid] = nil
                end
                if crafting.closedPersonal then
                    crafting.closedPersonal[guid] = nil
                end
                for keyOrder, outcome in pairs(crafting.closed or {}) do
                    if outcome.owner == guid then
                        crafting.closed[keyOrder] = nil
                    end
                end
                for keyOrder, order in pairs(crafting.shared) do
                    if order.owner == guid then
                        crafting.shared[keyOrder] = nil
                    end
                end
            end
            if type(guild.recipeExchange) == "table" then
                guild.recipeExchange[guid] = nil
            end
            if type(guild.recipeArchive) == "table" then
                guild.recipeArchive[guid] = nil
            end
            for eventKey, event in pairs(type(guild.calendar) == "table" and guild.calendar or {}) do
                if event.current.owner == guid then
                    guild.calendar[eventKey] = nil
                else
                    event.responses[guid], event.decisions[guid] = nil, nil
                    for target, decision in pairs(event.decisions) do
                        if decision.actor == guid then
                            event.decisions[target] = nil
                        end
                    end
                end
            end
            for id, row in pairs(guild.signals or {}) do
                if row.owner == guid then
                    guild.signals[id] = nil
                end
            end
            for groupKey, record in pairs(type(guild.groups) == "table" and guild.groups or {}) do
                if record.current.owner == guid then
                    guild.groups[groupKey] = nil
                else
                    record.applications[guid], record.decisions[guid] = nil, nil
                end
            end
            for competitionKey, competition in
                pairs(type(guild.competitions) == "table" and guild.competitions or {})
            do
                if competition.event.owner == guid then
                    guild.competitions[competitionKey] = nil
                else
                    if competition.personalGains then
                        competition.personalGains[guid] = nil
                    end
                    if competition.honorRuns then
                        competition.honorRuns[guid] = nil
                    end
                    if competition.personalMatches then
                        competition.personalMatches[guid] = nil
                    end
                    if competition.matchesPlayed then
                        competition.matchesPlayed[guid] = nil
                    end
                    for _, submissions in ipairs({ competition.pending, competition.receipts or {} }) do
                        for id, submission in pairs(submissions) do
                            if submission.actor == guid then
                                submissions[id] = nil
                            end
                        end
                    end
                end
            end
            -- A closed tournament stays: its Scaglie are read from it.
            for id, row in pairs(type(guild.tournaments) == "table" and guild.tournaments or {}) do
                if row.header.owner == guid and not row.header.closed then
                    guild.tournaments[id] = nil
                end
            end
            for id, row in pairs(type(guild.announcements) == "table" and guild.announcements or {}) do
                if row.owner == guid then
                    guild.announcements[id] = nil
                end
            end
            if type(guild.discord) == "table" and type(guild.discord.identities) == "table" then
                guild.discord.identities[guid] = nil
                if type(guild.discord.alts) == "table" then
                    guild.discord.alts[guid] = nil
                end
            end
            if type(guild.privateFinalizations) == "table" then
                guild.privateFinalizations[guid] = nil
            end
            if type(guild.finalizationBackfill) == "table" then
                guild.finalizationBackfill[guid] = nil
            end
            for _, name in ipairs({ "noticeSessions", "eventBoundaries" }) do
                local notices = db["local"][name]
                if type(notices) == "table" and type(notices[guid]) == "table" then
                    notices[guid][key] = nil
                end
            end
            local notices = db["local"].notices
            local entries = type(notices) == "table" and notices[guid]
            if type(entries) == "table" then
                for i = #entries, 1, -1 do
                    local entry = entries[i]
                    if
                        type(entry) == "table"
                        and (
                            entry.guild == key
                            or not entry.guild and addon.Notifications.isCalendar(entry.key)
                        )
                    then
                        table.remove(entries, i)
                    end
                end
            end
            local links = guild.characterLinks
            if type(links) == "table" then
                if links.main == guid then
                    guild.characterLinks = nil
                elseif type(links.alts) == "table" then
                    links.alts[guid] = nil
                end
            end
            local profiles = db["local"].profiles
            local own = type(profiles) == "table" and profiles[key]
            if type(own) == "table" then
                own[guid] = nil
                if next(own) == nil then
                    profiles[key] = nil
                end
            end
            if next(guild.members) == nil then
                db.guilds[key] = nil
            else
                if type(guild.audit) == "table" then
                    for i = #guild.audit, 1, -1 do
                        local entry = guild.audit[i]
                        if type(entry) == "table" and entry.actor == guid then
                            table.remove(guild.audit, i)
                        end
                    end
                end
            end
        end
    end
end
