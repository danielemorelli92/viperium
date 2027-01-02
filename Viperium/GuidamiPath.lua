local _, addon = ...
-- Guidami for the professions without the guided Leatherworking batch: which
-- profession is followed and what the page and the window get of its step.
local L, Pairs, View = addon.L, addon.ProfessionPairs, addon.RewardRecipeMaterialsView
local professionArt, skillName = View.ui.professionArt, View.ui.skillName

-- The followed profession after the list was read: joined with another one,
-- alone again, or no longer known.
function View:keepGuided(skills)
    if not self.guided then
        return
    end
    local joined = { [185] = "combined", [356] = "combined", [393] = 165 }
    local ids = {}
    for _, skill in ipairs(skills) do
        ids[skill.id] = skill.id
    end
    if not ids[self.guided] then
        local other = self.guided == "combined" and (ids[356] and 356 or 185)
            or joined[self.guided]
            or Pairs.crafter(ids, self.guided)
        self.guided = other and ids[other] and other or nil
        self.lastGuided = self.guided
        if not self.guided then
            -- Unlearned: nothing is left to resume from the minimap either.
            self:stopGuidami()
        end
    end
    self.farmingEnabled = self.guided ~= nil and self.guided == self.selectedSkill or nil
end

--- The row that stands for a profession in the joined list: its pair, or the
--- gathering one once the followed crafting profession is finished.
function View:joinedSkill(skills, id)
    for _, skill in ipairs(skills) do
        if skill.gathering and skill.gathering.id == id then
            return skill.id
        end
    end
    -- Not while its specialization is still to take.
    local successor = self.guided and Pairs.successor(skills, self.guided)
    if successor and addon.Specializations.task(self.core, self.guided) then
        successor = nil
    end
    if successor then
        if id == self.guided then
            -- From its ranks: the chapter open was of the other profession.
            id, self.chapter = successor, nil
        end
        self.guided, self.lastGuided = successor, successor
    end
    return id
end

--- Whether the crafting half of a pair can do nothing now: it is at its cap and
--- the next rank asks for a higher level. The gathering half goes on, if it can.
function View.pairWaits(_, skill, progress)
    local gathering, state = skill.gathering, progress and progress.state
    return gathering ~= nil
        and gathering.rank < gathering.maximum
        and skill.rank >= skill.maximum
        and state ~= "trainer"
        and state ~= "book"
        and state ~= "quest"
end

--- The reading of one of this character's professions: the catalogue has no
--- name of its own for all of them, Mining among others.
function View:ownSkill(id)
    local profiles = self.core.profiles
    local profile = profiles and profiles:localProfile(self.core.character)
    for _, row in ipairs(profile and profile.professions and profile.professions.values or {}) do
        if row.id == id then
            return row
        end
    end
    return { id = id, name = "" }
end

-- What stands for the step when it cannot be worked out: open the profession.
local function faultState(skill)
    return {
        path = true,
        fault = true,
        action = "next",
        kind = L.professionStepKinds.next,
        title = L.farmReadProfession:format(skillName(skill)),
        lines = {},
        left = 1,
        openProfession = true,
        icon = professionArt[skill.id],
        profession = skillName(skill),
        skill = skill.id,
        rank = skill.rank,
        maximum = skill.maximum,
    }
end

-- Keeps the step of now for the page and for the window that follows it.
function View:presentGuidami(selected, profile, faction, level)
    self:presentSources(selected, self.evidence.result)
    -- The page stands on its own: a fault here must not take the button away.
    local ok, state = pcall(self.pathState, self, selected, profile, faction, level)
    if not ok then
        addon.fault(state)
        state = faultState(selected.cooking or selected)
    end
    self:presentStep(state, selected.cooking or selected)
    self:presentOpener(self.readProfession, state)
    self:chooseGuided(state, selected.cooking or selected)
    state, self.guidamiInputsPending = self.guidamiState, nil
    self.farmDiagnostic = state
            and {
                mode = self.farmingEnabled and "on" or "off",
                action = state.action,
                zone = state.action == "gather" and state.map or nil,
                vendor = state.vendor,
                left = state.left,
                text = state.title,
                icon = state.icon,
            }
        or nil
    local enabled = not self.core.settings or self.core.settings.guidamiEnabled ~= false
    self.guideToggle:SetShown(state ~= nil and enabled)
    self:presentToggle()
    self:layout()
    if self.farmingEnabled and self.guidamiChanged then
        self.guidamiChanged()
    end
end
