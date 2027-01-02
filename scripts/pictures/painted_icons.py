"""The painted icons of the addon and of the app (DECISIONS.md, "Painted icons").

Each sheet of the painter with its columns and the icons on it, row by row.
"""

SHEETS = {
    "prova-icone-e-mappe/1-sei-icone.png": (3, ["members", "dungeon", "groups", "crafting", "competitions", "classGuide"]),
    "gruppo-11-icone/1-foglio-a.png": (3, ["overview", "announcements", "activities", "upgrades", "recipeExchange", "calendar"]),
    "gruppo-11-icone/2-foglio-b.png": (3, ["tournaments", "notifications", "publicCopies", "diagnostics", "administration", "options"]),
    "gruppo-11-icone/3-foglio-c.png": (3, ["close", "quest", "help", "guild", "discoveries", "treasury"]),
    "gruppo-11-icone/4-foglio-d.png": (3, ["search", "voice", "chat", "plane", "refresh", "flask"]),
    "gruppo-11-icone/5-foglio-e.png": (2, ["power", "monitor", "folder", "bin"]),
}

# The cells of Viperium/SectionIcons.tga, in the order of `painted` in Viperium/Theme.lua.
PAINTED = [
    "overview", "members", "announcements", "activities", "crafting", "upgrades", "recipeExchange", "calendar",
    "groups", "competitions", "tournaments", "notifications", "publicCopies", "diagnostics", "administration",
    "options", "close", "quest", "dungeon", "help", "guild", "discoveries", "treasury", "classGuide", "search",
]
# The icons of the app for PC, in desktop/ui/img.
APP = [
    "overview", "voice", "calendar", "options", "chat", "plane", "refresh", "flask", "folder", "power", "monitor",
    "bin", "notifications", "dungeon", "classGuide",
]
