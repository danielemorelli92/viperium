-- A stand-in for QuestIT where it decides the language of Viperium's own
-- texts (Terms.lua): active and in Italian, or as told.
return function(language, area)
    return {
        Core = {
            Italian = function()
                return language ~= false
            end,
            Enabled = function(name)
                return language ~= false and name == "interface" and area ~= false
            end,
        },
    }
end
