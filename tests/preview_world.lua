-- The whole addon inside the guild of the previews, with its window open: for the
-- tests that open a page and press its buttons (tests/game.lua).
return function(addon, World)
    local stage = assert(loadfile("tests/game.lua"))().start(addon, World, { guild = true })
    assert(#stage.client.errors == 0, stage.client.errors[1])
    stage.ui:show()
    stage.client.settle()
    return stage
end
