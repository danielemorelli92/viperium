-- Standalone: lua tests/members_layout_regression.lua [MembersView.lua] (run by scripts/check.sh).
-- luacheck: globals CreateFrame
local noop = function() end
local function widget()
    return setmetatable({
        SetPoint = function(self, _, relative)
            assert(self ~= relative, "self anchor")
        end,
        IsShown = function()
            return true
        end,
        GetWidth = function()
            return 800
        end,
        GetHeight = function()
            return 500
        end,
    }, {
        __index = function()
            return noop
        end,
    })
end
CreateFrame = widget
local addon = {
    Theme = {
        colors = {},
        label = widget,
        input = widget,
        setText = noop,
        textWidth = function()
            return 60
        end,
        sizes = { gap = 14, tableHeader = 30 },
    },
    Widgets = { button = widget },
    ProfileView = {},
    MemberDirectory = {},
    pageAvailable = function()
        return false
    end,
    L = setmetatable({}, {
        __index = function(_, key)
            return key
        end,
    }),
}
assert(loadfile(arg[1] or "Viperium/MembersView.lua"))("test", addon)
local view = setmetatable({
    filtersPanel = widget(),
    pane = widget(),
    heading = widget(),
    directoryPane = widget(),
    profileView = { pane = widget() },
    core = {
        visibleMembers = function()
            return { {}, {} }, true
        end,
        platform = { serverTime = noop },
    },
    tableHeader = widget(),
    listPanel = widget(),
    side = widget(),
    presence = widget(),
    membersSearch = widget(),
    needLabel = widget(),
    needChips = {},
    needs = {},
    membersRows = {},
}, addon.MembersView)
for _, key in ipairs({ "tank", "healer", "artisan", "near", "quests" }) do
    local chip = widget()
    chip.GetWidth = function()
        return 60
    end
    view.needChips[key] = chip
end
view:buildMemberFilters(view.filtersPanel)
local rendered = 0
function view:renderDirectory(members)
    assert(#members == 2 and math.ceil(#members / self.pageSize) == 1)
    rendered = rendered + 1
end
local normal = view.tableHeader.SetPoint
for i, open in ipairs({ false, true }) do
    view.filtersOpen = open
    view.tableHeader.SetPoint = function(self)
        self.SetPoint = normal
        error("injected header failure")
    end
    local ok, err = pcall(view.refresh, view)
    assert(not ok and err:find("injected header failure", 1, true), tostring(err))
    assert(view.layoutWidth == nil and rendered == 2 * (i - 1))
    view:refresh()
    assert(view.layoutWidth == 800 and view.layoutFilters == open)
    -- The "Mi serve" chips wrap below the search here (every mock is 800
    -- wide), and the open filters push the list down by one panel.
    assert(view.pageSize == (open and 5 or 8), tostring(view.pageSize))
    view:refresh()
    assert(rendered == 2 * i)
end
print("PASS first open and filter toggle recover and paginate")
