-- Offline visual preview of the addon window. Boots the real addon (the TOC
-- files and Main.lua's event entry point) on the geometry-aware client of
-- tests/preview_client.lua with a fixture guild, visits every page and
-- sub-view at two window sizes, dumps the visible regions to JSON and lints
-- the layout. Run through scripts/preview.sh (renders PNGs) or with
-- --lint (the scripts/check.sh test against tests/preview_allowlist.txt).
--
--   lua tests/preview.lua [--out DIR] [--lint] [--italian] [--part 1/4] [--update-allowlist] [view ...]
-- `--italian` shows the names of the game in Italian, as with QuestIT active.
-- `--part i/n` visits only the i-th of n blocks of views, so that n runs share
-- the work; views that go on from the one before stay together.
bit = require("bit")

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
local addon = {}
local files = {}
do
    assert(loadfile("tests/database.lua"))()()
    local toc = assert(io.open("Viperium/Viperium.toc", "r"))
    for line in toc:lines() do
        if line:match("%.lua$") then
            files[#files + 1] = line
            if line ~= "Main.lua" then
                assert(loadfile("Viperium/" .. line))("Viperium", addon)
            end
        end
    end
    toc:close()
end
local World = assert(loadfile("tests/world.lua"))(addon)
local Client = assert(loadfile("tests/preview_client.lua"))()
local fixtures = assert(loadfile("tests/preview_fixtures.lua"))()

local client = Client.new({ width = 1600, height = 1000 })
local world = World.new()
local player = world:administrator(world:player("Muzio Visconti", 1))
local env = world:api(player)
for key, value in pairs(client.env) do
    env[key] = value
end
setmetatable(env, { __index = _G })
env._G = env
env.SlashCmdList = {}
env.print = function() end
env.Minimap = client.new("Frame", env.UIParent, { _name = "Minimap" })
env.Minimap:SetSize(140, 140)
env.Minimap:SetPoint("TOPRIGHT", -20, -20)
env.GameTooltip = env.CreateFrame("GameTooltip", "GameTooltip", env.UIParent)
env.GameTooltip:Hide()
env.GameTooltip.SetOwner = function(self, owner)
    self.owner = owner
end
env.GameTooltip.IsOwned = function(self, owner)
    return self.owner == owner
end
env.GetCursorPosition = function()
    return 0, 0
end
env.ViperiumDB = nil

local context = fixtures.prepare(world, player, env, addon)

-- The runtime addon table, loaded like the client does from the TOC.
local runtime = {}
context.runtime = runtime
local mainUi
client.tag = "shell"
-- The views show the guides of every class: with a class of its own the client
-- would build only that one.
local unitClass = env.UnitClass
env.UnitClass = nil
assert(loadfile("tests/database.lua"))()(env)
env.UnitClass = unitClass
for _, file in ipairs(files) do
    local chunk = assert(loadfile("Viperium/" .. file))
    setfenv(chunk, env)("Viperium", runtime)
    if file == "Base.lua" then
        runtime.configuredGuildHash = addon.Auth.nameDigest(world.guildName)
        runtime.administratorName = player.name
    elseif file == "UI.lua" then
        local construct = runtime.UI.new
        runtime.UI.new = function(...)
            local made = construct(...)
            mainUi = mainUi or made
            return made
        end
    end
end

-- Widgets created while a page view is built or refreshed belong to it; a
-- sub-view built inside a page view belongs to that page.
local currentView = "shell"
local building = {}
local pageRoots = {}
for _, key in pairs(fixtures.pageViewNames) do
    pageRoots[key] = true
end
for key in pairs(pageRoots) do
    local view = runtime[key]
    if type(view) == "table" and type(view.new) == "function" then
        local construct = view.new
        view.new = function(...)
            building[#building + 1] = key
            client.tag = key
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

-- While any view is built, reading a size lays out its frames at once, as in
-- the game: a size handler must not count on what is created after it.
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

local root
for _, object in ipairs(client.objects) do
    if object._events.PLAYER_ENTERING_WORLD then
        root = object
    end
end
assert(root, "Main.lua registered no event frame")
local function fire(event, ...)
    if root._events[event] then
        root._scripts.OnEvent(root, event, ...)
    end
end
local function tick(seconds)
    for _ = 1, (seconds or 1) * 2 do
        world.now = world.now + 0.5
        for _, ticker in ipairs(client.tickers or {}) do
            if not ticker.cancelled then
                ticker.fn(ticker)
            end
        end
        world:deliver()
        for _, peer in ipairs(world.players) do
            if peer.core and peer ~= player then
                peer.core:tick()
            end
        end
    end
    client.settle()
end

fire("ADDON_LOADED", "Viperium")
fire("PLAYER_ENTERING_WORLD")
local core = assert(mainUi, "Main.lua built no UI").core
player.core = core
fire("GUILD_ROSTER_UPDATE")
tick(3)
fixtures.populate(context, core, tick)
tick(2)
-- The loading screen stays until the login preload is over (3.2.4): the
-- views start after it.
for _ = 1, 120 do
    if not core.preload or core.preload.finished then
        break
    end
    tick(1)
end
if not args.quiet and not args.lint then
    print("fixtures: " .. table.concat(context.statuses or {}, ", "))
end
assert(core:ready(), "the fixture guild did not become ready: " .. tostring(core.reason))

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

local ui = mainUi
client.tick = tick
local views = fixtures.views(ui, client)
local Lint = assert(loadfile("tests/preview_lint.lua"))()
local sizes = { { "", 1120, 720 }, { "@min", 724, 542 } }
local wanted = {}
for _, name in ipairs(args.views) do
    wanted[name] = true
end
local pageViewNames = fixtures.pageViewNames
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
