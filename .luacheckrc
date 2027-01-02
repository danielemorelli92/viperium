std = "lua51"
max_line_length = false -- StyLua handles layout.

files["Viperium"] = {
    read_globals = { "bit", "CreateColor", "CreateFrame", "GameTooltip", "UIParent", "Minimap", "C_Timer", "date", "PixelUtil", "GetCursorPosition" },
    globals = { "SlashCmdList", "ViperiumDB", "ViperiumExport", "ViperiumData", "SLASH_VIPERIUM1", "SLASH_VIPERIUM2", "ViperiumToggle" },
}
files["ViperiumDB"] = {
    read_globals = { "GetLocale" },
    globals = { "ViperiumData" },
}
files["tests"] = {
    globals = { "bit" },
}
