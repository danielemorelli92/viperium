local _, addon = ...
-- Long computations spread over frames. A job is a function that calls
-- `addon.breathe()` in its loops: inside a job that call gives the frame back
-- once the budget is spent, anywhere else it does nothing. So the same code runs
-- at once where the answer is needed now (a click, a page being opened) and in
-- slices where nobody waits for it.
--
-- `breathe` must not be called from a callback of pcall, Platform.read or
-- table.sort: Lua 5.1 cannot yield across them.
local Slices = {
    budget = 2, -- milliseconds a frame
    calls = 25, -- breaths a frame where the client has no profile clock
}
Slices.__index = Slices
addon.Slices = Slices

local running

function addon.breathe()
    local job = running
    if not job or coroutine.running() ~= job.thread then
        return
    end
    job.breaths = job.breaths + 1
    local clock = job.clock and job.clock()
    if clock and clock - job.started >= Slices.budget or not clock and job.breaths >= Slices.calls then
        coroutine.yield()
    end
end

--- `frame` drives the jobs with its OnUpdate, set only while there are some.
function Slices.new(platform, frame)
    return setmetatable({ platform = platform, frame = frame, jobs = {} }, Slices)
end

function Slices:busy(key)
    for _, job in ipairs(self.jobs) do
        if job.key == key then
            return true
        end
    end
    return false
end

--- Runs `work` in slices, then `finish` with its results. Asked again for a key
--- still at work, it goes on and starts once more at the end, with the latest
--- functions: a burst of events never keeps a job from ending. A job that nobody
--- looks at is `patient`: the others come first.
function Slices:run(key, work, finish, patient)
    for _, job in ipairs(self.jobs) do
        if job.key == key then
            job.again = { work, finish }
            return
        end
    end
    self.jobs[#self.jobs + 1] = { key = key, work = work, finish = finish, patient = patient }
    if #self.jobs == 1 then
        self.frame:SetScript("OnUpdate", function()
            self:pump()
        end)
    end
end

function Slices:clear()
    self.jobs = {}
    self.frame:SetScript("OnUpdate", nil)
end

-- The first job that is not patient, else the first.
local function turn(jobs)
    for _, job in ipairs(jobs) do
        if not job.patient then
            return job
        end
    end
    return jobs[1]
end

local function drop(jobs, job)
    for index, other in ipairs(jobs) do
        if other == job then
            table.remove(jobs, index)
            return
        end
    end
end

--- One slice of the job whose turn it is.
function Slices:pump()
    local job = turn(self.jobs)
    if addon.releaseBlocked or not job then
        self:clear()
        return
    end
    job.thread = job.thread or coroutine.create(job.work)
    local clock = self.platform.api.debugprofilestop
    job.clock = type(clock) == "function" and clock or nil
    job.started, job.breaths = job.clock and job.clock(), 0
    running = job
    local results = { coroutine.resume(job.thread) }
    running = nil
    if results[1] and coroutine.status(job.thread) ~= "dead" then
        return
    end
    drop(self.jobs, job)
    if job.again then
        self.jobs[#self.jobs + 1] =
            { key = job.key, work = job.again[1], finish = job.again[2], patient = job.patient }
    end
    local ok, issue = results[1], results[2]
    if ok and job.finish and not job.again then
        ok, issue = pcall(job.finish, unpack(results, 2, table.maxn(results)))
    end
    if not ok then
        addon.fault(issue)
    end
    if #self.jobs == 0 then
        self:clear()
    end
end
