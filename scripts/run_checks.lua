-- Runs one handoff fixture from checks/ under Lua 5.1.
-- The fixtures were written for texlua (Lua 5.3). This runner provides the few
-- 5.3 functions they use, then executes the fixture with its own arguments:
--   lua scripts/run_checks.lua checks/<fixture>.lua Viperium [mode...]
local fixture = assert(arg[1], "usage: run_checks.lua <fixture> <source> [mode...]")

table.unpack = table.unpack or unpack
if not bit32 then
    local ok, bitlib = pcall(require, "bit")
    if ok then
        bit32 = bitlib
    end
end
if _VERSION == "Lua 5.1" then
    local load51 = load
    -- Lua 5.3 load accepts a string chunk and an optional environment.
    load = function(chunk, name, _, env)
        local fn, message
        if type(chunk) == "string" then
            fn, message = loadstring(chunk, name)
        else
            fn, message = load51(chunk, name)
        end
        if fn and env then
            setfenv(fn, env)
        end
        return fn, message
    end
end

local forwarded = { [0] = fixture }
for index = 2, #arg do
    forwarded[index - 1] = arg[index]
end
arg = forwarded
local chunk = assert(loadfile(fixture))
chunk(unpack(forwarded))
