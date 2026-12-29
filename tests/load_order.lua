local _, _, _, test, _, files = ...
-- The order of Viperium.toc. The files take what they need from `addon` while
-- they load: a name that a later file makes would stay nil in the game.

test("no file takes a name of the addon before the file that makes it", function()
    local values, maker, early, file = {}, {}, {}, nil
    local loading = setmetatable({}, {
        __index = function(_, name)
            if values[name] == nil then
                early[#early + 1] = { file = file, name = name }
            end
            return values[name]
        end,
        __newindex = function(_, name, value)
            values[name], maker[name] = value, maker[name] or file
        end,
    })
    assert(loadfile("tests/database.lua"))()()
    for _, name in ipairs(files) do
        if name ~= "Main.lua" then
            file = name
            assert(loadfile("Viperium/" .. name))("Viperium", loading)
        end
    end
    local wrong = {}
    for _, row in ipairs(early) do
        if values[row.name] ~= nil and maker[row.name] ~= row.file then
            wrong[#wrong + 1] = ("%s takes addon.%s of %s"):format(row.file, row.name, maker[row.name])
        end
    end
    assert(#wrong == 0, table.concat(wrong, "\n"))
end)
