-- Loads ViperiumDB before Viperium, as the client does: Database.lua finds it
-- in the global ViperiumData of `env` (the environment of the tests without it).
return function(env)
    local data = {}
    for line in io.lines("ViperiumDB/ViperiumDB.toc") do
        if line:match("%.lua$") then
            setfenv(assert(loadfile("ViperiumDB/" .. line)), env or _G)("ViperiumDB", data)
        end
    end
end
