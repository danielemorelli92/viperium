local _, addon = ...
-- The banner of a guide: its professions with their ranks, "Guidami" and the
-- button that follows it.
local L, Art, Theme, View = addon.L, addon.Art, addon.Theme, addon.RewardRecipeMaterialsView
local skillName = View.ui.skillName

-- The banner of a guide: "Percorso condiviso" with two professions, else
-- "Percorso"; each bar shows rank -> cap of the current rank.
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
    Theme.setText(self.guideCaption, (#rows > 1 and L.professionSharedPath or L.professionPath))
    Theme.setText(self.guideName, table.concat(names, " + "))
end

-- Bars beside the title when they fit, under it otherwise; returns the height.
function View:layoutBanner(width)
    local bars, follow = {}, self.follow
    for _, bar in ipairs(self.bannerBars) do
        if bar:IsShown() then
            bars[#bars + 1] = bar
        end
    end
    local title = Theme.textWidth(self.guideName, 9)
    title = type(title) == "number" and title or 200
    local caption = Theme.textWidth(self.guideCaption, 7)
    title = math.max(title, type(caption) == "number" and caption or 0)
    local barWidth = 170
    -- Guidami is the page's main action: gold, at the right end of the banner.
    local toggle = self.guideToggle
    local guided = toggle:IsShown()
    local actions = 104 + (guided and 160 + 8 or 0)
    local beside = 14 + title + 24 + #bars * (barWidth + 22) + actions + 12 <= width
    -- On a narrow page the actions take a row of their own under the bars.
    local below = not beside and 14 + title + 16 + actions + 12 > width
    local x = beside and 14 + title + 24 or 14
    for _, bar in ipairs(bars) do
        bar:ClearAllPoints()
        bar:SetWidth(barWidth)
        if beside then
            bar:SetPoint("TOPLEFT", x, -18)
        else
            bar:SetPoint("TOPLEFT", x, -50)
        end
        bar.fill:SetWidth(math.max(0.01, barWidth * (bar.fraction or 0)))
        x = x + barWidth + 22
    end
    local point, offset = beside and "RIGHT" or "TOPRIGHT", beside and 0 or below and -86 or -11
    if guided then
        toggle:ClearAllPoints()
        toggle:SetPoint(point, -12, offset)
        toggle:SetSize(160, 34)
    end
    follow:ClearAllPoints()
    follow:SetPoint(point, guided and -180 or -12, offset)
    return beside and 58 or below and 130 or 88
end
