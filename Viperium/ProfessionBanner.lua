local _, addon = ...
-- The banner of a guide: its professions with their ranks, "Guidami" and the
-- button that follows it.
local L, Art, Theme, View = addon.L, addon.Art, addon.Theme, addon.RewardRecipeMaterialsView
local skillName = View.ui.skillName

-- A profession in the banner: its name, its rank and a bar.
local function newBar(header, first)
    local bar = CreateFrame("Frame", nil, header)
    bar:SetSize(170, 26)
    bar.name = Theme.text(bar, "meta", Theme.colors.text)
    bar.name:SetPoint("TOPLEFT")
    bar.value = Theme.text(bar, "meta", Theme.colors.secondary)
    bar.value:SetPoint("TOPRIGHT")
    bar.value:SetJustifyH("RIGHT")
    bar.track = Theme.rectangle(bar, Theme.hex("#26342D"), "BORDER")
    bar.track:SetPoint("BOTTOMLEFT")
    bar.track:SetPoint("BOTTOMRIGHT")
    bar.track:SetHeight(7)
    bar.fill = Theme.rectangle(bar, first and Theme.colors.gold or Theme.colors.success, "ARTWORK")
    bar.fill:SetPoint("BOTTOMLEFT")
    bar.fill:SetHeight(7)
    bar:Hide()
    return bar
end

--- Makes the banner at the top of `guide`, on the picture of the profession.
function View:createBanner(guide)
    local header = Theme.plate(guide)
    self.guideHeader = header
    -- The picture is darkened where the texts and the bars are.
    local picture = header:CreateTexture(nil, "BORDER")
    Theme.inside(picture, header)
    self.guidePicture = picture
    local shade = header:CreateTexture(nil, "BORDER", nil, 1)
    shade:SetAllPoints(picture)
    Theme.gradient(shade, Theme.hex("#0A0F0D", 0.96), Theme.hex("#0A0F0D", 0.2), "HORIZONTAL")
    header.edges = Theme.roundLine(header, Theme.colors.divider, nil, "ARTWORK")
    self.guideName = Theme.text(header, "panel", Theme.colors.goldBright)
    Theme.font(self.guideName, "panel")
    self.guideName:SetWordWrap(false)
    self.bannerBars = { newBar(header, true), newBar(header, false) }
    -- Guidami follows whatever profession the page shows.
    self.guideToggle = Theme.button(header, L.farmToggleOff, 160, 34, function()
        if self.farmingEnabled then
            self:stopGuidami(true)
        else
            self:setGuidamiActive(true, true)
        end
    end, true)
    if type(self.guideToggle.label) == "table" then
        self.guideToggle.label:SetJustifyH("CENTER")
    end
    self.guideToggle:Hide()
    -- "In Panoramica" stands on the title of the path (`layoutBoard`).
    self.follow = addon.FollowButton.new(guide, self.core, 30, true)
    -- The two chapters of a profession: its ranks and its specialization.
    self.chapters = Theme.choices(guide, L.specialization.chapters, function(index)
        self:openChapter(index)
    end, true, 30)
    self.chapters.views = true
    -- On the ranks, while Guidami leads through the other chapter first.
    self.specialLead = Theme.link(guide, "", function()
        self:openChapter(2)
    end)
    self.specialLead:Hide()
end

--- Opens a chapter of the guide on the page: 1 the ranks, 2 the specialization,
--- at `path` when one is asked for.
function View:openChapter(index, path)
    self.chapter, self.wantedPath = index, path
    self.scroll:SetVerticalScroll(0)
    self:refresh(true)
end

-- The banner of a guide: its name and a bar for each profession, rank -> cap of
-- the current rank.
function View:presentBanner(selected)
    local rows
    if selected.farmingSkinning then
        rows = { selected, selected.farmingSkinning }
    elseif selected.gathering then
        rows = { selected, selected.gathering }
    elseif selected.id == "combined" then
        rows = { selected.fishing, selected.cooking }
    else
        rows = { selected }
    end
    addon.FollowButton.set(self.follow, addon.Guides.id("profession", rows[1].id))
    self.guideFile = Art.professionPicture(rows[1] and rows[1].id)
    self.guidePicture:SetTexture(self.guideFile)
    local names = {}
    for index, bar in ipairs(self.bannerBars) do
        local skill = rows[index]
        local known = skill
            and addon.isInteger(skill.maximum, 1, 65535)
            and addon.isInteger(skill.rank, 0, skill.maximum)
        bar:SetShown(skill ~= nil)
        if skill then
            names[#names + 1] = skillName(skill)
            Theme.setText(bar.name, skillName(skill))
            Theme.setText(
                bar.value,
                known and L.professionBannerRank:format(skill.rank, skill.maximum)
                    or L.rewardProfessionSkillUnknown
            )
            bar.fraction = known and skill.rank / skill.maximum or 0
        end
    end
    -- Alone, the profession is already named by the title.
    self.bannerBars[1].name:SetShown(#rows > 1)
    Theme.setText(self.guideName, table.concat(names, " + "))
end

-- Bars beside the title when they fit, under it otherwise; returns the height.
function View:layoutBanner(width)
    local bars = {}
    for _, bar in ipairs(self.bannerBars) do
        if bar:IsShown() then
            bars[#bars + 1] = bar
        end
    end
    local title = math.ceil(Theme.textWidth(self.guideName, 9))
    local barWidth, spacing = 170, 22
    -- Guidami is the page's main action: gold, at the right end of the banner.
    local toggle = self.guideToggle
    local guided = toggle:IsShown() and 160 + 24 or 0
    local across = #bars * (barWidth + spacing)
    local beside = 14 + title + 28 + across + guided <= width
    -- On a narrow page the button takes a row of its own under the bars.
    local below = not beside and guided > 0 and 14 + across + guided > width
    self.guideName:ClearAllPoints()
    self.guideName:SetPoint("TOPLEFT", 14, beside and -21 or -10)
    local x = beside and 14 + title + 28 or 14
    for _, bar in ipairs(bars) do
        bar:ClearAllPoints()
        bar:SetWidth(barWidth)
        bar:SetPoint("TOPLEFT", x, beside and -16 or -38)
        bar.fill:SetWidth(math.max(0.01, barWidth * (bar.fraction or 0)))
        x = x + barWidth + spacing
    end
    toggle:ClearAllPoints()
    toggle:SetSize(160, 34)
    if below then
        toggle:SetPoint("BOTTOMRIGHT", -12, 10)
    else
        toggle:SetPoint("RIGHT", -12, 0)
    end
    return beside and 58 or below and 120 or 76
end
