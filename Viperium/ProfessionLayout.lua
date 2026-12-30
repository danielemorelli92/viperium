local _, addon = ...
-- Where everything stands on the page Professioni, for the width of the window:
-- the cards to choose from, or the banner and the two panels of a guide.
local Art, Theme, View = addon.Art, addon.Theme, addon.RewardRecipeMaterialsView

function View:updateScroll()
    local scroll = self.scroll
    local overflow = math.max(0, self.contentHeight - scroll:GetHeight())
    if scroll:GetVerticalScroll() > overflow then
        scroll:SetVerticalScroll(overflow)
    end
    local bar = scroll.ScrollBar
    if type(bar) == "table" and type(bar.SetShown) == "function" then
        bar:SetShown(overflow > 0)
    end
end

function View:finishLayout(height)
    self.contentHeight = math.max(1, height)
    self.content:SetHeight(self.contentHeight)
    self:updateScroll()
end

-- The one layout of a guide (board Professioni): "Il tuo percorso" with the
-- current step card, the later ones and the following stages on the left,
-- "Materiali" with the Raccogli/Asta sources on the right. Below 620 points the
-- materials follow the path; without materials the path takes the whole width.
function View:layoutBoard(board, width, top)
    local gap, pad, header = 14, 12, 34
    local rows = {}
    for _, row in ipairs(board.materialRows) do
        rows[#rows + 1] = row:IsShown() and row or nil
    end
    local noted = board.priceNote:IsShown()
    local materials = rows[1] ~= nil or noted
    local two = materials and width >= 620
    local rightWidth = two and math.min(330, math.floor(width * 0.38)) or width
    local leftWidth = two and width - rightWidth - gap or width
    local guide = self.guide
    local function put(widget, x, y, w, h)
        widget:ClearAllPoints()
        widget:SetPoint("TOPLEFT", guide, "TOPLEFT", x, -y)
        widget:SetWidth(w)
        widget:SetHeight(h)
    end
    -- Left: the path.
    local inner = leftWidth - 2 * pad
    local y = top + header + pad
    local function add(widget, height, room)
        put(widget, pad, y, room or inner, height)
        y = y + height + 8
    end
    local action = board.action
    if action:IsShown() then
        local inside = self:layoutAction(action, inner)
        -- The buttons of the step sit in its card, wrapping as needed.
        local x, rowTop, any = 12, inside + 6, false
        for _, button in ipairs(board.buttons) do
            if button:IsShown() then
                local caption = Theme.textWidth(button.label or button, 7)
                local buttonWidth =
                    math.min(inner - 24, math.max(150, type(caption) == "number" and caption + 32 or 150))
                if x > 12 and x + buttonWidth > inner - 12 then
                    x, rowTop = 12, rowTop + 36
                end
                put(button, pad + x, y + rowTop, buttonWidth, 30)
                -- Above the card, which takes the mouse for its item tooltip.
                button:SetFrameLevel((action:GetFrameLevel() or 0) + 5)
                x, any = x + buttonWidth + 8, true
            end
        end
        add(action, any and rowTop + 30 + 10 or inside + 6)
    end
    for _, card in ipairs(board.steps) do
        if card:IsShown() then
            add(card, self:layoutStepLines(card, 34, inner) + 8)
        end
    end
    if board.zone and board.zone.frame:IsShown() then
        add(board.zone.frame, board.zone:layout(inner))
    end
    for _, extra in ipairs(board.extras) do
        if extra.widget:IsShown() then
            add(extra.widget, extra.height(extra.widget, inner), extra.width and math.min(inner, extra.width))
        end
    end
    if board.routeToggle:IsShown() then
        add(board.routeToggle, 28, math.min(inner, 234))
    end
    for _, row in ipairs(board.routeRows) do
        if row:IsShown() then
            add(row, math.max(34, row.label:GetStringHeight() + 8))
        end
    end
    local leftHeight = y - top + pad
    -- Right: the materials.
    local rightX = two and leftWidth + gap or 0
    local rightTop = two and top or top + leftHeight + gap
    local ry = rightTop + header + 4
    for _, row in ipairs(rows) do
        put(row, rightX + 1, ry, rightWidth - 2, 44)
        ry = ry + 44
    end
    if noted then
        local height = board.priceNote:arrange(rightWidth - 2 * pad)
        put(board.priceNote, rightX + pad, ry + 12, rightWidth - 2 * pad, height)
        ry = ry + height + 16
    end
    board.materialsBox:SetShown(materials)
    local viewport = math.max(1, (self.scroll:GetHeight() or 0) - 2)
    local rightHeight = ry - rightTop + (board.buyAll:IsShown() and 30 + 2 * pad or pad)
    if two then
        local height = math.max(leftHeight, rightHeight, viewport - top)
        leftHeight, rightHeight = height, height
    elseif not materials then
        leftHeight = math.max(leftHeight, viewport - top)
    end
    if board.buyAll:IsShown() then
        -- At the foot of the panel, or of the visible part of a long page.
        local foot = rightTop + rightHeight
        if two then
            foot = math.max(ry + 30 + 2 * pad, math.min(foot, viewport))
        end
        put(board.buyAll, rightX + pad, foot - pad - 30, rightWidth - 2 * pad, 30)
    end
    put(board.pathBox, 0, top, leftWidth, leftHeight)
    put(board.materialsBox, rightX, rightTop, rightWidth, rightHeight)
    addon.ProfessionBoard.placeHeading(board.pathBox, leftWidth)
    addon.ProfessionBoard.placeHeading(board.materialsBox, rightWidth)
    board.pathBox:Show()
    self:finishLayout(math.max(top + leftHeight, materials and rightTop + rightHeight or 0))
end

-- Title, remark, facts and material lines of the current step card; returns the
-- height they take.
function View:layoutAction(card, width)
    local offset = 32
    for _, text in ipairs({ card.label, card.remark }) do
        local filled = (text:GetText() or "") ~= ""
        text:SetShown(filled)
        if filled then
            text:SetPoint("TOPLEFT", 46, -offset)
            text:SetPoint("TOPRIGHT", -12, -offset)
            offset = offset + text:GetStringHeight() + 6
        end
    end
    -- A titled group stands a little apart from what is above it.
    local first = card.facts.list and card.facts.list[1]
    if (card.remark:GetText() or "") ~= "" or type(first) == "table" and first.title then
        offset = offset + 6
    end
    card.facts:SetPoint("TOPLEFT", 46, -offset)
    offset = offset + card.facts:arrange(width - 58)
    -- The picture is taller than a title on one line.
    return self:layoutStepLines(card, math.max(offset + 8, 62), width)
end

-- Material lines of a step card from `offset`; returns the height used.
function View.layoutStepLines(_, card, offset, width)
    for _, line in ipairs(card.lines or {}) do
        if line:IsShown() then
            line:ClearAllPoints()
            line:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -offset)
            line:SetWidth(math.max(1, width - 24))
            line:SetHeight(24)
            offset = offset + 26
        end
    end
    return offset
