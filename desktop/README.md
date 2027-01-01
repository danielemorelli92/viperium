# Viperium desktop companion

A Windows tray app (Tauri 2, Rust, plain HTML) that keeps the addon up to date and carries data between the game, Discord and the PC.

- `core/`: all the logic, without network, window or secrets. `cargo test -p viperium-desktop-core` runs everywhere.
- `core/src/features/`: one file for each feature, listed in `features::all`. To remove one, delete its file, its line there and its card in `ui/index.html`.
- `app/`: the window, the tray icon, the network, the Windows Credential Manager and the update of the app itself.
- `ui/`: the only page, without a build step. `node desktop/tests/pages.js [folder]` opens it in every state, without the app behind it, and saves the pictures. After a change to the guides `node desktop/tests/guides.js` opens all their pages, in forty seconds. The pictures of `ui/img` are paintings: `scripts/cut_icons.py` makes the icons, `scripts/cut_scenes.py` the scenes.

## Guides

The pages **Dungeon e Raid** and **Classi** (`ui/guides.js`, `ui/guides.css`) draw `ui/guides.json`. It is written from the addon: after a change to a guide run `python3 scripts/generate_app_guides.py`; `scripts/check.sh` fails when the file is old. If it says that items have no name, add them with `--names` ([REFERENCES.md](../REFERENCES.md#names-of-the-items-in-the-guides-of-the-app)).

- The file holds pages made of blocks (`t` is the kind: `steps`, `cards`, `drawing`...). The app knows how to draw the kinds, not the guides; it leaves out a kind it does not know. A new kind needs a new version of the app. Raise `format` in the generator and in `core/src/guides.rs` only when an older app would show something wrong: it then keeps its own copy.
- `scripts/package.py` puts the same text in the package of the addon, in `ViperiumDB/AppGuides.lua`, which no TOC names. The app reads that one, so new guides arrive with the addon; its own copy is for an older addon.
- Our pictures of abilities, items and bosses: `python3 scripts/cut_guide_pictures.py FOLDER`, then the generator. They go in `ui/img/pictures/`, their names in `catalogues/guide_pictures.tsv`; several names may share one. The app finds a picture by the name on the page, and without one shows a sign, a letter or the name only. In `guides.json` a picture is a file; `package.py` puts its content there (WebP in base64), so new ones reach the apps from 0.3.12 with the addon. `AppGuides.lua` stays under 16 MB.
- Pictures of the pages: `scripts/cut_app_guides.py` cuts covers, floors, maps and signs from the textures of the addon into `ui/img/guides/`. A new dungeon needs it, and a new version of the app. Nothing comes from the game.

What it never does: read the game's memory or screen, touch its process or traffic, press keys, or give combat information. It lists the running programs by name, only to know whether the game is open, and reads which program has the window in front only while a new version waits to be told.

**A new version with the game open** (`Engine::tell_in_game`, `app/src/banner.rs`, `ui/banner.html`): besides the Windows notification, which Windows holds back while a game fills the screen, a small window of the app comes over the game for 12 seconds, once for each version, as soon as the game is in front. It says whether `/reload` is enough. It never takes the focus, and the clicks only on its X, which closes it before. `over_game` in the options turns it off. The app cannot know about combat, so it stays small, silent and at the upper edge. `desktop/tests/banner.ps1` tries it on Windows with a window that stands for the game.

| Path | Use |
|---|---|
| `_forever_/Interface/AddOns/Viperium` | Replaced by signed packages only |
| `_forever_/Interface/AddOns/ViperiumDB` | Replaced with `Viperium` by the same signed package, always at the same version |
| `_forever_/Interface/AddOns/ViperiumDB/App.lua` | Written by the app, read by the addon at login and at `/reload`; kept when the package is replaced |
| `_forever_/Interface/AddOns/ViperiumDB/AppGuides.lua` | Read for the guides; comes with the package, the game does not load it |
| `_forever_/Interface/AddOns/Viperium_Dati` | The same file for installs without `ViperiumDB`; removed once it is there |
| `_forever_/WTF/Account/*/SavedVariables/Viperium.lua` | Read for the calendar (`ViperiumExport`), never written; deleted only if the user asks while uninstalling, with the game closed |
| `%LOCALAPPDATA%/io.github.danielemorelli92.viperium` | Settings, what was published |
| Windows Credential Manager, `Viperium` | The access of the player with Discord. Discord webhook and bot token, from versions before 0.2.7 or when the features for officers are back |

The addon also exports `removed`, the keys of the events deleted in the game (absent before addon 3.6.2). The app edits the Discord message of each one into "Annullato"; the field is optional, so the format number does not change.

**Access with Discord** (`core/src/account.rs`, `core/src/callback.rs`, `app/src/signin.rs`): OAuth2 authorization code with PKCE, a public client, so there is no secret. The browser comes back to `http://127.0.0.1:47631/discord`, or port 47632 when the first is taken; both are registered for the application on discord.com/developers. Scopes: `identify` and `guilds.members.read`. `CLIENT` holds the public ID: while it is empty the window does not offer the access.

In the Microsoft Store package (`store/`, `app/src/store.rs`) the same program leaves updates, autostart and removal to Windows, keeps its settings in a folder of its own, offers to replace the app from GitHub and starts with "Chi è su Discord" off.

Both sides read `tests/fixtures/desktop_dati.txt`; after a change of format, regenerate it with `UPDATE_FIXTURES=1 cargo test -p viperium-desktop-core` and run the addon tests.

Development: `npx @tauri-apps/cli@2.13.1 dev` in `app/`. A build without `VIPERIUM_UPDATE_PUBKEY` opens but refuses to install packages. Releases: [RELEASE.md](../RELEASE.md#desktop-app-releases).
