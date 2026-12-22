local _, addon = ...
local Session = {}
addon.NoticeSession = Session

local retention = 30 * 86400

function Session.start(core, at)
    local settings, identity = core.settings, core.identity
    if not at or not settings or not identity or not core.character or not core.guild then
        return
    end
    local old = core.noticeSession
    if old and old.guild == identity.key and old.character == core.character then
        return
    end
    addon.Notifications.migrate(settings, at)
    if type(settings.noticeSessions) ~= "table" then
        settings.noticeSessions = {}
    end
    local scopes = settings.noticeSessions[core.character]
    if type(scopes) ~= "table" then
        scopes = {}
        settings.noticeSessions[core.character] = scopes
    end
    local last = scopes[identity.key]
    core.noticeSession = {
        guild = identity.key,
        character = core.character,
        entered = at,
        last = addon.isInteger(last, math.max(1, at - retention), at - 90) and last or nil,
        persist = scopes,
    }
    scopes[identity.key] = at
end

function Session.checkpoint(core, at, force)
    local session = core.noticeSession
    if
        at
        and session
        and core:ready()
        and session.guild == core.identity.key
        and session.character == core.character
        and (force or at >= (session.persist[session.guild] or at) + 60)
    then
        session.persist[session.guild] = at
    end
end

function Session.wasOffline(core, occurredAt)
    local session, identity = core.noticeSession, core.identity
    return session
            and session.last
            and identity
            and identity.key == session.guild
            and core.character == session.character
            and addon.isInteger(occurredAt, session.last + 1, session.entered - 1)
        or false
end

local function seed(core, at)
    local me = core.character
    local function notify(key, row, id, page, subject, changed)
        coroutine.yield()
        if Session.wasOffline(core, changed) and core.roster.members[row.owner] then
            core:notify(key, true, subject, id, page, id, changed)
        end
    end
    for _, row in ipairs(core.announcements:list(at)) do
        notify("noticeAnnouncement", row, row.owner .. ":" .. row.id, "announcements", nil, row.changed)
    end
    for id, item in pairs(core.calendar:data() or {}) do
        coroutine.yield()
        local row = item.current
        if not row.cancelled and row.start + row.duration * 60 > at then
            notify("noticeEvent", row, id, "calendar", row.title, row.changed)
        end
    end
    for _, row in ipairs(core.crafting:list()) do
        coroutine.yield()
        if
            (row.owner == me or row.assignee == me or row.target == me)
            and addon.Order.boardVisible(row, me, at)
        then
            notify("noticeOrder", row, addon.Order.key(row.owner, row.id), "crafting", nil, row.changed)
        end
    end
    for id, row in pairs(core.guild.competitionResults or {}) do
        coroutine.yield()
        if row.hidden == false or row.hidden == true and row.owner == me then
            notify("noticeCompetitionResult", row, id, "competitions", row.title, row.at)
        end
    end
end

function Session.seed(core, at)
    local session = core.noticeSession
    if
        not session
        or not session.last
        or session.seeded
        or at < (session.retryAt or 0)
        or not core:transportReady()
    then
        return
    end
    session.worker = session.worker or coroutine.create(function()
        seed(core, at)
    end)
    for _ = 1, 24 do
        local ok, issue = coroutine.resume(session.worker)
        if not ok or coroutine.status(session.worker) == "dead" then
            session.seeded, session.worker = ok, nil
            if not ok then
                session.retryAt = at + 5
            end
            if not ok and addon.DebugLog then
                addon.DebugLog.capture(issue, true)
            end
            return
        end
    end
end
