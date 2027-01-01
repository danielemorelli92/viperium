-- Offline visual preview of the addon window. Starts the real addon in the
-- guild of the previews (tests/game.lua), visits every page and sub-view at
-- two window sizes, dumps the visible regions to JSON and lints the layout.
-- Run through scripts/preview.sh (renders PNGs) or with --lint (the
-- scripts/check.sh test against tests/preview_allowlist.txt).
--
--   lua tests/preview.lua [--out DIR] [--lint] [--italian] [--part 1/4] [--update-allowlist] [view ...]
-- `--wide` opens every page with the names of the menu, as at the first
-- installation; `--cut` prints every text that is cut, to compare two runs.
-- `--italian` shows the names of the game in Italian, as with QuestIT active.
-- `--part i/n` visits only the i-th of n blocks of views, so that n runs share
-- the work; views that go on from the one before stay together.
local args = { views = {} }
do
    local index = 1
    while arg[index] do
        local value = arg[index]
        if value == "--out" then
            args.out = arg[index + 1]
            index = index + 1
        elseif value == "--part" then
            args.part, args.parts = arg[index + 1]:match("^(%d+)/(%d+)$")
            args.part, args.parts = tonumber(args.part), tonumber(args.parts)
            index = index + 1
        elseif value == "--lint" then
            args.lint = true
        elseif value == "--update-allowlist" then
            args.update = true
        elseif value == "--wide" then
            args.wide = true
        elseif value == "--cut" then
            args.cut = true
        elseif value == "--italian" then
            args.italian = true
        elseif value == "--quiet" then
            args.quiet = true
        else
            args.views[#args.views + 1] = value
        end
        index = index + 1
    end
end

if args.italian then
    _G.QuestIT = assert(loadfile("tests/questit.lua"))()()
end
local Game = assert(loadfile("tests/game.lua"))()
local fixtures = Game.fixtures
fixtures.wide = args.wide
local pageViewNames = fixtures.pageViewNames
local addon, World = Game.library()

-- Widgets created while a page view is built or refreshed belong to it; a
-- sub-view built inside a page view belongs to that page.
local currentView = "shell"
local function tagViews(client, runtime)
    local building, pageRoots = {}, {}
    for _, key in pairs(pageViewNames) do
        pageRoots[key] = true
    end
    for key in pairs(pageRoots) do
        local view = runtime[key]
        if type(view) == "table" and type(view.new) == "function" then
            local construct = view.new
            view.new = function(...)
                building[#building + 1] = building[#building] or key
                client.tag = building[#building]
                local results = { pcall(construct, ...) }
                building[#building] = nil
                client.tag = building[#building] or currentView
                if not results[1] then
                    error(results[2], 0)
                end
                return unpack(results, 2)
            end
            -- A screen built later belongs to its page too, whoever opened it.
            local need = view.need
            if need then
                view.need = function(...)
                    local outer = client.tag
                    client.tag = key
                    need(...)
                    client.tag = outer
                end
            end
        end
    end
end

-- While any view is built, reading a size lays out its frames at once, as in
-- the game: a size handler must not count on what is created after it.
local function sizeAtOnce(client, runtime)
    for key, view in pairs(runtime) do
        if
            type(view) == "table"
            and type(rawget(view, "new")) == "function"
            and (key == "UI" or key:match("View$"))
        then
            local construct = view.new
            view.new = function(...)
                local outer = client.buildingFrom
                client.buildingFrom = outer or #client.objects + 1
                local results = { pcall(construct, ...) }
                client.buildingFrom = outer
                if not results[1] then
                    error(results[2], 0)
                end
                return unpack(results, 2, table.maxn(results))
            end
        end
    end
end

-- The views show the guides of every class: with a class of its own the client
-- would build only that one.
local unitClass
local game = Game.start(addon, World, {
    guild = true,
    before = function(game)
        game.client.tag = currentView
        unitClass, game.env.UnitClass = game.env.UnitClass, nil
    end,
    loaded = function(game)
        game.env.UnitClass = unitClass
        -- The maps that the page does not show yet are here to be seen.
        for _, marks in pairs(game.runtime.DungeonMapMarks) do
            marks.waiting = nil
        end
        tagViews(game.client, game.runtime)
        sizeAtOnce(game.client, game.runtime)
    end,
})
local client, runtime, ui, tick = game.client, game.runtime, game.ui, game.tick
if not args.quiet and not args.lint then
    print("fixtures: " .. table.concat(game.context.statuses or {}, ", "))
end

-- JSON ---------------------------------------------------------------------

local function encode(value, out)
    local kind = type(value)
    if kind == "table" then
        if #value > 0 or next(value) == nil then
            out[#out + 1] = "["
            for index, item in ipairs(value) do
                if index > 1 then
                    out[#out + 1] = ","
                end
                encode(item, out)
            end
            out[#out + 1] = "]"
        else
            local keys = {}
            for key in pairs(value) do
                keys[#keys + 1] = tostring(key)
            end
            table.sort(keys)
            out[#out + 1] = "{"
            for index, key in ipairs(keys) do
                if index > 1 then
                    out[#out + 1] = ","
                end
                encode(key, out)
                out[#out + 1] = ":"
                encode(value[key], out)
            end
            out[#out + 1] = "}"
        end
    elseif kind == "string" then
        out[#out + 1] = '"'
            .. value:gsub('[%c"\\]', function(char)
                local map = { ['"'] = '\\"', ["\\"] = "\\\\", ["\n"] = "\\n", ["\t"] = "\\t" }
                return map[char] or ("\\u%04x"):format(char:byte())
            end)
            .. '"'
    elseif kind == "number" then
        out[#out + 1] = value == math.floor(value) and ("%d"):format(value) or ("%.2f"):format(value)
    elseif kind == "boolean" then
        out[#out + 1] = tostring(value)
    else
        out[#out + 1] = "null"
    end
    return out
end

-- Views ----------------------------------------------------------------------

local views = game.views()
local Lint = assert(loadfile("tests/preview_lint.lua"))()
local sizes = { { "", 1120, 720 }, { "@min", 724, 542 } }
if args.wide then
    -- The smallest window has no room for the names.
    sizes[2] = nil
end
local wanted = {}
for _, name in ipairs(args.views) do
    wanted[name] = true
end
local findings, written = {}, 0
-- Faults of the shell and of what the login builds, before the first view.
for _, message in ipairs(client.errors) do
    findings[#findings + 1] = "login | error | "
        .. message:match("^[^\n]*"):gsub("^.-([%w_]+%.lua:%d+:)", "%1")
end
local visited = {}
-- A page opened by a link of another one is drawn under its own name.
do
    local refresh = runtime.UI.refresh
    runtime.UI.refresh = function(self, ...)
        currentView = pageViewNames[self.page] or currentView
        client.tag = currentView
        return refresh(self, ...)
    end
end
ui:show()
-- The lists of the frame grow with the longest one opened: never a page's.
for _, name in ipairs({ "showFlyout", "showPathMenu" }) do
    local show = runtime.UI[name]
    runtime.UI[name] = function(...)
        local outer = client.tag
        client.tag = "shell"
        show(...)
        client.tag = outer
    end
end

client.settle()
for _, size in ipairs(sizes) do
    for index, view in ipairs(views) do
        local name = view.name .. size[1]
        local mine = not args.part or math.ceil(index * args.parts / #views) == args.part
        if mine and (next(wanted) == nil or wanted[name] or wanted[view.name]) then
            visited[name] = true
            ui.preferredWidth, ui.preferredHeight = size[2], size[3]
            ui:applyWindowBounds()
            client.errors = {}
            client.hovered = nil
            currentView = pageViewNames[view.page] or view.page
            client.tag = currentView
            local ok, problem = xpcall(function()
                fixtures.setMenu(ui)
                view.open()
            end, debug.traceback)
            if not ok then
                client.errors[#client.errors + 1] = problem
            end
            tick(1)
            -- Sliced readers (equipment, catalogues) finish over a few ticks.
            for _ = 1, view.settle or 0 do
                if view.ready and view.ready(ui) then
                    break
                end
                tick(1)
            end
            currentView = pageViewNames[ui.page] or ui.page
            -- A view may draw a window outside the main one (view.root).
            local window = view.root and view.root(ui) or ui.frame
            local regions = client.dump(window)
            local width, height = window:GetWidth(), window:GetHeight()
            for _, region in ipairs(args.cut and regions or {}) do
                for _, line in ipairs(region.lines or {}) do
                    if line.truncated then
                        print(("CUT %s | %s"):format(name, (client.textOf(region.id):gsub("%c", " "))))
                    end
                end
            end
            local result = view.root and {}
                or Lint.run(client, ui, regions, {
                    view = name,
                    page = ui.page,
                    viewName = currentView,
                    width = width,
                    height = height,
                })
            for _, finding in ipairs(result) do
                findings[#findings + 1] = finding
            end
            for _, finding in ipairs(args.lint and Lint.items(client, game.env, window, name) or {}) do
                findings[#findings + 1] = finding
            end
            for _, message in ipairs(client.errors) do
                findings[#findings + 1] = name
                    .. " | error | "
                    .. message:match("^[^\n]*"):gsub("^.-([%w_]+%.lua:%d+:)", "%1")
            end
            if args.out then
                local file = assert(io.open(args.out .. "/" .. name .. ".json", "w"))
                file:write(table.concat(encode({
                    view = name,
                    page = ui.page,
                    title = view.title or view.name,
                    width = width,
                    height = height,
                    errors = client.errors,
                    findings = result,
                    regions = regions,
                }, {})))
                file:close()
                written = written + 1
            end
            if view.after then
                view.after(ui)
            end
        end
    end
end

-- Every profession at every rank has a step, on the page and in Guidami.
if args.lint and (args.part or 1) == 1 then
    for _, finding in ipairs(fixtures.sweep(ui)) do
        findings[#findings + 1] = finding
    end
end

-- Report ------------------------------------------------------------------------

local unique, seen = {}, {}
for _, finding in ipairs(findings) do
    if not seen[finding] then
        seen[finding] = true
        unique[#unique + 1] = finding
    end
end
table.sort(unique)
if not args.quiet then
    local currentName
    for _, finding in ipairs(unique) do
        local view = finding:match("^(.-) | ")
        if view ~= currentName then
            currentName = view
            print("== " .. view)
        end
        print("  " .. finding:sub(#view + 4))
    end
end
local allowlistPath = "tests/preview_allowlist.txt"
if args.update then
    local file = assert(io.open(allowlistPath, "w"))
    file:write("# Current layout findings of the offline preview (tests/preview.lua --lint).\n")
    file:write("# New findings fail scripts/check.sh; fix the page or, if intended, regenerate\n")
    file:write("# with: bash scripts/preview.sh --update-allowlist\n")
    for _, finding in ipairs(unique) do
        file:write(finding, "\n")
    end
    file:close()
    print(("preview: %d findings written to %s"):format(#unique, allowlistPath))
elseif args.lint then
    local allowed, stale, fresh = {}, {}, {}
    local file = io.open(allowlistPath, "r")
    if file then
        for line in file:lines() do
            if line ~= "" and not line:match("^#") and visited[line:match("^(.-) | ")] then
                allowed[line] = true
            end
        end
        file:close()
    end
    for _, finding in ipairs(unique) do
        if not allowed[finding] then
            fresh[#fresh + 1] = finding
        end
        allowed[finding] = nil
    end
    for finding in pairs(allowed) do
        stale[#stale + 1] = finding
    end
    table.sort(stale)
    for _, finding in ipairs(fresh) do
        print("NEW preview finding: " .. finding)
    end
    for _, finding in ipairs(stale) do
        print("FIXED preview finding (remove it from the allowlist): " .. finding)
    end
    print(
        ("preview lint: %d findings, %d allowlisted, %d new, %d fixed"):format(
            #unique,
            #unique - #fresh,
            #fresh,
            #stale
        )
    )
    if #fresh > 0 or #stale > 0 then
        os.exit(1)
    end
end
if args.out then
    print(("preview: %d view dumps in %s"):format(written, args.out))
end
