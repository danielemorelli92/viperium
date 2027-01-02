local _, addon = ...
-- What this character has learned and can learn, and the window of a profession
-- opened on a click to read it.
local Reader = addon.RecipeItemReader
local Exchange = addon.RecipeExchange

-- The learned recipes of one profession saved by the last read of its
-- window (MemberProfiles, RecipeReader.scan), or nil when it was never read.
function Exchange:savedLearned(profession)
    local profile = self.core.profiles:localProfile(self.core.character)
    local recipes = profile and profile.recipes
    local group = type(recipes) == "table" and recipes[profession]
    return type(group) == "table" and type(group.values) == "table" and group.values or nil
end

-- Whether the character knows the recipe: true, false, or nil (unknown).
-- The client answers only while the profession window is open; otherwise
-- the saved set of the last open decides, so the checklist is complete at
-- login. Without a saved set the answer stays unknown.
function Exchange:learning(recipe)
    local saved = self:savedLearned(recipe.profession)
    if self.learnedThisSession[recipe.spell] or (saved and saved[recipe.spell] ~= nil) then
        return true
    end
    local live = Reader.learned(self.platform, recipe.spell)
    if live ~= nil then
        return live
    end
    if saved then
        return false
    end
end

function Exchange:recordLearning(spell)
    if self.core.state == "authorized" and addon.Profile.id(spell) then
        self.learnedThisSession[spell] = true
        self.checklist:relearn()
    end
end

-- The saved learned recipes changed (a read of the profession window):
-- the checklist updates in place, and a window this page opened to read
-- them closes again.
function Exchange:learnedChanged()
    self.checklist:relearn()
    local opening = self.opening
    if opening and self:savedLearned(opening.skill) then
        self:closeOpened("read")
    end
end

--- Opens the profession window of `skill` for a read of its recipes, from
--- the player's click (C_TradeSkillUI.OpenTradeSkill needs a hardware
--- event). The window closes again once the read is saved, or after
--- `openLimit` seconds. Never in combat or over a profession window the
--- player has open.
Exchange.openLimit = 6

function Exchange:openProfession(skill)
    local platform = self.platform
    local trades = platform.api.C_TradeSkillUI
    local open = type(trades) == "table" and trades.OpenTradeSkill
    if not addon.isInteger(skill, 1, 100000) or type(open) ~= "function" or platform:inCombat() then
        self.openState = "refused"
        return false
    end
    if self.core.profiles.recipePaneOpen then
        self.openState = "already"
        return true
    end
    local clock = platform:time() or 0
    addon.GameWindows.did(platform, "profession")
    local ok, opened = pcall(open, skill)
    if not ok or opened == false then
        self.openState = "failed"
        return false
    end
    self.opening, self.openState = { skill = skill, at = clock }, "opening"
    return true
end

function Exchange:closeOpened(state)
    self.opening, self.openState = nil, state
    local trades = self.platform.api.C_TradeSkillUI
    if type(trades) == "table" and type(trades.CloseTradeSkill) == "function" then
        pcall(trades.CloseTradeSkill)
    end
end

-- The player closed the window, or it never opened: nothing left to close.
function Exchange:settleOpening(clock, closed)
    local opening = self.opening
    if opening and (closed or (clock and clock - opening.at >= Exchange.openLimit)) then
        if closed then
            self.opening, self.openState = nil, "closed"
        else
            self:closeOpened("timeout")
        end
    end
end

--- True when the recipe is of use to this character: the profession is one of
--- theirs, at any skill, and the recipe is not known to be learned. One for
--- another specialization than their own is not.
function Exchange:usable(recipe)
    if self:learning(recipe) then
        return false
    end
    if recipe.specialization then
        local profile = self.core.profiles:memberProfile(self.core.character)
        local specs = profile and profile.combat and profile.combat.professionSpecs
        for spell in pairs(specs and not specs[recipe.specialization] and specs or {}) do
            if addon.Profile.professionSpecializations[spell] == recipe.profession then
                return false
            end
        end
    end
    local professions = addon.ProfileReader.professions(self.platform, self.platform:serverTime())
    for _, row in ipairs(professions and professions.values or {}) do
        if row.id == recipe.profession then
            return true
        end
    end
    return false
end
