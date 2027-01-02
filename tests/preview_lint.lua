-- Layout lint over one preview dump (tests/preview.lua). Findings are stable
-- strings "<view> | <rule> | <detail>" so tests/preview_allowlist.txt can
-- list the accepted ones. Rules:
--   overlap   visible text over other text or a control of another group
--   outside   text or a control outside the window, or wider than its scroll clip
--   empty     a visible button with no text and no icon
--   wording   one thing with a plural ("1 missioni"), or a number that wants
--             another article ("dal 8 febbraio", "al 83%")
--   leftover  regions of another page's view while this page is shown
--   item      an item that does not answer to Shift and Ctrl as in the game
local Lint = {}

local controlKinds = { Button = true, CheckButton = true, DropdownButton = true, EditBox = true }

-- How solid a fill is: a rounded one is a tinted picture.
local function alphaOf(entry)
    local color = entry.slice and (entry.vertexColor or { 1, 1, 1, 1 }) or entry.color
    return color and color[4] or 0
end

local function short(text)
    text = (text or ""):gsub("\n", " "):gsub("%s+", " ")
    if #text > 40 then
        text = text:sub(1, 40):gsub("[\128-\191]*$", ""):gsub("[\192-\255]$", "") .. "…"
    end
    return text
end

-- Plurals in -i are told from their ending, the others are named.
local plurals = {
    ricette = true,
    ore = true,
    volte = true,
    ricompense = true,
    squadre = true,
    gare = true,
    magie = true,
    catture = true,
    righe = true,
    copie = true,
    aree = true,
    iarde = true,
    monete = true,
    migliorie = true,
    differenze = true,
}
local articles = { il = true, dal = true, al = true, del = true, nel = true, sul = true, col = true }

