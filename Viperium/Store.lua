local _, addon = ...
local Store = { schema = 2 }
addon.Store = Store

function Store.open(saved)
    if saved == nil then
        -- The first time the menu shows its names; who had the addon before keeps
        -- the menu as it is.
        return { schemaVersion = Store.schema, ["local"] = { railWide = true }, guilds = {} }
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
            "recruiting",
            "wishes",
            "raidRoster",
            "raidReports",
            "raidChecks",
            "signals",
            "finalizations",
            "privateFinalizations",
            "finalizationBackfill",
            "pointLedger",
            "privatePointLedger",
            "pointRevisions",
            "pointPrices",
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
