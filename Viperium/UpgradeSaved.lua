local _, addon = ...
-- Equipaggiamento: the list kept in the private record of the character, shown
-- at the next login until the first reading is over.
local L = addon.L
local View = addon.UpgradeView
local ui = View.ui
local entrySourceGroup, gainValue, personalMember, personalRowCurrent =
    ui.entrySourceGroup, ui.gainValue, ui.personalMember, ui.personalRowCurrent
local personalText = ui.personalText

-- A personal row as table cells: title, meta line, replaced item, slot,
-- gain and the extra tooltip lines.
-- The saved Per me list. The scan needs item data the client loads only
-- on request, so the first open of a session used to wait on a loading card
-- although nothing had changed. The last complete list is kept in the
-- character's private record under a key of everything it depends on
-- (addon and engine version, level, worn item links, role and talents) and
-- is shown at once while the scan runs; the scan's list replaces it.
local snapshotLimit = 90

local function snapshotKey(core)
    local member = personalMember(core)
    local profile = member and core.profiles and core.profiles:localProfile(core.character)
    if not profile or type(profile.equipment) ~= "table" then
        return nil
    end
    local parts = { addon.version, addon.Upgrade.version, tostring(member.level), tostring(member.classID) }
    for _, slot in ipairs(addon.Profile.slots) do
        local row = profile.equipment[slot]
        local link = row and type(row.link) == "string" and row.link:match("item:[%-%d:]+")
        parts[#parts + 1] = link or (row and tostring(row.id)) or "-"
    end
    local combat = type(profile.combat) == "table" and profile.combat or {}
    parts[#parts + 1] = ("%s:%s"):format(
        tostring(addon.Profile.playedRole(combat) or combat.role),
        tostring(combat.primary)
    )
    for _, talent in ipairs(profile.talents and profile.talents.values or {}) do
        parts[#parts + 1] = ("%s:%s"):format(tostring(talent.spellID), tostring(talent.rank))
    end
    return table.concat(parts, "|")
end

local function snapshotText(value)
    return type(value) == "string" and value:sub(1, 120) or ""
end

--- The last list of the character as plain choices, for other pages: nil once
--- the worn pieces, the build or the level changed.
function View.savedChoices(core)
    local record = core.private and core.private:record()
    local saved = record and record.upgradeSnapshot
    if type(saved) ~= "table" or type(saved.rows) ~= "table" or saved.key ~= snapshotKey(core) then
        return nil
    end
    local choices = {}
    for _, row in ipairs(saved.rows) do
        if type(row) == "table" and addon.Profile.id(row.id) and type(row.value) == "number" then
            choices[#choices + 1] = {
                id = row.id,
                link = type(row.link) == "string" and row.link or nil,
                slot = type(row.slotKey) == "string" and row.slotKey or nil,
                effort = L.equipmentEffort[row.effort] and row.effort or nil,
                place = snapshotText(row.place) or "",
                value = row.value,
                percent = type(row.percent) == "number" and row.percent or nil,
                owned = (row.owned == "bags" or row.owned == "bank") and row.owned or nil,
            }
        end
    end
    return choices
end

function View:savedSnapshot()
    local record = self.core.private and self.core.private:record()
    local saved = record and record.upgradeSnapshot
    local key = type(saved) == "table" and snapshotKey(self.core)
    if not key or saved.key ~= key or type(saved.rows) ~= "table" or #saved.rows == 0 then
        return nil
    end
    if self.snapshotSource == saved and self.snapshotProjection then
        return self.snapshotProjection
    end
    local pages, page, heading = {}, nil, nil
    for _, row in ipairs(saved.rows) do
        if type(row) == "table" and addon.Profile.id(row.id) then
            if not page or #page >= self.pageSize or row.section ~= heading then
                if not page or #page >= self.pageSize - 1 then
                    page = {}
                    pages[#pages + 1] = page
                end
                heading = row.section
                page[#page + 1] = { section = snapshotText(heading) }
            end
            page[#page + 1] = {
                cached = {
                    id = row.id,
                    link = type(row.link) == "string" and row.link or nil,
                    name = snapshotText(row.name),
                    detail = snapshotText(row.detail),
                    replaces = snapshotText(row.replaces),
                    slot = snapshotText(row.slot),
                    gain = snapshotText(row.gain),
                    value = type(row.value) == "number" and row.value or -math.huge,
                    groupKey = snapshotText(row.groupKey),
                    groupCaption = snapshotText(row.groupCaption),
                    groupKind = snapshotText(row.groupKind),
                    slotKey = type(row.slotKey) == "string" and row.slotKey or nil,
                    effort = L.equipmentEffort[row.effort] and row.effort or nil,
                    place = snapshotText(row.place),
                    owned = (row.owned == "bags" or row.owned == "bank") and row.owned or nil,
                    percent = type(row.percent) == "number" and row.percent or nil,
                    share = type(row.share) == "number" and row.share >= 0 and row.share <= 1 and row.share
                        or nil,
                    dungeon = addon.DungeonData.instances[row.dungeon] and row.dungeon or nil,
                },
            }
        end
    end
    self.snapshotSource, self.snapshotProjection = saved, #pages > 0 and pages or nil
    self.snapshotStates = type(saved.states) == "table" and saved.states or nil
    return self.snapshotProjection
end

-- Keeps the complete automatic list of all sources once the scan is done:
-- the one of the first look, which the longer list does not replace. `states`
-- are its slots without an answer.
function View:saveSnapshot(pages, first, states)
    if
        self.snapshotSaved == pages
        or self.manualSelection
        or self:sourceFilter()
        or self.initial
        or (self.pending or 0) > 0
        or not self.inventory
        or self.inventory.worker
    then
        return
    end
    local record = self.core.private and self.core.private:record()
    local key = record and snapshotKey(self.core)
    if not key then
        return
    end
    self.snapshotSaved = pages
    local last = record.upgradeSnapshot
    if not first and type(last) == "table" and last.first and last.key == key then
        return
    end
    local rows, service = {}, self.core.upgrades
    for _, page in ipairs(pages) do
        local heading
        for _, entry in ipairs(page) do
            if entry.section then
                heading = entry.section
            elseif #rows < snapshotLimit and not entry.cached then
                local result = entry.comparisonResult or entry.comparison
                local item = result and result.item
                if item and addon.Profile.id(item.id) and personalRowCurrent(self, entry) then
                    local name, detail, replaces, slot, gain = personalText(entry, service, nil)
                    local groupKey, groupCaption, groupKind = entrySourceGroup(entry)
                    local choice = addon.EquipmentChoices.read(self.core, entry)
                    rows[#rows + 1] = {
                        section = snapshotText(heading),
                        id = item.id,
                        link = type(item.link) == "string" and item.link:sub(1, 400) or nil,
                        name = snapshotText(name),
                        detail = snapshotText(detail),
                        replaces = snapshotText(replaces),
                        slot = snapshotText(slot),
                        gain = snapshotText(gain),
                        value = gainValue(result) > -math.huge and gainValue(result) or nil,
                        groupKey = snapshotText(groupKey),
                        groupCaption = snapshotText(groupCaption),
                        groupKind = snapshotText(groupKind),
                        slotKey = choice and choice.slot,
                        effort = choice and choice.effort,
                        place = choice and snapshotText(choice.place),
                        owned = choice and choice.owned,
                        percent = choice and type(choice.percent) == "number" and choice.percent or nil,
                        share = choice and choice.share,
                        dungeon = choice and choice.dungeon,
                    }
                end
            end
        end
    end
    record.upgradeSnapshot =
        { key = key, rows = rows, states = states, first = first, at = self.core.platform:serverTime() }
end
