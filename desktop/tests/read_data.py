"""The installed addon reads the data that the app wrote for it.

    python desktop/tests/read_data.py ADDONS

Needs lupa, for the Lua 5.1 of the game. Prints numbers, never names.
"""

import sys
import time
from pathlib import Path

from lupa.lua51 import LuaRuntime

addons = Path(sys.argv[1])
lua = LuaRuntime(encoding="latin-1")
load = lua.eval("function(text, name, addon) return assert(loadstring(text, name))('Viperium', addon) end")


def run(path, addon=None):
    load(path.read_bytes().decode("latin-1"), path.name, addon)


addon = lua.table()
for name in (addons / "Viperium" / "Viperium.toc").read_text("utf-8").split():
    if name.endswith(".lua"):
        run(addons / "Viperium" / name, addon)
    if name == "DesktopData.lua":
        break
run(addons / "ViperiumDB" / "App.lua")
source = lua.globals().ViperiumDesktop
presence = addon.DesktopData.presence(source, int(time.time()))
assert presence, "the addon finds nobody in the data of the app"
people = len(presence.others) + sum(len(channel.members) for channel in presence.voice.values())
print(f"ok: the addon reads the app {source.app}: {len(presence.voice)} voice channels, {people} names, {presence.online} online")
assert people or not presence.online, "the names were lost"
