-- A geometry-aware simulation of the client widget API for the offline
-- preview (tests/preview.lua). It resolves anchors like the client does,
-- keeps paint order (strata, frame level, draw layer, sublevel), lays out
-- font strings with approximate Friz Quadrata metrics and dumps the visible
-- regions of a frame tree. It approximates; it is not the game client.
local Client = {}

-- Advance widths per 1000 em of DejaVu Sans, which runs within a few percent
-- of Friz Quadrata (GameFontNormal) on the owner's in-game screenshots.
-- The serif title font (Morpheus) runs about 11% narrower.
-- stylua: ignore
local advance = {
    [32] = 318, [33] = 401, [34] = 460, [35] = 838, [36] = 636, [37] = 950, [38] = 780, [39] = 275,
    [40] = 390, [41] = 390, [42] = 500, [43] = 838, [44] = 318, [45] = 361, [46] = 318, [47] = 337,
    [48] = 636, [49] = 636, [50] = 636, [51] = 636, [52] = 636, [53] = 636, [54] = 636, [55] = 636,
    [56] = 636, [57] = 636, [58] = 337, [59] = 337, [60] = 838, [61] = 838, [62] = 838, [63] = 531,
    [64] = 1000, [65] = 684, [66] = 686, [67] = 698, [68] = 770, [69] = 632, [70] = 575, [71] = 775,
    [72] = 752, [73] = 295, [74] = 295, [75] = 656, [76] = 557, [77] = 863, [78] = 748, [79] = 787,
    [80] = 603, [81] = 787, [82] = 695, [83] = 635, [84] = 611, [85] = 732, [86] = 684, [87] = 989,
    [88] = 685, [89] = 611, [90] = 685, [91] = 390, [92] = 337, [93] = 390, [94] = 838, [95] = 500,
    [96] = 500, [97] = 613, [98] = 635, [99] = 550, [100] = 635, [101] = 615, [102] = 352, [103] = 635,
    [104] = 634, [105] = 278, [106] = 278, [107] = 579, [108] = 278, [109] = 974, [110] = 634,
    [111] = 612, [112] = 635, [113] = 635, [114] = 411, [115] = 521, [116] = 392, [117] = 634,
    [118] = 592, [119] = 818, [120] = 592, [121] = 592, [122] = 525, [123] = 636, [124] = 337,
    [125] = 636, [126] = 838, [160] = 318, [183] = 318, [215] = 838, [8211] = 500, [8212] = 1000,
    [8216] = 318, [8217] = 318, [8220] = 518, [8221] = 518, [8226] = 590, [8230] = 1000, [8364] = 636,
    [8592] = 838, [8593] = 838, [8594] = 838, [8595] = 838, [8722] = 838,
}
local serifFactor = 0.89

local function codepoint(char)
    local a, b, c, d = char:byte(1, -1)
    if not b then
        return a
    elseif not c then
        return (a - 192) * 64 + (b - 128)
    elseif not d then
        return (a - 224) * 4096 + (b - 128) * 64 + (c - 128)
    end
    return (a - 240) * 262144 + (b - 128) * 4096 + (c - 128) * 64 + (d - 128)
end

local function charWidth(char, size, family)
    local cp = codepoint(char)
    local units = advance[cp]
    if not units then
        if cp >= 192 and cp <= 255 then
            -- Latin-1 letters: use the base vowel width, upper or lower case.
            units = cp < 224 and 700 or 615
        else
            units = cp > 0x2000 and 838 or 620
        end
    end
    local width = units * size / 1000
    if family == "serif" then
        width = width * serifFactor
    end
    return width
end

