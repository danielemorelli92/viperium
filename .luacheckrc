std = "lua51"
max_line_length = false -- StyLua handles layout.

files["Viperium"] = {
    read_globals = { "bit", "CreateFrame", "GameTooltip", "UIParent", "Minimap", "C_Timer" },
    globals = { "SlashCmdList", "ViperiumDB", "SLASH_VIPERIUM1", "SLASH_VIPERIUM2" },
}
files["tests"] = {
    globals = { "bit" },
}
