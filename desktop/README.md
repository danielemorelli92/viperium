# Viperium desktop companion

A Windows tray app (Tauri 2, Rust, plain HTML) that keeps the addon up to date and carries data between the game, Discord and the PC.

- `core/`: all the logic, without network, window or secrets. `cargo test -p viperium-desktop-core` runs everywhere.
- `core/src/features/`: one file for each feature, listed in `features::all`. To remove one, delete its file, its line there and its card in `ui/index.html`.
- `app/`: the window, the tray icon, the network, the Windows Credential Manager and the update of the app itself.
- `ui/`: the only page, without a build step. `node desktop/tests/pages.js [folder]` opens it in every state, without the app behind it, and saves the pictures. `scripts/generate_desktop_images.py` draws the icons of `ui/img`, `scripts/generate_desktop_scenes.py` its pictures (needs `pip install bpy`).

What it never does: read the game's memory or screen, touch its process or traffic, press keys, or give combat information. It lists the running programs by name, only to know whether the game is open.

| Path | Use |
|---|---|
| `_forever_/Interface/AddOns/Viperium` | Replaced by signed packages only |
| `_forever_/Interface/AddOns/ViperiumDB` | Replaced with `Viperium` by the same signed package, always at the same version |
| `_forever_/Interface/AddOns/ViperiumDB/App.lua` | Written by the app, read by the addon at login and at `/reload`; kept when the package is replaced |
| `_forever_/Interface/AddOns/ViperiumLive01` … | Copies of `App.lua` in addons loaded on demand, so the game can read them while it runs. As many as `X-Viperium-Live` in the TOC of the installed addon; written again only while the game is open |
| `_forever_/Interface/AddOns/Viperium_Dati` | The same file for installs without `ViperiumDB`; removed once it is there |
| `_forever_/WTF/Account/*/SavedVariables/Viperium.lua` | Read for the calendar (`ViperiumExport`), never written; deleted only if the user asks while uninstalling, with the game closed |
| `%LOCALAPPDATA%/io.github.danielemorelli92.viperium` | Settings, what was published |
| Windows Credential Manager, `Viperium` | The access of the player with Discord. Discord webhook and bot token, from versions before 0.2.7 or when the features for officers are back |

The addon also exports `removed`, the keys of the events deleted in the game (absent before addon 3.6.2). The app edits the Discord message of each one into "Annullato"; the field is optional, so the format number does not change.

**Access with Discord** (`core/src/account.rs`, `core/src/callback.rs`, `app/src/signin.rs`): OAuth2 authorization code with PKCE, a public client, so there is no secret. The browser comes back to `http://127.0.0.1:47631/discord`, or port 47632 when the first is taken; both are registered for the application on discord.com/developers. Scopes: `identify` and `guilds.members.read`. `CLIENT` holds the public ID: while it is empty the window does not offer the access.

In the Microsoft Store package (`store/`, `app/src/store.rs`) the same program leaves updates, autostart and removal to Windows, keeps its settings in a folder of its own, offers to replace the app from GitHub and starts with "Chi è su Discord" off.

Both sides read `tests/fixtures/desktop_dati.txt`; after a change of format, regenerate it with `UPDATE_FIXTURES=1 cargo test -p viperium-desktop-core` and run the addon tests.

Development: `npx @tauri-apps/cli@2.13.1 dev` in `app/`. A build without `VIPERIUM_UPDATE_PUBKEY` opens but refuses to install packages. Releases: [RELEASE.md](../RELEASE.md#desktop-app-releases).
