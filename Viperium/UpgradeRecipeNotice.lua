local _, addon = ...
-- "An artisan has learned a recipe that improves you": the packet with the IDs of
-- the recipe, and the notice to whom its item helps.
local Notice = {}
addon.UpgradeRecipeNotice = Notice

local lifetime, limit = 180, 16

function Notice.packet(profession, recipe, item, at)
    return ("U|%d|%d|%d|%d"):format(profession, recipe, item, at)
end

function Notice.isPacket(message)
    return type(message) == "string" and #message <= 45 and message:match("^U|%d+|%d+|%d+|%d+$") ~= nil
end

--- The server time a notice of a recipe carries; nil for any other message.
function Notice.learnedAt(message)
    return tonumber(message:match("^U|%d+|%d+|%d+|(%d+)$"))
end

local function signal(key)
    if addon.DebugLog then
        addon.DebugLog.event(key)
    end
end

function Notice.learned(profiles, recipe, base)
    local id = addon.Profile.id(recipe)
    local at = profiles.platform:serverTime()
    if not id or not at then
        return
    end
    local queue = profiles.learnedForUpgrade
    if #queue >= limit then
        table.remove(queue, 1)
    end
    queue[#queue + 1] = { recipe = id, base = addon.Profile.id(base), at = at }
end

function Notice.observeRecipes(profiles, profile, at)
    local core = profiles.core
    local queue = profiles.learnedForUpgrade
    for index = #queue, 1, -1 do
        local pending = queue[index]
        if at - pending.at > 1800 then
            table.remove(queue, index)
        else
            for profession, group in pairs(profile.recipes or {}) do
                local recipe = group.values[pending.recipe] and pending.recipe or pending.base
                local row = recipe and group.values[recipe]
                local output = row and row.output
                if
                    row
                    and row.observedAt >= pending.at
                    and addon.Upgrades.eligibleRecipe(row)
                    and core.crafting:registered(core.character, profession)
                then
                    local outbox = profiles.recipeNotices
                    if #outbox >= limit then
                        table.remove(outbox, 1)
                    end
                    outbox[#outbox + 1] =
                        { message = Notice.packet(profession, recipe, output.item, at), at = at }
                    table.remove(queue, index)
                    signal("upgrade_recipe_verified")
                    break
                end
            end
        end
    end
end

function Notice.send(profiles, now)
    local queue = profiles.recipeNotices
    local nextNotice = queue[1]
    if not nextNotice or now < (profiles.nextRecipeNoticeAt or 0) then
        return false
    end
    local at = profiles.platform:serverTime()
    if not at or at - nextNotice.at > lifetime then
        table.remove(queue, 1)
        return false
    end
    local result = profiles.core:sendAddon(nextNotice.message, nil, addon.ProfileSync.prefix)
    profiles.nextRecipeNoticeAt = now + (result == "sent" and 15 or 5)
    if result == "sent" then
        table.remove(queue, 1)
        signal("upgrade_recipe_published")
    end
    return true
end

function Notice.receive(service, message, sender)
    local at = service.core.platform:serverTime()
    if not at or not Notice.isPacket(message) then
        return
    end
    local skill, recipe, item, stamp = message:match("^U|(%d+)|(%d+)|(%d+)|(%d+)$")
    skill, recipe, item, stamp = tonumber(skill), tonumber(recipe), tonumber(item), tonumber(stamp)
    if
        not (
            addon.Profile.id(skill)
            and addon.Profile.id(recipe)
            and addon.Profile.id(item)
            and addon.isInteger(stamp, math.max(1, at - lifetime), at + 30)
        )
    then
        return
    end
    local queue = service.recipeUpgradeQueue
    if #queue >= limit or service.recipeUpgradeSeen[item] then
        return
    end
    for _, row in ipairs(queue) do
        if row.sender == sender and row.recipe == recipe then
            return
        end
    end
    queue[#queue + 1] = { sender = sender, skill = skill, item = item, recipe = recipe, at = stamp, due = 0 }
    signal("upgrade_recipe_received")
end

function Notice.tick(service, now)
    local queue, core = service.recipeUpgradeQueue, service.core
    if #queue == 0 then
        return
    end
    local at = core.platform:serverTime()
    if not at then
        return
    end
    local checked = 0
    for index = #queue, 1, -1 do
        local row = queue[index]
        local remove = at - row.at > lifetime
            or service.recipeUpgradeSeen[row.item]
            or not core.roster.members[row.sender]
        if not remove and now >= row.due and checked < 2 then
            checked = checked + 1
            row.due = now + 5
            if core.crafting:registered(row.sender, row.skill) then
                local comparison, status = service:compare(tostring(row.item), nil, nil, true)
                if addon.Upgrade.isRecommendation(comparison) and comparison.item.transferable then
                    if #service.recipeUpgradeOrder >= 64 then
                        service.recipeUpgradeSeen[table.remove(service.recipeUpgradeOrder, 1)] = nil
                    end
                    service.recipeUpgradeSeen[row.item] = true
                    service.recipeUpgradeOrder[#service.recipeUpgradeOrder + 1] = row.item
                    core:notify(
                        "noticeRecipeUpgrade",
                        false,
                        comparison.item.name,
                        tostring(row.item),
                        "upgrades"
                    )
                    signal("upgrade_recipe_notified")
                    remove = true
                elseif status ~= "upgradeLoading" and status ~= "upgradeNoEquipment" then
                    remove = true
                end
            end
        end
        if remove then
            table.remove(queue, index)
        end
    end
end