-- "1 missioni"; otto, ottanta, undici and uno want "l'", "dall'", "all'".
local function miswritten(text)
    text = " " .. text:lower()
    for word, accent in text:gmatch("[%s(]1 (%l+)([\128-\255]?)") do
        if accent == "" and (plurals[word] or #word > 3 and word:find("i$")) then
            return "1 " .. word
        end
    end
    for article, count in text:gmatch("%f[%a](%l+) (%d[%d%.]*)") do
        if articles[article] and (count:find("^8") or count:find("^11?%.?$") or count:find("^11%.%d")) then
            return article .. " " .. count
        end
    end
end

local function intersect(a, b)
    if not b then
        return a
    end
    local x1, y1 = math.max(a[1], b.x), math.max(a[2], b.y)
    local x2, y2 = math.min(a[1] + a[3], b.x + b.w), math.min(a[2] + a[4], b.y + b.h)
    return { x1, y1, x2 - x1, y2 - y1 }
end

local function overlapArea(a, b)
    local w = math.min(a[1] + a[3], b[1] + b[3]) - math.max(a[1], b[1])
    local h = math.min(a[2] + a[4], b[2] + b[4]) - math.max(a[2], b[2])
    return w, h
end

local function groupOf(region)
    local frame = region._parent
    local node = frame
    while node do
        if controlKinds[node._kind] and not node._builtin then
            return node
        end
        node = node._parent
    end
    return frame
end

-- A dialog covers the page on purpose: only regions on the same side of it
-- can overlap by mistake.
local function onDialog(region)
    while region do
        if region._strata == "FULLSCREEN_DIALOG" then
            return true
        end
        region = region._parent
    end
    return false
end

local function isDescendant(region, ancestor)
    while region do
        if region == ancestor then
            return true
        end
        region = region._parent
    end
    return false
end

-- A readable name for a control: its own text or the first text under it.
local function describe(client, control)
    local text = control.GetText and control:GetText()
    if text and text ~= "" then
        return control._kind .. " '" .. short(text) .. "'"
    end
    for _, object in ipairs(client.visibleTree(control)) do
        if object._kind == "FontString" and object._text and object._text ~= "" then
            return control._kind .. " '" .. short(object._text) .. "'"
        end
    end
    if control.tooltip then
        return control._kind .. " [" .. short(control.tooltip) .. "]"
    end
    return control._kind .. " (no text)"
end

function Lint.run(client, ui, regions, info)
    local findings, seen = {}, {}
    local function report(rule, detail)
        local line = info.view .. " | " .. rule .. " | " .. detail
        if not seen[line] then
            seen[line] = true
            findings[#findings + 1] = line
        end
    end
    local byId = {}
    for _, object in ipairs(client.visibleTree(ui.frame)) do
        byId[object._id] = object
    end

    -- Visible text boxes (the ink of the lines) and controls.
    local texts, controls = {}, {}
    for _, entry in ipairs(regions) do
        local region = byId[entry.id]
        if entry.kind == "FontString" and entry.text and entry.text:match("%S") then
            local x1, y1, x2, y2 = math.huge, math.huge, -math.huge, -math.huge
            for _, line in ipairs(entry.lines) do
                x1, y1 = math.min(x1, line.x), math.min(y1, line.y)
                x2, y2 = math.max(x2, line.x + line.w), math.max(y2, line.y + entry.size)
            end
            local box = { x1, y1, x2 - x1, y2 - y1 }
            local shown = intersect(box, entry.clip)
            if shown[3] > 0 and shown[4] > 0 then
                texts[#texts + 1] =
                    { region = region, box = shown, full = box, entry = entry, group = groupOf(region) }
            end
        end
    end
    for _, control in ipairs(client.controls(ui.frame)) do
        local left, bottom, width, height = client.resolve(control)
        if left and width > 1 and height > 1 then
            local wl, wb, _, wh = client.resolve(ui.frame)
            local rect = { left - wl, (wb + wh) - (bottom + height), width, height }
            -- The clip of the nearest scroll frames above the control.
            local clip
            local node = control._parent
            while node do
                if node._kind == "ScrollFrame" then
                    local sl, sb, sw, sh = client.resolve(node)
                    if sl then
                        local c = { x = sl - wl, y = (wb + wh) - (sb + sh), w = sw, h = sh }
                        if clip then
                            local r = intersect({ clip.x, clip.y, clip.w, clip.h }, c)
                            clip = { x = r[1], y = r[2], w = math.max(0, r[3]), h = math.max(0, r[4]) }
                        else
                            clip = c
                        end
                    end
                end
                node = node._parent
            end
            local shown = intersect(rect, clip)
            if shown[3] > 0 and shown[4] > 0 then
                controls[#controls + 1] = { region = control, box = shown, full = rect, clip = clip }
            end
        end
    end

    -- overlap (the cheap rectangle test first)
    local function overlaps(first, second)
        if onDialog(first.region) ~= onDialog(second.region) then
            return false
        end
        local w, h = overlapArea(first.box, second.box)
        return w > 2 and h > 2
    end
    for i = 1, #texts do
        local a = texts[i]
        for j = i + 1, #texts do
            local b = texts[j]
            -- Two controls overlapping are reported once, as controls.
            local bothControls = controlKinds[a.group._kind] and controlKinds[b.group._kind]
            if
                not bothControls
                and overlaps(a, b)
                and a.group ~= b.group
                and not isDescendant(a.group, b.group)
                and not isDescendant(b.group, a.group)
            then
                local first, second = short(a.entry.text), short(b.entry.text)
                if first > second then
                    first, second = second, first
                end
                report("overlap", "text '" .. first .. "' / text '" .. second .. "'")
            end
        end
        for _, c in ipairs(controls) do
            if
                not controlKinds[a.group._kind]
                and overlaps(a, c)
                and not isDescendant(a.region, c.region)
                and not isDescendant(c.region, a.group)
            then
                report("overlap", "text '" .. short(a.entry.text) .. "' / " .. describe(client, c.region))
            end
        end
    end
    for i = 1, #controls do
        local a = controls[i]
        for j = i + 1, #controls do
            local b = controls[j]
            if
                overlaps(a, b)
                and not isDescendant(a.region, b.region)
                and not isDescendant(b.region, a.region)
            then
                local first, second = describe(client, a.region), describe(client, b.region)
                if first > second then
                    first, second = second, first
                end
                report("overlap", first .. " / " .. second)
            end
        end
    end

    -- outside
    local function outside(box)
        return box[1] < -1
            or box[2] < -1
            or box[1] + box[3] > info.width + 1
            or box[2] + box[4] > info.height + 1
    end
    for _, t in ipairs(texts) do
        if outside(t.box) then
            report("outside", "text '" .. short(t.entry.text) .. "' leaves the window")
        end
        local clip = t.entry.clip
        if clip and (t.full[1] < clip.x - 1 or t.full[1] + t.full[3] > clip.x + clip.w + 1) then
            report("outside", "text '" .. short(t.entry.text) .. "' is wider than its scroll area")
        end
    end
    for _, c in ipairs(controls) do
        if outside(c.box) then
            report("outside", describe(client, c.region) .. " leaves the window")
        end
        local clip = c.clip
        if clip and (c.full[1] < clip.x - 1 or c.full[1] + c.full[3] > clip.x + clip.w + 1) then
            report("outside", describe(client, c.region) .. " is wider than its scroll area")
        end
    end

    -- empty
    local drawn = {}
    for _, entry in ipairs(regions) do
        drawn[entry.id] = entry
    end
    for _, c in ipairs(controls) do
        local control = c.region
        if control._kind == "Button" or control._kind == "DropdownButton" then
            local content = false
            for _, object in ipairs(client.visibleTree(control)) do
                local entry = drawn[object._id]
                if entry then
                    if
                        (entry.text and entry.text:match("%S"))
                        or (entry.texture and not entry.slice)
                        or entry.atlas
                        or (entry.builtin and entry.builtin ~= "dropdown" and entry.builtin ~= "dropdownBorder")
                        -- A drawn mark (a switch knob), not a fill or an edge line.
                        or (
                            alphaOf(entry) > 0
                            and entry.w > 2
                            and entry.h > 2
                            and entry.w < c.full[3] - 2
                            and entry.h < c.full[4] - 2
                        )
                    then
                        content = true
                        break
                    end
                end
            end
            if not content then
                local where = control._parent and describe(client, control._parent) or "?"
                report("empty", ("%s %dx%d in %s"):format(control._kind, c.full[3], c.full[4], where))
            end
        end
    end

    -- wording
    for _, t in ipairs(texts) do
        local wrong = miswritten(t.entry.text)
        if wrong then
            report("wording", "'" .. wrong .. "' in text '" .. short(t.entry.text) .. "'")
        end
    end

    -- leftover
    local tags = {}
    for _, entry in ipairs(regions) do
        local tag = entry.tag
        if tag and tag ~= "shell" and tag ~= info.viewName then
            tags[tag] = (tags[tag] or 0) + 1
        end
    end
    for tag in pairs(tags) do
        report("leftover", tag .. " is visible on this page")
    end
    table.sort(findings)
    return findings
end

--- The pictures of the items: a click with Ctrl on each of them asks the game
--- for the dressing room and does nothing else. For the page and for the windows
--- outside it.
function Lint.items(client, env, window, view)
    local findings, asked = {}, 0
    local before = { env.IsModifiedClick, env.HandleModifiedItemClick }
    function env.IsModifiedClick(action)
        return action == "DRESSUP"
    end
    function env.HandleModifiedItemClick()
        asked = asked + 1
    end
    for _, object in ipairs(client.visibleTree(window)) do
        if rawget(object, "itemLink") then
            local answers = asked
            local click = object:GetScript(object:HasScript("OnClick") and "OnClick" or "OnMouseUp")
            if click then
                click(object, "LeftButton")
            end
            if asked ~= answers + 1 then
                findings[#findings + 1] = view .. " | item | " .. describe(client, object)
            end
        end
    end
    env.IsModifiedClick, env.HandleModifiedItemClick = before[1], before[2]
    return findings
end

return Lint