end

function View:layout(width)
    -- Behind a closed window nobody sees it: laid out once, when it opens.
    if self.quiet == false then
        self.layoutDue = true
        return
    end
    self.layoutDue = nil
    width = math.max(1, width or self.scroll:GetWidth() or 460)
    self.content:SetWidth(width)
    local y = 0
    if not self.selectedSkill then
        -- Name, one bar per rank and the next step at the foot of the picture.
        local gap, inset, least = 14, 14, 150
        local columns = width >= 860 and 3 or width >= 520 and 2 or 1
        local tileWidth = math.floor((width - (columns - 1) * gap) / columns)
        for i = 1, #(self.skills or {}) do
            local card = self.tabs[i]
            local column = (i - 1) % columns
            card:ClearAllPoints()
            card:SetPoint("TOPLEFT", column * (tileWidth + gap), -y)
            card:SetWidth(tileWidth)
            card:SetHeight(least)
            card.top, card.bottom = y, y + least
            local offset = 12
            card.nextStep:ClearAllPoints()
            card.nextStep:SetPoint("BOTTOMLEFT", inset, offset)
            card.nextStep:SetPoint("BOTTOMRIGHT", -inset, offset)
            offset = offset + 20
            for index = #card.ranks, 1, -1 do
                local rank = card.ranks[index]
                if rank.label:IsShown() then
                    local whole = tileWidth - 2 * inset
                    local taken = math.min(whole * 0.62, math.ceil(Theme.textWidth(rank.label, 6)) + 4)
                    rank.label:ClearAllPoints()
                    rank.label:SetPoint("BOTTOMRIGHT", -inset, offset)
                    rank.label:SetWidth(taken)
                    rank.label:SetJustifyH("RIGHT")
                    rank.track:ClearAllPoints()
                    rank.track:SetPoint("BOTTOMLEFT", inset, offset + 4)
                    local room = math.max(20, whole - taken - 12)
                    rank.track:SetWidth(room)
                    rank.fill:SetWidth(math.max(0.01, room * (rank.fraction or 0)))
                    offset = offset + 19
                end
            end
            card.label:ClearAllPoints()
            card.label:SetPoint("BOTTOMLEFT", inset, offset + 1)
            card.label:SetWidth(math.max(60, tileWidth - 2 * inset))
            if column == columns - 1 or i == #self.skills then
                y = y + least + gap
            end
        end
        local artisan = self.artisan
        if artisan and artisan:IsShown() then
            artisan:ClearAllPoints()
            artisan:SetPoint("TOPLEFT", 0, -y - 6)
            artisan:SetWidth(width)
            artisan.open:SetWidth(math.ceil(Theme.textWidth(artisan.open.label, 7)) + 30)
            y = y + 6 + artisan:GetHeight() + gap
        end
        local messageHeight = self.choiceMessage:IsShown() and self.choiceMessage:GetStringHeight() + 8 or 0
        local height = math.max(1, y - gap, messageHeight)
        if self.learning.frame:IsShown() then
            height = self.learning:arrange(y > 0 and y + 4 or 0, width)
        end
        self:finishLayout(height)
        return
    end
    local bannerHeight = self:layoutBanner(width)
    if self.guideFile then
        Art.coverFile(self.guidePicture, self.guideFile, width - 2, bannerHeight - 2)
    end
    self.guideHeader:ClearAllPoints()
    self.guideHeader:SetPoint("TOPLEFT", self.guide, "TOPLEFT")
    self.guideHeader:SetPoint("TOPRIGHT", self.guide, "TOPRIGHT")
    self.guideHeader:SetHeight(bannerHeight)
    local farm = self.farmingPanel
    self:layoutBoard(farm and farm.frame:IsShown() and farm or self.board, width, bannerHeight + 8)
end
