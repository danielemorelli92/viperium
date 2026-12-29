local _, addon = ...
local Turns = {}
Turns.__index = Turns
addon.ReplyTurns = Turns

-- Who logs in asks the guild for what it missed, and a service pauses between
-- two answers. Who asks during the pause keeps its place, with the time of the
-- question: members who log in together are all served, one after the other.

--- `answer(sender, now, at, since)` returns `false` when it must be called
--- again later, because the service is in its pause or could not finish.
function Turns.new(core, answer)
    return setmetatable({ core = core, answer = answer, waiting = {}, nextTurn = 0 }, Turns)
end

function Turns:ask(sender, now, at)
    if self.answer(sender, now, at, at) == false then
        self.waiting[sender] = at
    end
end

function Turns:tick(now)
    if not next(self.waiting) or now < self.nextTurn then
        return
    end
    self.nextTurn = now + 1
    local roster, at = self.core.roster, self.core.platform:serverTime()
    for sender, since in pairs(at and self.waiting or {}) do
        local member = roster and roster.members[sender]
        if
            not member
            or member.presence == "memberStatusOffline"
            or self.answer(sender, now, at, since) ~= false
        then
            self.waiting[sender] = nil
            return
        end
    end
end