-- Parses client escape sequences into glyph runs: { char, color } items and
-- hard line breaks. Hyperlink codes are dropped, colors kept.
local function parseText(text, baseColor)
    local glyphs = {}
    local color = baseColor
    local i, n = 1, #text
    while i <= n do
        local c = text:sub(i, i)
        if c == "|" then
            local code = text:sub(i + 1, i + 1)
            if code == "|" then
                glyphs[#glyphs + 1] = { "|", color }
                i = i + 2
            elseif code == "c" and text:sub(i + 2, i + 9):match("^%x%x%x%x%x%x%x%x$") then
                local hex = text:sub(i + 2, i + 9)
                color = {
                    tonumber(hex:sub(3, 4), 16) / 255,
                    tonumber(hex:sub(5, 6), 16) / 255,
                    tonumber(hex:sub(7, 8), 16) / 255,
                    tonumber(hex:sub(1, 2), 16) / 255,
                }
                i = i + 10
            elseif code == "r" then
                color = baseColor
                i = i + 2
            elseif code == "H" then
                local close = text:find("|h", i + 2, true)
                i = close and close + 2 or n + 1
            elseif code == "h" then
                i = i + 2
            elseif code == "n" then
                glyphs[#glyphs + 1] = { "\n", color }
                i = i + 2
            elseif code == "T" or code == "A" then
                local close = text:find(code == "T" and "|t" or "|a", i + 2, true)
                glyphs[#glyphs + 1] = { "\1", color }
                i = close and close + 2 or n + 1
            else
                i = i + 1
            end
        else
            local char = text:match("^[%z\1-\127\194-\244][\128-\191]*", i)
            glyphs[#glyphs + 1] = { char, color }
            i = i + #char
        end
    end
    return glyphs
end

local function glyphWidth(glyph, size, family)
    if glyph[1] == "\1" then
        return size
    end
    return charWidth(glyph[1], size, family)
end

-- Lays out glyphs in lines no wider than `limit` (nil: unbounded).
local function breakLines(glyphs, size, family, limit, wrap, nonSpaceWrap)
    local lines, line, width = {}, {}, 0
    local function finish()
        lines[#lines + 1] = { glyphs = line, width = width }
        line, width = {}, 0
    end
    local i = 1
    while i <= #glyphs do
        local glyph = glyphs[i]
        if glyph[1] == "\n" then
            finish()
            i = i + 1
        elseif not limit or not wrap then
            line[#line + 1] = glyph
            width = width + glyphWidth(glyph, size, family)
            i = i + 1
        else
            -- One word (with its trailing spaces) at a time.
            local j, wordWidth, spaceWidth = i, 0, 0
            while j <= #glyphs and glyphs[j][1] ~= " " and glyphs[j][1] ~= "\n" do
                wordWidth = wordWidth + glyphWidth(glyphs[j], size, family)
                j = j + 1
            end
            local k = j
            while k <= #glyphs and glyphs[k][1] == " " do
                spaceWidth = spaceWidth + glyphWidth(glyphs[k], size, family)
                k = k + 1
            end
            if width > 0 and width + wordWidth > limit + 0.01 then
                -- Trailing spaces do not count toward the line width.
                while #line > 0 and line[#line][1] == " " do
                    width = width - glyphWidth(line[#line], size, family)
                    line[#line] = nil
                end
                finish()
            end
            if wordWidth > limit + 0.01 and (nonSpaceWrap or width == 0) then
                for m = i, j - 1 do
                    local w = glyphWidth(glyphs[m], size, family)
                    if width > 0 and width + w > limit + 0.01 then
                        finish()
                    end
                    line[#line + 1] = glyphs[m]
                    width = width + w
                end
            else
                for m = i, j - 1 do
                    line[#line + 1] = glyphs[m]
                end
                width = width + wordWidth
            end
            for m = j, k - 1 do
                line[#line + 1] = glyphs[m]
            end
            width = width + spaceWidth
            i = k
        end
    end
    finish()
    for _, entry in ipairs(lines) do
        while #entry.glyphs > 0 and entry.glyphs[#entry.glyphs][1] == " " do
            entry.width = entry.width - glyphWidth(entry.glyphs[#entry.glyphs], size, family)
            entry.glyphs[#entry.glyphs] = nil
        end
    end
    return lines
end

-- Cuts a line to `limit` and ends it with an ellipsis, as the client does.
local function truncate(line, size, family, limit)
    local dots = charWidth(".", size, family) * 3
    local glyphs, width = {}, 0
    for _, glyph in ipairs(line.glyphs) do
        local w = glyphWidth(glyph, size, family)
        if width + w + dots > limit + 0.01 then
            break
        end
        glyphs[#glyphs + 1] = glyph
        width = width + w
    end
    local color = line.glyphs[#glyphs + 1] and line.glyphs[#glyphs + 1][2] or (glyphs[#glyphs] or {})[2]
    for _ = 1, 3 do
        glyphs[#glyphs + 1] = { ".", color }
    end
    return { glyphs = glyphs, width = width + dots, truncated = true }
end

local stratas = {
    "WORLD",
    "BACKGROUND",
    "LOW",
    "MEDIUM",
    "HIGH",
    "DIALOG",
    "FULLSCREEN",
    "FULLSCREEN_DIALOG",
    "TOOLTIP",
}
local strataIndex = {}
for index, name in ipairs(stratas) do
    strataIndex[name] = index
end
local layerIndex = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3, OVERLAY = 4, HIGHLIGHT = 5 }
local buttonKinds = { Button = true, CheckButton = true, DropdownButton = true }

local function horizontal(point)
    if point:find("LEFT", 1, true) then
        return "L"
    elseif point:find("RIGHT", 1, true) then
        return "R"
    end
    return "C"
end

local function vertical(point)
    if point:find("TOP", 1, true) then
        return "T"
    elseif point:find("BOTTOM", 1, true) then
        return "B"
    end
    return "M"
end

local function familyOf(file)
    file = tostring(file or ""):upper()
    if file:find("MORPHEUS", 1, true) or file:find("SKURRI", 1, true) then
        return "serif"
    end
    return "body"
end

function Client.new(options)
    options = options or {}
    local client = {
        screenWidth = options.width or 1600,
        screenHeight = options.height or 1000,
        objects = {},
        generation = 0,
        timers = {},
        errors = {},
        missing = {},
        hovered = nil,
    }
    local objects = client.objects
    local memo, memoGeneration = {}, -1
    local env = {}
    client.env = env

    local function touch()
        client.generation = client.generation + 1
    end

    local Region = {}
    local regionMeta = { __index = Region }

    local function new(kind, parent, fields)
        local object = fields or {}
        object._kind = kind
        object._parent = parent
        object._points = {}
        object._pointOrder = {}
        object._shown = true
        object._alpha = 1
        object._scripts = {}
        object._events = {}
        object._children = {}
        if client.flushSizes then
            client.flushSizes()
        end
        object._id = #objects + 1
        object._tag = client.tag
        objects[#objects + 1] = object
        if parent then
            parent._children[#parent._children + 1] = object
        end
        return setmetatable(object, regionMeta)
    end
    client.new = new

    local UIParent =
        new("Frame", nil, { _name = "UIParent", _strata = "MEDIUM", _level = 0, _isScreen = true })
    env.UIParent = UIParent

    -- Geometry -----------------------------------------------------------

    local fontSize, textLayout
    local resolve

    local function stringSize(region, limit)
        local layout = textLayout(region, limit)
        return layout.width, layout.height
    end

    local resolving = {}
    function resolve(region)
        if region._isScreen then
            return 0, 0, client.screenWidth, client.screenHeight
        end
        if memoGeneration ~= client.generation then
            memo, memoGeneration = {}, client.generation
        end
        local cached = memo[region]
        if cached then
            if cached == false then
                return nil
            end
            return cached[1], cached[2], cached[3], cached[4]
        end
        if resolving[region] then
            return nil
        end
        resolving[region] = true
        local left, bottom, width, height = Region.computeRect(region)
        resolving[region] = nil
        if left then
            memo[region] = { left, bottom, width, height }
        else
            memo[region] = false
        end
        return left, bottom, width, height
    end

    -- How large the units of a region are on the screen: frames can be scaled, and
    -- each lays out what it holds in its own units, as in the client.
    local function scaleOf(region)
        local scale = 1
        while region do
            scale = scale * (region._frameScale or 1)
            region = region._parent
        end
        return scale
    end

    -- The place of a region on the screen.
    local function onScreen(region)
        local left, bottom, width, height = resolve(region)
        if left then
            local scale = scaleOf(region)
            return left * scale, bottom * scale, width * scale, height * scale
        end
    end
    client.resolve = onScreen

    -- The same, in the units of another region.
    local function seenFrom(region, other)
        local left, bottom, width, height = resolve(other)
        if left then
            local scale = scaleOf(other) / scaleOf(region)
            return left * scale, bottom * scale, width * scale, height * scale
        end
    end

    local function explicitWidth(region)
        local w = region._width and region._width * (region._scale or 1)
        if region._kind == "FontString" and w == 0 then
            return nil
        end
        return w
    end

    function Region.computeRect(region)
        local scroll = region._scrollParent
        if scroll then
            local sl, sb, _, sh = seenFrom(region, scroll)
            if not sl then
                return nil
            end
            local w, h = region._width or 0, region._height or 0
            local unit = scaleOf(scroll) / scaleOf(region)
            local top = sb + sh + (scroll._verticalScroll or 0) * unit
            return sl - (scroll._horizontalScroll or 0) * unit, top - h, w, h
        end
        if #region._pointOrder == 0 then
            return nil
        end
        local hx, vy = {}, {}
        for _, name in ipairs(region._pointOrder) do
            local anchor = region._points[name]
            local relative = anchor.relative
            local rl, rb, rw, rh = seenFrom(region, relative)
            if not rl then
                return nil
            end
            local rp = anchor.relativePoint
            local h, v = horizontal(rp), vertical(rp)
            local x = h == "L" and rl or h == "R" and rl + rw or rl + rw / 2
            local y = v == "B" and rb or v == "T" and rb + rh or rb + rh / 2
            hx[horizontal(name)] = x + anchor.x * (region._scale or 1)
            vy[vertical(name)] = y + anchor.y * (region._scale or 1)
        end
        local left, width
        if hx.L and hx.R then
            left, width = hx.L, hx.R - hx.L
        elseif hx.L and hx.C and not explicitWidth(region) then
            left, width = hx.L, 2 * (hx.C - hx.L)
        elseif hx.R and hx.C and not explicitWidth(region) then
            width = 2 * (hx.R - hx.C)
            left = hx.R - width
        else
            width = explicitWidth(region)
            if not width then
                if region._kind == "FontString" then
                    width = stringSize(region, nil)
                else
                    width = 0
                end
            end
            if hx.L then
                left = hx.L
            elseif hx.R then
                left = hx.R - width
            else
                left = hx.C - width / 2
            end
        end
        local bottom, height
        if vy.T and vy.B then
            bottom, height = vy.B, vy.T - vy.B
        else
            height = region._height and region._height * (region._scale or 1)
            if not height then
                if region._kind == "FontString" then
                    local constrained = (hx.L and hx.R) or explicitWidth(region)
                    local _, h = stringSize(region, constrained and width or nil)
                    height = h
                else
                    height = 0
                end
            end
            if vy.B then
                bottom = vy.B
            elseif vy.T then
                bottom = vy.T - height
            else
                bottom = vy.M - height / 2
            end
        end
        return left, bottom, math.max(0, width), math.max(0, height)
    end

    -- Like the game client, refuse an anchor to a region that depends on this
    -- one: through its own anchors, or because it is a texture or font string
    -- owned by this frame (the rule of tests/ui_smoke.lua).
    local function dependsOn(region, target, seen)
        if region == target then
            return true
        end
        if seen[region] then
            return false
        end
        seen[region] = true
        if region._isRegion and region._parent and dependsOn(region._parent, target, seen) then
            return true
        end
        for _, name in ipairs(region._pointOrder or {}) do
            if dependsOn(region._points[name].relative, target, seen) then
                return true
            end
        end
        return false
    end

    local validPoints = {
        TOPLEFT = true,
        TOP = true,
        TOPRIGHT = true,
        LEFT = true,
        CENTER = true,
        RIGHT = true,
        BOTTOMLEFT = true,
        BOTTOM = true,
        BOTTOMRIGHT = true,
    }

    local function setAnchor(self, point, relative, relativePoint, x, y)
        point = tostring(point):upper()
        relativePoint = tostring(relativePoint or point):upper()
        assert(validPoints[point], "invalid anchor point " .. point)
        assert(validPoints[relativePoint], "invalid relative point " .. relativePoint)
        if type(relative) == "string" then
            relative = env[relative] or env._G and env._G[relative]
        end
        if relative == nil then
            relative = self._parent or UIParent
        end
        if getmetatable(relative) ~= regionMeta then
            error("SetPoint: the relative region is not a widget (" .. tostring(relative) .. ")", 3)
        end
        if dependsOn(relative, self, {}) then
            error(
                "Action[SetPoint] failed because[Cannot anchor to a region dependent on it]: attempted from: "
                    .. tostring(self._kind)
                    .. ":SetPoint.",
                3
            )
        end
        if not self._points[point] then
            self._pointOrder[#self._pointOrder + 1] = point
        end
        self._points[point] = { relative = relative, relativePoint = relativePoint, x = x or 0, y = y or 0 }
        touch()
    end

    function Region:SetPoint(point, ...)
        local count = select("#", ...)
        local a, b, c, d = ...
        if count == 0 then
            return setAnchor(self, point, nil, point, 0, 0)
        elseif type(a) == "number" then
            -- The client takes two offsets or none: with one alone it moves nothing.
            assert(type(b) == "number", "SetPoint with one offset")
            return setAnchor(self, point, nil, point, a, b)
        elseif type(b) == "string" then
            assert(c == nil or type(d) == "number", "SetPoint with one offset")
            return setAnchor(self, point, a, b, c, d)
        elseif type(b) == "number" then
            assert(type(c) == "number", "SetPoint with one offset")
            return setAnchor(self, point, a, point, b, c)
        end
        return setAnchor(self, point, a, point, 0, 0)
    end

    function Region:SetAllPoints(relative)
        if relative == true or relative == nil then
            relative = self._parent or UIParent
        end
        setAnchor(self, "TOPLEFT", relative, "TOPLEFT", 0, 0)
        setAnchor(self, "BOTTOMRIGHT", relative, "BOTTOMRIGHT", 0, 0)
    end

    function Region:ClearAllPoints()
        self._points, self._pointOrder = {}, {}
        touch()
    end

    function Region:GetNumPoints()
        return #self._pointOrder
    end

    function Region:GetPoint(index)
        local name = self._pointOrder[index or 1]
        if name then
            local anchor = self._points[name]
            return name, anchor.relative, anchor.relativePoint, anchor.x, anchor.y
        end
    end

    function Region:SetSize(width, height)
        self._width, self._height = width, height
        touch()
    end

    function Region:SetWidth(width)
        self._width = width
        touch()
    end

    function Region:SetHeight(height)
        self._height = height
        touch()
    end

    -- Reading a size makes the client lay out what is pending, so the
    -- OnSizeChanged handlers of frames still being built run at that point.
    -- The real client does it for the frames the read depends on. Here, while
    -- a view is built, every read and every new widget does it for all the
    -- frames made since `client.buildingFrom`: the worst order a page can meet.
    local scripted, scrolling, notifySize, notifyRange = {}, {}, nil, nil
    local flushing, flushed
    local function flushSizes()
        if not client.buildingFrom or flushing or flushed == client.generation then
            return
        end
        flushing = true
        flushed = client.generation
        local frames = {}
        for object in pairs(scripted) do
            if object._id >= client.buildingFrom and object._scripts.OnSizeChanged then
                frames[#frames + 1] = object
            end
        end
        table.sort(frames, function(a, b)
            return a._id < b._id
        end)
        for _, object in ipairs(frames) do
            notifySize(object)
        end
        flushing = false
    end

    client.flushSizes = flushSizes

    function Region:GetWidth()
        flushSizes()
        local _, _, width = resolve(self)
        if width then
            return width
        end
        if self._kind == "FontString" then
            return (stringSize(self, explicitWidth(self)))
        end
        return self._width or 0
    end

    function Region:GetHeight()
        flushSizes()
        local _, _, _, height = resolve(self)
        if height then
            return height
        end
        if self._kind == "FontString" then
            local _, h = stringSize(self, explicitWidth(self))
            return h
        end
        return self._height or 0
    end

    function Region:GetSize()
        return self:GetWidth(), self:GetHeight()
    end

    function Region:GetRect()
        return resolve(self)
    end

    function Region:GetLeft()
        local left = resolve(self)
        return left
    end

    function Region:GetBottom()
        local _, bottom = resolve(self)
        return bottom
    end

    function Region:GetRight()
        local left, _, width = resolve(self)
        return left and left + width
    end

    function Region:GetTop()
        local _, bottom, _, height = resolve(self)
        return bottom and bottom + height
    end

    function Region:GetCenter()
        local left, bottom, width, height = resolve(self)
        if left then
            return left + width / 2, bottom + height / 2
        end
    end

    function Region:GetEffectiveScale()
        return scaleOf(self)
    end

    function Region:GetScale()
        return self._isRegion and (self._scale or 1) or self._frameScale or 1
    end

    -- Visibility and hierarchy ----------------------------------------------

    function Region:IsShown()
        return self._shown
    end

    function Region:IsVisible()
        local region = self
        while region do
            if not region._shown then
                return false
            end
            region = region._parent
        end
        return true
    end

    local function fireVisibility(region, script)
        if region._scripts[script] then
            region._scripts[script](region)
        end
        for _, child in ipairs(region._children) do
            if child._shown and not child._isRegion then
                fireVisibility(child, script)
            end
        end
    end

    function Region:Show()
        if not self._shown then
            self._shown = true
            if self:IsVisible() then
                fireVisibility(self, "OnShow")
            end
        end
    end

    function Region:Hide()
        if self._shown then
            local was = self:IsVisible()
            self._shown = false
            if was then
                fireVisibility(self, "OnHide")
            end
        end
    end

    function Region:SetShown(shown)
        if shown then
            self:Show()
        else
            self:Hide()
        end
    end

    function Region:GetParent()
        return self._parent
    end

    function Region:SetParent(parent)
        if self._parent then
            for index, child in ipairs(self._parent._children) do
                if child == self then
                    table.remove(self._parent._children, index)
                    break
                end
            end
        end
        self._parent = parent
        if parent then
            parent._children[#parent._children + 1] = self
        end
        touch()
    end

    function Region:GetChildren()
        local list = {}
        for _, child in ipairs(self._children) do
            if not child._isRegion then
                list[#list + 1] = child
            end
        end
        return unpack(list)
    end

    function Region:GetRegions()
        local list = {}
        for _, child in ipairs(self._children) do
            if child._isRegion then
                list[#list + 1] = child
            end
        end
        return unpack(list)
    end

    function Region:SetAlpha(alpha)
        self._alpha = alpha
    end

    function Region:GetAlpha()
        return self._alpha
    end

    function Region:GetName()
        return self._name
    end

    function Region:GetDebugName()
        return self._name or tostring(self._kind) .. "#" .. self._id
    end

    function Region:GetObjectType()
        return self._kind
    end

    function Region:IsObjectType(kind)
        return self._kind == kind
            or (kind == "Frame" and not self._isRegion)
            or (kind == "Button" and buttonKinds[self._kind])
    end

    function Region.IsForbidden()
        return false
    end

    function Region.IsMouseOver(region)
        return client.hovered == region
    end

    -- Frames -----------------------------------------------------------------

    function Region:SetFrameStrata(strata)
        if strataIndex[strata] then
            self._strata = strata
        end
    end

    function Region:GetFrameStrata()
        local region = self
        while region do
            if region._strata then
                return region._strata
            end
            region = region._parent
        end
        return "MEDIUM"
    end

    -- What is inside keeps its distance, as in the client.
    local function lift(region, by)
        for _, child in ipairs(region._children) do
            if child._level then
                child._level = child._level + by
            end
            lift(child, by)
        end
    end

    function Region:SetFrameLevel(level)
        assert(type(level) == "number")
        local by = level - self:GetFrameLevel()
        self._level = level
        if by ~= 0 then
            lift(self, by)
        end
    end

    function Region:GetFrameLevel()
        if self._level then
            return self._level
        end
        if self._parent then
            local parentLevel = self._parent:GetFrameLevel()
            -- A child that sets its own strata starts again from its parent.
            return parentLevel + 1
        end
        return 0
    end

    function Region:RegisterEvent(event)
        self._events[event] = true
        return true
    end

    function Region:UnregisterEvent(event)
        self._events[event] = nil
    end

    function Region:UnregisterAllEvents()
        self._events = {}
    end

    function Region:IsEventRegistered(event)
        return self._events[event] == true
    end

    local function register(self, script)
        if script == "OnUpdate" or script == "OnSizeChanged" then
            scripted[self] = true
        end
    end

    function Region:SetScript(script, fn)
        self._scripts[script] = fn
        register(self, script)
    end

    function Region:GetScript(script)
        return self._scripts[script]
    end

    function Region:HasScript(script)
        return script ~= "OnClick" or buttonKinds[self._kind] == true
    end

    function Region:HookScript(script, fn)
        register(self, script)
        local before = self._scripts[script]
        self._scripts[script] = function(...)
            if before then
                before(...)
            end
            fn(...)
        end
    end

    local function addRegion(self, kind, name, layer, inherits, sublevel)
        local region = new(kind, self, {
            _name = name,
            _isRegion = true,
            _layer = layer or "ARTWORK",
            _sublevel = sublevel or 0,
        })
        if name then
            env[name] = region
        end
        return region, inherits
    end

    function Region:CreateTexture(name, layer, inherits, sublevel)
        local texture = addRegion(self, "Texture", name, layer, inherits, sublevel)
        return texture
    end

    -- A line fills the frame it is measured from; the renderer draws the segment.
    function Region:CreateLine(name, layer, inherits, sublevel)
        local line = addRegion(self, "Line", name, layer, inherits, sublevel)
        line._line = { 0, 0, 0, 0, 1 }
        line:SetAllPoints()
        return line
    end

    function Region:SetStartPoint(point, _, x, y)
        assert(point == "TOPLEFT")
        self._line[1], self._line[2] = x, -y
    end

    function Region:SetEndPoint(point, _, x, y)
        assert(point == "TOPLEFT")
        self._line[3], self._line[4] = x, -y
    end

    function Region:SetThickness(value)
        self._line[5] = value
    end

    local applyFontObject
    function Region:CreateFontString(name, layer, inherits)
        local text = addRegion(self, "FontString", name, layer, nil, 0)
        text._justifyH, text._justifyV = "CENTER", "MIDDLE"
        text._wordWrap = true
        text._spacing = 0
        applyFontObject(text, inherits or "GameFontNormal")
        return text
    end

    function Region:SetBackdrop(backdrop)
        self._backdrop = backdrop
        if backdrop and not self._backdropFill then
            self._backdropFill = self:CreateTexture(nil, "BACKGROUND", nil, -8)
            self._backdropFill._internal = true
            local inset = type(backdrop.insets) == "table" and backdrop.insets.left or 0
            self._backdropFill:SetPoint("TOPLEFT", inset, -inset)
            self._backdropFill:SetPoint("BOTTOMRIGHT", -inset, inset)
            self._backdropFill:SetColorTexture(1, 1, 1, backdrop.bgFile and 1 or 0)
        end
        if self._backdropFill then
            self._backdropFill:SetShown(backdrop ~= nil and backdrop.bgFile ~= nil)
        end
    end

    function Region:SetBackdropColor(r, g, b, a)
        if self._backdropFill then
            self._backdropFill:SetColorTexture(r, g, b, a or 1)
        end
    end

    function Region:SetBackdropBorderColor(r, g, b, a)
        self._backdropBorder = { r, g, b, a or 1 }
    end

    function Region:SetMovable(value)
        self._movable = value
    end

    function Region.StartMoving() end
    function Region.StopMovingOrSizing() end
    function Region.StartSizing() end

    function Region:EnableMouse(value)
        self._mouse = value ~= false
    end

    -- A button hears the mouse unless told not to.
    function Region:IsMouseEnabled()
        if self._mouse == nil then
            return self._kind ~= "Frame"
        end
        return self._mouse
    end

    function Region:Click(...)
        if self._scripts.OnClick and self:IsEnabled() then
            self._scripts.OnClick(self, ...)
        end
    end

    -- Buttons -------------------------------------------------------------------

    local function buttonText(self)
        if not self._fontString then
            local text = self:CreateFontString(nil, "ARTWORK", self._normalFont or "GameFontNormal")
            text:SetPoint("CENTER")
            text._internal = true
            self._fontString = text
        end
        return self._fontString
    end

    function Region:SetFontString(text)
        self._fontString = text
    end

    function Region:GetFontString()
        return self._fontString
    end

    function Region:SetText(value)
        if value == nil then
            value = ""
        end
        value = tostring(value)
        if self._kind == "FontString" then
            if self._text ~= value then
                self._text = value
                touch()
            end
        elseif self._kind == "EditBox" then
            self._text = value
            self:editLabel():SetText(value)
            if self._scripts.OnTextChanged then
                self._scripts.OnTextChanged(self, false)
            end
        elseif self._kind == "DropdownButton" then
            self._overrideText = value
            self:refreshDropdown()
        else
            buttonText(self):SetText(value)
        end
    end

    function Region:SetFormattedText(pattern, ...)
        self:SetText(pattern:format(...))
    end

    function Region:GetText()
        if self._kind == "FontString" or self._kind == "EditBox" then
            return self._text
        elseif self._kind == "DropdownButton" then
            return self._dropdownText and self._dropdownText._text
        end
        return self._fontString and self._fontString._text
    end

    function Region:GetTextWidth()
        return self._fontString and self._fontString:GetStringWidth() or 0
    end

    local function stateFont(self)
        local object = self._enabled == false and self._disabledFont or self._normalFont
        if object and self._fontString then
            applyFontObject(self._fontString, object)
        end
    end

    function Region:SetNormalFontObject(object)
        self._normalFont = object
        if self._enabled ~= false then
            stateFont(self)
        end
    end

    function Region:SetDisabledFontObject(object)
        self._disabledFont = object
        if self._enabled == false then
            stateFont(self)
        end
    end

    function Region:SetHighlightFontObject(object)
        self._highlightFont = object
    end

    -- As in the game: the font of the state first, then the script.
    function Region:SetEnabled(enabled)
        enabled = enabled and true or false
        local changed = (self._enabled ~= false) ~= enabled
        self._enabled = enabled
        if changed then
            stateFont(self)
            local script = self._scripts[enabled and "OnEnable" or "OnDisable"]
            if script then
                script(self)
            end
        end
    end

    function Region:Enable()
        self:SetEnabled(true)
    end

    function Region:Disable()
        self:SetEnabled(false)
    end

    function Region:IsEnabled()
        return self._enabled ~= false
    end

    local function stateTexture(self, key, layer, asset)
        local texture = asset
        if type(asset) ~= "table" then
            texture = self[key] or self:CreateTexture(nil, layer)
            texture:ClearAllPoints()
            texture:SetAllPoints()
            if asset ~= nil then
                texture:SetTexture(asset)
            end
        else
            texture._layer = layer
        end
        self[key] = texture
        return texture
    end

    function Region:SetNormalTexture(asset)
        stateTexture(self, "_normalTexture", "ARTWORK", asset)
    end

    function Region:SetPushedTexture(asset)
        stateTexture(self, "_pushedTexture", "ARTWORK", asset).pushed = true
    end

    function Region:SetDisabledTexture(asset)
        stateTexture(self, "_disabledTexture", "ARTWORK", asset).pushed = true
    end

    function Region:SetHighlightTexture(asset)
        stateTexture(self, "_highlightTexture", "HIGHLIGHT", asset)
    end

    function Region:GetNormalTexture()
        return self._normalTexture
    end

    function Region:GetHighlightTexture()
        return self._highlightTexture
    end

    function Region:SetChecked(checked)
        self._checked = checked and true or false
        if self._checkMark then
            self._checkMark:SetShown(self._checked)
        end
    end

    function Region:GetChecked()
        return self._checked
    end

    -- Dropdowns: the selection text comes from the menu generator, as the
    -- client's WowStyle1DropdownTemplate does.
    local function describe(entries)
        local description = { entries = entries }
        local function add(kind, text, isSelected, callback, data)
            local entry =
                { kind = kind, text = text, isSelected = isSelected, callback = callback, data = data }
            entries[#entries + 1] = entry
            local child = describe({})
            entry.description = child
            child.entry = entry
            function child.SetEnabled() end
            function child.SetTooltip() end
            function child.SetData() end
            function child.SetResponse() end
            function child.SetShouldRespondIfSubmenu() end
            function child.AddInitializer() end
            function child.SetRadio() end
            function child.SetIsSelected() end
            function child.SetTitleAndTextTooltip() end
            function child.CreateRadio(_, ...)
                return add("radio", ...)
            end
            child.CreateButton = description.CreateButton
            child.CreateTitle = description.CreateTitle
            child.CreateDivider = description.CreateDivider
            child.CreateCheckbox = description.CreateCheckbox
            child.CreateSpacer = description.CreateSpacer
            child.SetScrollMode = description.SetScrollMode
            child.CreateTemplate = description.CreateTemplate
            return child
        end
        function description.CreateRadio(_, text, isSelected, callback, data)
            return add("radio", text, isSelected, callback, data)
        end
        function description.CreateCheckbox(_, text, isSelected, callback, data)
            return add("checkbox", text, isSelected, callback, data)
        end
        function description.CreateButton(_, text, callback, data)
            return add("button", text, nil, callback, data)
        end
        function description.CreateTitle(_, text)
            return add("title", text)
        end
        function description.CreateDivider()
            return add("divider")
        end
        function description.CreateSpacer()
            return add("spacer")
        end
        function description.CreateTemplate()
            return add("template")
        end
        function description.SetScrollMode() end
        function description.SetTag() end
        function description.SetMinimumWidth() end
        return description
    end

    function Region:SetupMenu(generator)
        self._menuGenerator = generator
        -- Blizzard_Menu reads the button width while it registers the menu.
        self:GetWidth()
        self:refreshDropdown()
    end

    function Region:GenerateMenu()
        self:refreshDropdown()
    end

    function Region:SetDefaultText(text)
        self._defaultText = text
        self:refreshDropdown()
    end

    function Region:SetSelectionText(formatter)
        self._selectionText = formatter
        self:refreshDropdown()
    end

    function Region:OverrideText(text)
        self._overrideText = text
        self:refreshDropdown()
    end

    function Region:menuEntries()
        local entries = {}
        if self._menuGenerator then
            local ok, problem = pcall(self._menuGenerator, self, describe(entries))
            if not ok then
                client.errors[#client.errors + 1] = "dropdown generator: " .. tostring(problem)
            end
        end
        return entries
    end

    function Region:refreshDropdown()
        if self._kind ~= "DropdownButton" or not self._dropdownText then
            return
        end
        local selections = {}
        local function walk(entries)
            for _, entry in ipairs(entries) do
                if
                    (entry.kind == "radio" or entry.kind == "checkbox")
                    and type(entry.isSelected) == "function"
                then
                    local ok, selected = pcall(entry.isSelected, entry.data)
                    if ok and selected then
                        selections[#selections + 1] = entry.description
                    end
                end
                walk(entry.description.entries)
            end
        end
        walk(self:menuEntries())
        local text = self._overrideText
        if not text and #selections > 0 then
            if self._selectionText then
                local ok, value = pcall(self._selectionText, selections)
                text = ok and value or nil
            end
            local texts = {}
            for index, selection in ipairs(selections) do
                texts[index] = selection.entry.text
            end
            text = text or table.concat(texts, ", ")
        end
        self._dropdownText:SetText(text or self._defaultText or "")
    end

    -- Edit boxes -----------------------------------------------------------------

    function Region:editLabel()
        if not self._label then
            local label = self:CreateFontString(nil, "OVERLAY", self._fontObject or "ChatFontNormal")
            label._internal = true
            label:SetJustifyH(self._justifyH or "LEFT")
            label:SetWordWrap(self._multiLine == true)
            self._label = label
            self:placeEditLabel()
        end
        return self._label
    end

    function Region:placeEditLabel()
        local label = self._label
        if not label then
            return
        end
        local insets = self._textInsets or { 0, 0, 0, 0 }
        label:ClearAllPoints()
        if self._multiLine then
            label:SetPoint("TOPLEFT", insets[1], -insets[3])
            label:SetPoint("TOPRIGHT", -insets[2], -insets[3])
        else
            label:SetPoint("LEFT", insets[1], 0)
            label:SetPoint("RIGHT", -insets[2], 0)
        end
    end

    function Region:SetTextInsets(left, right, top, bottom)
        self._textInsets = { left or 0, right or 0, top or 0, bottom or 0 }
        self:placeEditLabel()
    end

    function Region:SetMultiLine(value)
        self._multiLine = value and true or false
        if self._label then
            self._label:SetWordWrap(self._multiLine)
            self:placeEditLabel()
        end
    end

    function Region:GetNumber()
        return tonumber(self._text or "") or 0
    end

    function Region:SetFocus()
        client.focus = self
    end

    function Region:ClearFocus()
        if client.focus == self then
            client.focus = nil
        end
    end

    function Region:SetNumeric(numeric)
        self._numeric = numeric
    end

    function Region:IsNumeric()
        return self._numeric == true
    end

    function Region:HasFocus()
        return client.focus == self
    end

    -- Scroll frames -----------------------------------------------------------------

    function Region:SetScrollChild(child)
        if self._scrollChild and self._scrollChild ~= child then
            self._scrollChild._scrollParent = nil
        end
        self._scrollChild = child
        scrolling[self] = true
        child._scrollParent = self
        child:SetParent(self)
        touch()
    end

    function Region:GetScrollChild()
        return self._scrollChild
    end

    -- A slider's thumb: the scroll frame positions it (SetVerticalScroll).
    function Region:SetThumbTexture(texture)
        if type(texture) == "table" then
            self._thumb = texture
        end
    end

    function Region:GetThumbTexture()
        return self._thumb
    end

    -- As the client measured it last: between frames, or when asked to.
    function Region:GetVerticalScrollRange()
        return self._scrollRange or 0
    end

    function Region:SetVerticalScroll(offset)
        self._verticalScroll = offset or 0
        touch()
        local bar = self.ScrollBar
        if bar and bar._thumb then
            local range = self:GetVerticalScrollRange()
            local track = math.max(0, bar:GetHeight() - 24)
            bar._thumb:ClearAllPoints()
            bar._thumb:SetPoint("TOP", 0, range > 0 and -track * math.min(1, (offset or 0) / range) or 0)
        end
        if self._scripts.OnVerticalScroll then
            self._scripts.OnVerticalScroll(self, offset)
        end
    end

    function Region:GetVerticalScroll()
        return self._verticalScroll or 0
    end

    function Region:SetHorizontalScroll(offset)
        self._horizontalScroll = offset or 0
        touch()
    end

    function Region:GetHorizontalScroll()
        return self._horizontalScroll or 0
    end

    function Region:UpdateScrollChildRect()
        notifyRange(self)
    end

    -- Textures ----------------------------------------------------------------------

    function Region:SetColorTexture(r, g, b, a)
        self._color = { r or 1, g or 1, b or 1, a or 1 }
        self._file, self._atlas, self._gradient = nil, nil, nil
    end

    function Region:SetTexture(asset)
        self._file, self._atlas, self._color, self._gradient = asset, nil, nil, nil
        return true
    end

    function Region:GetTexture()
        return self._file
    end

    function Region:SetAtlas(atlas, useSize)
        self._atlas, self._file, self._color = atlas, nil, nil
        if useSize then
            self._width, self._height = self._width or 16, self._height or 16
        end
        return true
    end

    -- The only masks of the addon are round.
    function Region:CreateMaskTexture()
        local mask = self:CreateTexture()
        mask:Hide()
        mask.Show = function() end
        return mask
    end

    function Region:AddMaskTexture()
        self._round = true
    end

    function Region:SetTexCoord(...)
        local count = select("#", ...)
        if count == 4 then
            self._texCoord = { ... }
        elseif count == 8 then
            local ulx, uly, _, _, _, _, lrx, lry = ...
            self._texCoord = { ulx, lrx, uly, lry }
        end
    end

    function Region.SetDesaturated(region, on)
        region._desaturated = on and true or nil
    end

    function Region:SetVertexColor(r, g, b, a)
        self._vertexColor = { r or 1, g or 1, b or 1, a or 1 }
        self._gradient = nil
    end

    function Region:GetVertexColor()
        return unpack(self._vertexColor or { 1, 1, 1, 1 })
    end

    -- The corners of a texture that the client keeps while it stretches the rest.
    function Region:SetTextureSliceMargins(left, top, right, bottom)
        self._slice = { left, top, right, bottom }
    end

    function Region:ClearTextureSlice()
        self._slice = nil
    end

    -- A texture has a scale of its own; that of a frame is for all it holds.
    function Region:SetScale(scale)
        if self._isRegion then
            self._scale = scale
        else
            self._frameScale = scale
        end
        touch()
    end

    function Region:SetRotation(radians)
        self._rotation = radians
    end

    local function colorValues(color)
        if type(color) ~= "table" then
            return { 1, 1, 1, 1 }
        end
        if color.GetRGBA then
            return { color:GetRGBA() }
        end
        return {
            color.r or color[1] or 1,
            color.g or color[2] or 1,
            color.b or color[3] or 1,
            color.a or color[4] or 1,
        }
    end

    function Region:SetGradient(orientation, from, to)
        self._gradient = { orientation, colorValues(from), colorValues(to) }
    end

    function Region:SetDrawLayer(layer, sublevel)
        self._layer = layer or self._layer
        self._sublevel = sublevel or self._sublevel
    end

    function Region:GetDrawLayer()
        return self._layer, self._sublevel
    end

    -- Font strings -----------------------------------------------------------------

    local fontObjects = {}
    local function fontObject(name, file, size, color, flags)
        local object =
            { isFont = true, name = name, file = file, size = size, color = color, flags = flags or "" }
        fontObjects[name] = object
        env[name] = object
        return object
    end
    local friz = "Fonts\\FRIZQT__.TTF"
    local gold, white, grey = { 1, 0.82, 0, 1 }, { 1, 1, 1, 1 }, { 0.5, 0.5, 0.5, 1 }
    fontObject("GameFontNormal", friz, 12, gold)
    fontObject("GameFontNormalSmall", friz, 10, gold)
    fontObject("GameFontNormalLarge", friz, 16, gold)
    fontObject("GameFontNormalHuge", friz, 20, gold)
    fontObject("GameFontHighlight", friz, 12, white)
    fontObject("GameFontHighlightSmall", friz, 10, white)
    fontObject("GameFontHighlightLarge", friz, 16, white)
    fontObject("GameFontHighlightMedium", friz, 14, white)
    fontObject("GameFontDisable", friz, 12, grey)
    fontObject("GameFontDisableSmall", friz, 10, grey)
    fontObject("GameFontBlack", friz, 12, { 0, 0, 0, 1 })
    fontObject("GameFontWhite", friz, 12, white)
    fontObject("GameFontGreen", friz, 12, { 0.1, 1, 0.1, 1 })
    fontObject("GameFontRed", friz, 12, { 1, 0.1, 0.1, 1 })
    fontObject("ChatFontNormal", "Fonts\\ARIALN.TTF", 14, white)
    fontObject("ChatFontSmall", "Fonts\\ARIALN.TTF", 12, white)
    fontObject("SystemFont_Med1", friz, 12, white)
    client.fontObjects = fontObjects

    local FontObject = {}
    FontObject.__index = FontObject
    function FontObject:SetFont(file, size, flags)
        self._file, self.size, self.flags = file, size, flags
    end
    function FontObject:GetFont()
        return self._file, self.size, self.flags
    end
    function FontObject:SetTextColor(r, g, b, a)
        self._color = { r, g, b, a or 1 }
    end
    function FontObject:GetTextColor()
        return unpack(self._color)
    end
    function FontObject:CopyFontObject(other)
        if type(other) == "string" then
            other = fontObjects[other]
        end
        if other then
            self._file, self.size, self.flags, self._color = other.file, other.size, other.flags, other.color
        end
    end
    FontObject.SetShadowColor = function() end
    FontObject.SetShadowOffset = function() end
    FontObject.SetJustifyH = function() end
    FontObject.SetJustifyV = function() end
    FontObject.SetSpacing = function() end
    for _, object in pairs(fontObjects) do
        setmetatable(object, FontObject)
    end
    env.CreateFont = function(name)
        local object = setmetatable(fontObject(name, friz, 12, white), FontObject)
        return object
    end

    function applyFontObject(region, object)
        if type(object) == "string" then
            object = fontObjects[object]
        end
        if type(object) ~= "table" then
            return
        end
        region._fontObjectRef = object
        region._fontFile, region._fontSize, region._fontFlags = object._file, object.size, object.flags
        region._textColor = { unpack(object._color or white) }
        touch()
    end
    client.applyFontObject = applyFontObject

    function Region:SetFontObject(object)
        if self._kind == "EditBox" then
            self._fontObject = object
            if self._label then
                applyFontObject(self._label, object)
            end
            return
        end
        applyFontObject(self, object)
    end

    function Region:GetFontObject()
        return self._fontObjectRef
    end

    function Region:SetFont(file, size, flags)
        if self._kind == "EditBox" then
            local label = self:editLabel()
            label._fontFile, label._fontSize, label._fontFlags = file, size, flags
        else
            self._fontFile, self._fontSize, self._fontFlags = file, size, flags
        end
        touch()
        return true
    end

    function Region:GetFont()
        return self._fontFile, self._fontSize, self._fontFlags
    end

    function Region:SetTextColor(r, g, b, a)
        if self._kind == "EditBox" then
            self._editColor = { r, g, b, a or 1 }
            self:editLabel().textColor = self._editColor
            return
        end
        if self._kind ~= "FontString" then
            if self._fontString then
                self._fontString:SetTextColor(r, g, b, a)
            end
            return
        end
        self._textColor = { r, g, b, a or 1 }
    end

    function Region:GetTextColor()
        return unpack(self._textColor or white)
    end

    function Region:SetJustifyH(value)
        self._justifyH = value
        if self._label then
            self._label:SetJustifyH(value)
        end
        touch()
    end

    function Region:SetJustifyV(value)
        self._justifyV = value
        touch()
    end

    function Region:SetWordWrap(value)
        self._wordWrap = value and true or false
        touch()
    end

    function Region:CanWordWrap()
        return self._wordWrap ~= false
    end

    function Region:SetNonSpaceWrap(value)
        self._nonSpaceWrap = value and true or false
        touch()
    end

    function Region:SetMaxLines(value)
        self._maxLines = value
        touch()
    end

    function Region:SetSpacing(value)
        self._spacing = value or 0
        touch()
    end

    function Region:SetShadowColor(r, g, b, a)
        self._shadowColor = { r, g, b, a or 1 }
    end

    function Region:SetShadowOffset(x, y)
        self._shadowOffset = { x, y }
    end

    function fontSize(region)
        return region._fontSize or 12
    end

    function textLayout(region, limit)
        local text = region._text or ""
        local size = fontSize(region)
        local family = familyOf(region._fontFile)
        local key = table.concat({
            text,
            size,
            family,
            tostring(limit),
            tostring(region._wordWrap),
            tostring(region._nonSpaceWrap),
            tostring(region._maxLines),
            region._spacing or 0,
        }, "\0")
        if region._layoutKey == key then
            return region._layoutCache
        end
        local glyphs = parseText(text, nil)
        local lines = breakLines(glyphs, size, family, limit, region._wordWrap ~= false, region._nonSpaceWrap)
        if text == "" then
            lines = {}
        end
        local maxLines = region._maxLines
        if maxLines and maxLines > 0 and #lines > maxLines then
            for index = #lines, maxLines + 1, -1 do
                lines[index] = nil
            end
            lines[maxLines] = truncate(lines[maxLines], size, family, limit or lines[maxLines].width)
        end
        if limit then
            for index, line in ipairs(lines) do
                if line.width > limit + 0.5 then
                    lines[index] = truncate(line, size, family, limit)
                end
            end
        end
        local width = 0
        for _, line in ipairs(lines) do
            width = math.max(width, line.width)
        end
        local spacing = region._spacing or 0
        local height = #lines > 0 and #lines * size + (#lines - 1) * spacing or 0
        local layout = { lines = lines, width = width, height = height, size = size, family = family }
        region._layoutKey, region._layoutCache = key, layout
        return layout
    end
    client.textLayout = textLayout

    local function wrapLimit(region)
        local left, _, width = resolve(region)
        local constrained = explicitWidth(region)
        if left and region._pointOrder then
            local h = {}
            for _, name in ipairs(region._pointOrder) do
                h[horizontal(name)] = true
            end
            if h.L and h.R then
                constrained = width
            end
        end
        return constrained
    end
    client.wrapLimit = wrapLimit

    function Region:GetUnboundedStringWidth()
        local layout = textLayout(self, nil)
        return layout.width
    end

    function Region:GetStringWidth()
        local layout = textLayout(self, wrapLimit(self))
        return layout.width
    end

    function Region:GetStringHeight()
        local layout = textLayout(self, wrapLimit(self))
        return layout.height
    end

    function Region:GetNumLines()
        return #textLayout(self, wrapLimit(self)).lines
    end

    function Region:GetLineHeight()
        return fontSize(self)
    end

    function Region:IsTruncated()
        for _, line in ipairs(textLayout(self, wrapLimit(self)).lines) do
            if line.truncated then
                return true
            end
        end
        return false
    end

    -- CreateFrame ------------------------------------------------------------------

    local function scrollBar(scroll)
        local bar = new("Slider", scroll, { _builtin = "scrollbar" })
        bar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 6, -16)
        bar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", 6, 16)
        bar:SetWidth(16)
        local up = new("Button", bar, { _builtin = "scrollUp" })
        up:SetSize(18, 18)
        up:SetPoint("BOTTOM", bar, "TOP", 0, -2)
        local down = new("Button", bar, { _builtin = "scrollDown" })
        down:SetSize(18, 18)
        down:SetPoint("TOP", bar, "BOTTOM", 0, 2)
        local thumb = bar:CreateTexture(nil, "OVERLAY")
        thumb._builtin = "scrollThumb"
        thumb:SetSize(16, 24)
        thumb:SetPoint("TOP")
        thumb:SetColorTexture(0.45, 0.45, 0.45, 1)
        bar._thumb, bar.ScrollUpButton, bar.ScrollDownButton = thumb, up, down
        for _, button in ipairs({ up, down }) do
            local face = button:CreateTexture(nil, "ARTWORK")
            face:SetAllPoints()
            face._builtin = button._builtin
            face:SetColorTexture(0.35, 0.36, 0.36, 1)
        end
        return bar
    end

    local function decorate(frame, template)
        template = template or ""
        if frame._kind == "ScrollFrame" and template:find("UIPanelScrollFrameTemplate", 1, true) then
            frame.ScrollBar = scrollBar(frame)
        end
        if frame._kind == "DropdownButton" then
            frame:SetSize(150, 26)
            local fill = frame:CreateTexture(nil, "BACKGROUND")
            fill:SetAllPoints()
            fill:SetColorTexture(0.06, 0.05, 0.03, 0.95)
            fill._builtin = "dropdown"
            local border = frame:CreateTexture(nil, "BORDER")
            border:SetAllPoints()
            border._builtin = "dropdownBorder"
            border:SetColorTexture(0.55, 0.47, 0.30, 1)
            local arrow = frame:CreateTexture(nil, "ARTWORK")
            arrow:SetSize(18, 18)
            arrow:SetPoint("RIGHT", -4, 0)
            arrow._builtin = "dropdownArrow"
            arrow:SetColorTexture(0.85, 0.68, 0.1, 1)
            local text = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
            text:SetPoint("LEFT", 9, 0)
            text:SetPoint("RIGHT", arrow, "LEFT", -4, 0)
            text:SetJustifyH("LEFT")
            text:SetWordWrap(false)
            text._internal = true
            frame._dropdownText, frame.Text = text, text
        end
        if frame._kind == "CheckButton" then
            frame:SetSize(26, 26)
            local box = frame:CreateTexture(nil, "ARTWORK")
            box:SetPoint("TOPLEFT", 4, -4)
            box:SetPoint("BOTTOMRIGHT", -4, 4)
            box._builtin = "checkbox"
            box:SetColorTexture(0.1, 0.1, 0.1, 1)
            local mark = frame:CreateTexture(nil, "OVERLAY")
            mark:SetPoint("TOPLEFT", 8, -8)
            mark:SetPoint("BOTTOMRIGHT", -8, 8)
            mark._builtin = "checkmark"
            mark:SetColorTexture(1, 0.82, 0, 1)
            mark:Hide()
            frame._checkMark = mark
        end
        if template:find("UIPanelCloseButton", 1, true) then
            frame:SetSize(32, 32)
            local face = frame:CreateTexture(nil, "ARTWORK")
            face:SetAllPoints()
            face._builtin = "close"
            face:SetColorTexture(0.5, 0.1, 0.05, 1)
        end
        if frame._kind == "EditBox" then
            frame:editLabel()
            if template:find("InputBoxTemplate", 1, true) then
                local border = frame:CreateTexture(nil, "BACKGROUND")
                border:SetPoint("TOPLEFT", -5, 0)
                border:SetPoint("BOTTOMRIGHT", 0, 0)
                border._builtin = "inputbox"
                border:SetColorTexture(0.05, 0.05, 0.05, 0.9)
                -- The client template's art pieces.
                frame.Left, frame.Middle, frame.Right = border, border, border
            end
        end
    end

    env.CreateFrame = function(kind, name, parent, template)
        local frame = new(kind, parent or UIParent, { _name = name, _template = template })
        if name then
            env[name] = frame
        end
        decorate(frame, template)
        if kind == "Cooldown" then
            -- The part drawn of its picture, clockwise from the top.
            local swipe = frame:CreateTexture()
            swipe:SetAllPoints()
            local reversed, start, duration = false, 0, 0
            function swipe.swipe()
                local gone = duration > 0 and (client.now() - start) / duration or 1
                gone = math.max(0, math.min(1, gone))
                return reversed and { 0, gone } or { gone, 1 }
            end
            function frame.SetSwipeTexture(_, texture)
                swipe:SetTexture(texture)
            end
            function frame.SetSwipeColor(_, ...)
                swipe:SetVertexColor(...)
            end
            function frame.SetReverse(_, on)
                reversed = on
            end
            function frame.SetCooldown(_, from, lasts)
                start, duration = from, lasts
            end
            for _, method in ipairs({ "SetDrawEdge", "SetDrawBling", "SetHideCountdownNumbers" }) do
                frame[method] = function() end
            end
        end
        return frame
    end

    env.CreateColor = function(r, g, b, a)
        local color = { r = r, g = g, b = b, a = a or 1 }
        function color.GetRGBA()
            return color.r, color.g, color.b, color.a
        end
        function color.GetRGB()
            return color.r, color.g, color.b
        end
        return color
    end

    env.C_Timer = {
        After = function(_, fn)
            client.timers[#client.timers + 1] = fn
        end,
        NewTimer = function(_, fn)
            local timer = { cancelled = false }
            function timer.Cancel()
                timer.cancelled = true
            end
            client.timers[#client.timers + 1] = function()
                if not timer.cancelled then
                    fn(timer)
                end
            end
            return timer
        end,
        NewTicker = function(interval, fn)
            local ticker = { interval = interval, fn = fn, cancelled = false }
            function ticker.Cancel()
                ticker.cancelled = true
            end
            client.tickers = client.tickers or {}
            client.tickers[#client.tickers + 1] = ticker
            return ticker
        end,
    }
    env.STANDARD_TEXT_FONT = friz
    env.UISpecialFrames = {}
    -- An error that the addon contains stops the test in which it happens.
    env.geterrorhandler = function()
        return function(message)
            client.errors[#client.errors + 1] = tostring(message)
            error(message, 0)
        end
    end
    env.GetScreenWidth = function()
        return client.screenWidth
    end
    env.GetScreenHeight = function()
        return client.screenHeight
    end

    -- Runs OnSizeChanged when the resolved size differs from the last one told.
    notifySize = function(object)
        local _, _, width, height = resolve(object)
        width, height = width or object._width or 0, height or object._height or 0
        local last = object._notifiedSize
        if last and math.abs(last[1] - width) <= 0.01 and math.abs(last[2] - height) <= 0.01 then
            return false
        end
        object._notifiedSize = { width, height }
        local ok, problem = xpcall(function()
            object._scripts.OnSizeChanged(object, width, height)
        end, debug.traceback)
        if not ok then
            client.errors[#client.errors + 1] = problem
        end
        return true
    end

    function notifyRange(object)
        local child = object._scrollChild
        local range = child and math.max(0, child:GetHeight() - object:GetHeight()) or 0
        if math.abs(range - (object._scrollRange or 0)) <= 0.01 then
            return false
        end
        object._scrollRange = range
        if object._scripts.OnScrollRangeChanged then
            local ok, problem = xpcall(function()
                object._scripts.OnScrollRangeChanged(object, 0, range)
            end, debug.traceback)
            if not ok then
                client.errors[#client.errors + 1] = problem
            end
        end
        return true
    end

    -- Settling -------------------------------------------------------------------------

    -- Runs what the client does between frames: pending timers, OnUpdate
    -- handlers of visible frames, OnSizeChanged for frames whose resolved
    -- size changed and OnScrollRangeChanged for the ones with more or less
    -- to scroll than before (nothing at first).
    function client.settle(passes)
        for _ = 1, passes or 12 do
            local changed = false
            local timers = client.timers
            client.timers = {}
            for _, fn in ipairs(timers) do
                changed = true
                local ok, problem = xpcall(fn, debug.traceback)
                if not ok then
                    client.errors[#client.errors + 1] = problem
                end
            end
            local frames = {}
            for object in pairs(scripted) do
                frames[#frames + 1] = object
            end
            table.sort(frames, function(a, b)
                return a._id < b._id
            end)
            for _, object in ipairs(frames) do
                if object._scripts.OnUpdate and object:IsVisible() then
                    local ok, problem = xpcall(function()
                        object._scripts.OnUpdate(object, 0.1)
                    end, debug.traceback)
                    if not ok then
                        client.errors[#client.errors + 1] = problem
                    end
                end
            end
            for _, object in ipairs(frames) do
                if object._scripts.OnSizeChanged and object:IsVisible() and notifySize(object) then
                    changed = true
                end
            end
            local scrolls = {}
            for object in pairs(scrolling) do
                scrolls[#scrolls + 1] = object
            end
            table.sort(scrolls, function(a, b)
                return a._id < b._id
            end)
            for _, object in ipairs(scrolls) do
                if object:IsVisible() and notifyRange(object) then
                    changed = true
                end
            end
            if not changed then
                break
            end
        end
    end

    -- Dump ------------------------------------------------------------------------------

    -- Shown objects under root (root included), hidden subtrees pruned, in
    -- creation order.
    function client.visibleTree(root)
        local list = {}
        local function walk(object)
            if not object._shown then
                return
            end
            list[#list + 1] = object
            for _, child in ipairs(object._children) do
                walk(child)
            end
        end
        local node, visible = root._parent, true
        while node do
            visible = visible and node._shown
            node = node._parent
        end
        if visible then
            walk(root)
        end
        table.sort(list, function(a, b)
            return a._id < b._id
        end)
        return list
    end

    local function effectiveAlpha(region)
        local alpha = 1
        while region do
            alpha = alpha * (region._alpha or 1)
            region = region._parent
        end
        return alpha
    end

    local function frameOf(region)
        if region._isRegion then
            return region._parent
        end
        return region
    end

    local function intersect(a, b)
        if not a then
            return b
        end
        if not b then
            return a
        end
        local x1, y1 = math.max(a[1], b[1]), math.max(a[2], b[2])
        local x2, y2 = math.min(a[1] + a[3], b[1] + b[3]), math.min(a[2] + a[4], b[2] + b[4])
        return { x1, y1, math.max(0, x2 - x1), math.max(0, y2 - y1) }
    end

    local function round(value)
        return math.floor(value * 100 + 0.5) / 100
    end

    local function copyColor(color)
        if not color then
            return nil
        end
        return { round(color[1] or 1), round(color[2] or 1), round(color[3] or 1), round(color[4] or 1) }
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
    client.isDescendant = isDescendant

    --- The whole text of a region, also where a dump shows it cut.
    function client.textOf(id)
        for _, object in ipairs(client.objects) do
            if object._id == id then
                return object._text or ""
            end
        end
        return ""
    end

    -- Every visible, drawable region under `root`, in paint order, with
    -- window-relative rectangles (origin at the root's top left, y down).
    function client.dump(root)
        local rl, rb, _, rh = onScreen(root)
        assert(rl, "the root frame has no resolved rectangle")
        local top = rb + rh
        local function toWindow(left, bottom, width, height)
            return { round(left - rl), round(top - (bottom + height)), round(width), round(height) }
        end
        local clips = {}
        local function clipOf(region)
            local frame = region._parent
            local clip
            while frame do
                if
                    (frame._kind == "ScrollFrame" or frame._clips)
                    and region ~= frame.ScrollBar
                    and not isDescendant(region, frame.ScrollBar)
                then
                    local cached = clips[frame]
                    if cached == nil then
                        local fl, fb, fw, fh = onScreen(frame)
                        cached = fl and toWindow(fl, fb, fw, fh) or false
                        clips[frame] = cached
                    end
                    if cached then
                        clip = intersect(clip, cached)
                    end
                end
                region = frame
                frame = frame._parent
            end
            return clip
        end
        local items = {}
        for _, region in ipairs(client.visibleTree(root)) do
            local drawable = region._isRegion and region._layer ~= "HIGHLIGHT" and not region._pushed
                or region._isRegion and region._layer == "HIGHLIGHT" and client.hovered == region._parent
            if drawable and region._builtin == "scrollThumb" then
                local scroll = region._parent._parent
                drawable = scroll:GetVerticalScrollRange() > 0.5
            end
            if drawable and isDescendant(region, root) and region:IsVisible() then
                local left, bottom, width, height = onScreen(region)
                local alpha = effectiveAlpha(region)
                if left and width > 0 and height > 0 and alpha > 0.001 then
                    local frame = frameOf(region)
                    local item = {
                        region = region,
                        rect = toWindow(left, bottom, width, height),
                        strata = strataIndex[frame:GetFrameStrata()] or 4,
                        level = frame:GetFrameLevel(),
                        frameId = frame._id,
                        layer = layerIndex[region._layer] or 3,
                        sublevel = region._sublevel or 0,
                        alpha = alpha,
                    }
                    if region._kind == "FontString" then
                        local layout = textLayout(region, wrapLimit(region))
                        if #layout.lines > 0 then
                            item.layout = layout
                            items[#items + 1] = item
                        end
                    elseif
                        region._color
                        or region._gradient
                        or region._file
                        or region._atlas
                        or region._builtin
                    then
                        items[#items + 1] = item
                    end
                end
            end
        end
        table.sort(items, function(a, b)
            if a.strata ~= b.strata then
                return a.strata < b.strata
            elseif a.level ~= b.level then
                return a.level < b.level
            elseif a.frameId ~= b.frameId then
                return a.frameId < b.frameId
            elseif a.layer ~= b.layer then
                return a.layer < b.layer
            elseif a.sublevel ~= b.sublevel then
                return a.sublevel < b.sublevel
            end
            return a.region._id < b.region._id
        end)
        local out = {}
        for order, item in ipairs(items) do
            local region = item.region
            local rect = item.rect
            local entry = {
                id = region._id,
                order = order,
                kind = region._kind,
                x = rect[1],
                y = rect[2],
                w = rect[3],
                h = rect[4],
                layer = region._layer,
                sublevel = region._sublevel,
                strata = stratas[item.strata],
                level = item.level,
                alpha = round(item.alpha),
                frame = item.frameId,
                tag = region._tag,
                builtin = region._builtin,
            }
            local clip = clipOf(region)
            if clip then
                entry.clip = { x = clip[1], y = clip[2], w = clip[3], h = clip[4] }
            end
            if item.layout then
                local layout, scale = item.layout, scaleOf(region)
                local size = layout.size * scale
                local base = copyColor(region._textColor) or { 1, 1, 1, 1 }
                entry.size = round(size)
                entry.font = layout.family
                entry.flags = region._fontFlags
                entry.color = base
                entry.shadow = region._shadowColor and copyColor(region._shadowColor) or nil
                local spacing = (region._spacing or 0) * scale
                local blockHeight = layout.height * scale
                local y0
                local justifyV = region._justifyV or "MIDDLE"
                if justifyV == "TOP" then
                    y0 = rect[2]
                elseif justifyV == "BOTTOM" then
                    y0 = rect[2] + rect[4] - blockHeight
                else
                    y0 = rect[2] + (rect[4] - blockHeight) / 2
                end
                local lines, texts = {}, {}
                for index, line in ipairs(layout.lines) do
                    local justifyH = region._justifyH or "CENTER"
                    local x
                    if justifyH == "LEFT" then
                        x = rect[1]
                    elseif justifyH == "RIGHT" then
                        x = rect[1] + rect[3] - line.width * scale
                    else
                        x = rect[1] + (rect[3] - line.width * scale) / 2
                    end
                    local y = y0 + (index - 1) * (size + spacing)
                    -- Lines that do not fit a fixed height are not drawn.
                    if y + size <= rect[2] + rect[4] + 0.5 + size * 0.25 or index == 1 then
                        local segments, current, buffer = {}, nil, {}
                        local function flush()
                            if #buffer > 0 then
                                segments[#segments + 1] = { table.concat(buffer), copyColor(current) }
                                buffer = {}
                            end
                        end
                        for _, glyph in ipairs(line.glyphs) do
                            if glyph[2] ~= current then
                                flush()
                                current = glyph[2]
                            end
                            buffer[#buffer + 1] = glyph[1] == "\1" and "■" or glyph[1]
                        end
                        flush()
                        local plain = {}
                        for _, segment in ipairs(segments) do
                            plain[#plain + 1] = segment[1]
                        end
                        texts[#texts + 1] = table.concat(plain)
                        lines[#lines + 1] = {
                            x = round(x),
                            y = round(y),
                            w = round(line.width * scale),
                            segments = segments,
                            truncated = line.truncated or nil,
                        }
                    end
                end
                entry.lines = lines
                entry.text = table.concat(texts, "\n")
            else
                entry.color = copyColor(region._color)
                entry.line = region._line
                if region._gradient then
                    entry.gradient = {
                        orientation = region._gradient[1],
                        from = copyColor(region._gradient[2]),
                        to = copyColor(region._gradient[3]),
                    }
                end
                if region._file ~= nil then
                    entry.texture = tostring(region._file)
                end
                entry.atlas = region._atlas
                local swipe = rawget(region, "swipe")
                if swipe then
                    entry.swipe = swipe()
                end
                entry.round = region._round
                if region._slice then
                    entry.slice = { kept = region._slice[1], scale = region._scale or 1 }
                end
                if region._texCoord then
                    entry.texCoord = {
                        round(region._texCoord[1]),
                        round(region._texCoord[2]),
                        round(region._texCoord[3]),
                        round(region._texCoord[4]),
                    }
                end
                entry.vertexColor = copyColor(region._vertexColor)
                entry.rotation = region._rotation
                entry.desaturated = region._desaturated
                if region._builtin == "checkbox" then
                    entry.checked = region._parent._checked or false
                end
            end
            out[#out + 1] = entry
        end
        return out
    end

    -- Controls (buttons, edit boxes, dropdowns) that are visible under root.
    function client.controls(root)
        local list = {}
        for _, object in ipairs(client.visibleTree(root)) do
            if
                not object._isRegion
                and (buttonKinds[object._kind] or object._kind == "EditBox")
                and not object._builtin
            then
                list[#list + 1] = object
            end
        end
        return list
    end

    -- Client methods the addon calls for effects the preview does not draw.
    for _, method in ipairs({
        "SetClampedToScreen",
        "SetResizable",
        "SetResizeBounds",
        "SetMaxLetters",
        "SetMaxBytes",
        "SetAutoFocus",
        "HighlightText",
        "EnableMouseWheel",
        "EnableKeyboard",
        "SetPropagateKeyboardInput",
        "RegisterForClicks",
        "RegisterForDrag",
        "SetHitRectInsets",
        "SetBlendMode",
        "EnableGamePadButton",
        "EnableGamePadStick",
        "SetHorizTile",
        "SetVertTile",
        "SetSnapToPixelGrid",
        "SetTexelSnappingBias",
        "SetIndentedWordWrap",
        "SetCursorPosition",
        "SetCountInvisibleLetters",
        "SetHistoryLines",
        "Insert",
        "SetToplevel",
        "Raise",
        "Lower",
        "SetDontSavePosition",
        "SetUserPlaced",
        "SetFixedFrameStrata",
        "SetFixedFrameLevel",
        "SetHyperlinksEnabled",
        "SetScrollMode",
        "SetMotionScriptsWhileDisabled",
        "SetPushedTextOffset",
        "LockHighlight",
        "UnlockHighlight",
        "SetButtonState",
        "SetID",
        "SetIgnoreParentAlpha",
        "SetIgnoreParentScale",
        "CloseMenu",
        "SetMinMaxValues",
        "SetValue",
        "SetValueStep",
        "SetObeyStepOnDrag",
        "SetOrientation",
        "SetStatusBarTexture",
        "SetStatusBarColor",
        "AddLine",
        "AddDoubleLine",
        "SetHyperlink",
        "ClearLines",
        "SetOwner",
    }) do
        if not Region[method] then
            Region[method] = function() end
        end
    end
    function Region:SetClipsChildren(on)
        self._clips = on
    end
    function Region.IsOwned()
        return false
    end
    function Region.GetID()
        return 0
    end
    function Region.IsMenuOpen()
        return false
    end

    client.Region = Region
    return client
end

return Client
