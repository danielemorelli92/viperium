# What an addon may do in WoW Forever

Two things, kept here to be read again when needed: Blizzard's rules for addons, and the functions that the client refuses to an addon. Read on 2027-01-01 for build 1.60.1 (71619). Sources in [REFERENCES.md](../REFERENCES.md#what-the-client-refuses-to-an-addon-read-2027-01-01).

## The rules of Blizzard

The [UI Add-On Development Policy](https://us.forums.blizzard.com/en/wow/t/ui-add-on-development-policy/24534) is for every version of the game. In our words:

1. An addon is free: no paid version, download or service.
2. Its code can be read by anybody, nothing hidden.
3. It does not weigh on the realm or on other players: too many messages, needless loading, slow frames.
4. It does not advertise goods or services.
5. It does not ask for donations in the game.
6. Nothing outside the age rating of the game.
7. It respects the terms of use and the EULA: no automated play, no reading of the client from outside, no software that changes the game (section 1.C).
8. Blizzard can turn off any function of an addon.

What Blizzard says of the newer limits. They were written for Midnight; Blizzard said Forever takes its cues from there, with adjustments:

- What happens in a fight can be shown by an addon but not known by it ("secret values"): no decision is made from it. `Platform:plain` turns such a value into a missing one. The documentation of build 71619 marks these returns, so they exist in Forever.
- Realm names and ids that told one layer from another come back empty (November 2026, from an article).

## The kinds of refusal

| Kind | What the client does |
| --- | --- |
| Protected | Never from an addon. `ADDON_ACTION_FORBIDDEN`, the popup |
| Real click | Only while the player presses something, not from a timer. `ADDON_ACTION_BLOCKED` |
| Not in combat | Refused while `InCombatLockdown()`. `ADDON_ACTION_BLOCKED` |
| Protected frames | Moving, showing or hiding a secure frame in combat. We have none, and a secure template fails the checks |

**Taint** is the fifth way, and the one that is hard to see. A Lua function of Blizzard's interface called by an addon runs as the addon's code, and what it writes carries the addon's mark. When the client reads that value later and calls a protected function, the call is refused and the popup names the addon, long after and somewhere else.

With the **gamepad interface** this happens easily: the client keeps the window with the focus and the bound buttons in Lua, and reads them before `SetPreferredGamepadInteractTarget` at each change of target. So with that interface on, an addon should not:

- open or close a window of the client through its Lua (`ShowUIPanel`, `QuestMapFrame_OpenToQuestDetails`); a function of the client itself (`C_Map.OpenWorldMap`, `C_TradeSkillUI.OpenTradeSkill`) is the way;
- open a menu of the client: use `addon.ChoiceList.dropdown`;
- open the chat (`ChatFrameUtil.SendTell`, `OpenChat`): the mark stays on which chat line is active, and every later use of the chat spreads it until a `/reload`. Seen in the game on 2027-01-01. Use `GameWindows.whisper`;
- call `SetFocus` on a field of ours: it takes the keyboard from the chat, whose code then runs inside ours. Use `Theme.focus(field)`; `check_restricted_functions.py` refuses the direct call;
- put anything of ours inside a window of the client: its navigation looks at every button and mouse script there. The buttons on the quest details, the dressing room, the mailbox and under a chat link are not shown with this interface. Where a plain frame must be there, create it outside, then `SetParent`;
- add a name to `UISpecialFrames`, the list that Escape closes: the client reads it with Escape, at the death of the player, at a loading screen, at a loss of control (fear, stun: `HandlePlayerControlLost`) and when it opens a central or full window, and its code goes on with our mark. At a death with a window of ours open the popup of the death is born marked (`HandlePlayerDead`, `CloseAllWindows`), and from there the refusal. Other addons found it in the log of the game ([Myslot](https://github.com/tg123/myslot/pull/158), [Polestar](https://github.com/Polestar-Guides/polestar/pull/151)). Use `GameWindows.closeOnEscape(name)`;
- register a slash command: the chat runs it and then closes itself inside our code. Use `GameWindows.commands`: with this interface the command is not in the client's list, and it is heard after the client says that it does not know it.

The last two change with the interface, at the login and at `INPUT_DEVICE_INTERFACE_TRANSITION` (`GameWindows.sync`). `check_restricted_functions.py` refuses both lists in any other file. Many addons have the same popup with the gamepad: [WoWUIBugs 896](https://github.com/Stanzilla/WoWUIBugs/issues/896).

`GameWindows.gamepad(platform)` tells whether that interface is on. After opening anything of the client call `GameWindows.did(platform, action)`: a mark is then recorded at the action that left it.

## The lists

| File | What it has |
| --- | --- |
| `catalogues/restricted_functions.json` | `restricted`: what Blizzard's documentation of this build flags as restricted, without saying which kind. `protectedMethods`: the methods refused on protected frames. `wikiOnly`: what the client has and only the wiki, or we, call restricted |
| `catalogues/restricted_functions_wiki.txt` | The names of the wiki, for every version of the game, and those we added ourselves |
| `catalogues/interface_functions.txt` | The Lua functions of Blizzard's interface: calling one can leave a mark |
| `catalogues/restricted_uses.json` | Each one that Viperium names, in which files and why it is safe. **RISK** marks what is not settled |

`scripts/check_restricted_functions.py`, part of `scripts/check.sh`, fails when a file names a listed function without its reason, or when a reason is no longer needed. It reads names: a function reached through a name made at run time escapes it. A function that is in no list is not proved free.

After an update of the game:

```
git clone --depth 1 -b forever https://github.com/Gethe/wow-ui-source
git clone --depth 1 -b forever https://github.com/Ketho/BlizzardInterfaceResources
python3 scripts/generate_restricted_functions.py wow-ui-source BlizzardInterfaceResources/Resources/GlobalAPI.lua
python3 scripts/check_restricted_functions.py
```
