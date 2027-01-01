# Viperium — development environment and release

**Version naming.** The internal release line is now **3.0.0** (minimum 3.0.0). The "1.0" names in this file, ROADMAP.md and TESTING.md (for example "Internal 1.0 release candidate" and `1.0.0-rc.N`) are historical scope labels for the milestone plan, not package versions.

**Repository visibility (owner decision, 2026-12-22).** The repository stays **public** (owner: public source is expected for addons). Configured artifacts are produced by the `package.yml` workflow from the `VIPERIUM_GUILD_HASH` secret and can be downloaded by any signed-in GitHub user, so the guild digest is effectively public. This is accepted: the digest only lets someone confirm a guild name they already suspect; it is an access filter, not authentication (S2), and grants no access to guild data.

## Initial setup (owner)
1. Create a private GitHub repository `Viperium`, default branch `main`. Initialize with README if needed, then replace with supplied README. Do not choose an arbitrary license: original-code project license is still undecided. Restrict repository access to collaborators. Enable 2FA on GitHub.
2. Clone locally using GitHub Desktop, Git CLI or VS Code. Extract the design package into repository root so AGENTS.md, PROMPT.md and SPECIFICATION.md are at root, not nested. Commit `docs: initialize Viperium project specification` and push. Do not add WoW installation files, real SavedVariables, secrets or downloaded reference addon source.
3. Connect GitHub to Codex and select only this repository. Create an environment for Viperium if using cloud Codex. Start with default Linux image/automatic setup, no environment secrets, no release credentials. Allow internet only for reference and dependency downloads (prefer domain allowlist for GitHub/raw.githubusercontent.com, package registries and official docs as needed; allow more only after review). Do not grant broad network access permanently. Setup scripts should install pinned tools, not publish. Start with empty/default setup if repo only contains docs; ask agent to create reproducible setup script and CI in 0.1. Cloud cannot run the Windows WoW client; manual tests locally.
4. For Windows local development: Git, VS Code (optional LuaLS extension), Codex local/IDE if preferred. Keep repo outside game folder (e.g. C:\Dev\Viperium). Use PowerShell. Install Lua/test tools after agent confirms compatible Lua runtime and pins versions. No need to install a backend or database. In Battle.net use Show in Explorer for the actual Forever client and locate Interface\AddOns. Do not assume folder name. `/run print(GetBuildInfo())` and `/console scriptErrors 1` in game. Agent should supply a deploy script with configurable AddOns path, safety checks and copy of only Viperium runtime; use reload or restart as needed.
5. Give Codex PROMPT.md and review milestone 0.1 output before continuing. For diagnostics gather build, relevant error messages and redacted test outputs, not real SavedVariables. Keep credentials in local protected store/GitHub Secrets only when needed.

## GitHub workflow
Main protected where supported; feature branches and reviewed PRs, required lint/test checks. Agent creates .gitignore (runtime data, local config, reference downloads, build artifacts), .editorconfig, formatter and static checks, test runner, reproducible package command. GitHub Actions install pinned dependencies, test, build ZIP and upload artifact for review; no auto-publish until approved. Git tags SemVer, changelog, rollback by previous artifact. Add contribution guide and license notices before external distribution. Do not publish private repository contents as addon archive.

## Release packaging

Use `major.minor.patch`. Increase patch for visual changes and hotfixes, minor for backward-compatible functionality and major for an incompatible application protocol. 3.0.0 is such a major: it removed the 2.x presence handshake and leader policy records, and its minimum is 3.0.0. Build mode is separate metadata. GitHub Actions' **Run workflow** accepts **mode**, **version** and **minimum_version**. CLI equivalents are `--mode`, `--version` and `--minimum-version`. A new major defaults to that major's `.0.0`.

For a mandatory fix, set the minimum to the fixed version. Commit both values in `Base.lua` and `Viperium.toc` so later builds continue to carry the minimum. The packager rejects a minimum above the packaged version, a minimum from a different major and a downgrade from the source minimum. Update the addon administrator's client (Muzio) and log in with it: it publishes the raised floor as a new revision once per compiled value. Local builds enforce their own minimum immediately. Clients suspend on learning an excluding minimum and remember it across reloads. A client that has never heard the policy learns it at the next overlap with the administrator.

The administrator can also change the floor in game without a new build: `/vm minimo <x.y.z>` (same major, not above the administrator's version) publishes a new revision, and the latest revision wins, so a floor can be lowered to roll back. A client already suspended stops listening and needs an upgrade; lowering helps only clients not yet suspended. The administration page shows the floor in force and its revision. Packaging for another administrator: set `VIPERIUM_ADMINISTRATOR="First Surname"` (or the `VIPERIUM_ADMINISTRATOR` repository variable for the workflow). Private debug artifacts and operational artifacts use the same source; share the intended build mode with recipients.
Archive root `Viperium/` with correctly named TOC and runtime modules, approved icon converted to client-supported format, localization, bundled licensed dependencies and notices. Exclude docs, AGENTS, tests, source references, CI, local config, SavedVariables and secrets. Ensure no explicit guild name in package or metadata. Confirm target Interface/build, install on clean client and run tests. Keep project name availability provisional until slug registered.

## Desktop app releases

The desktop app reads the GitHub releases of this public repository, so members need no account and the app holds no credential. If the repository ever becomes private, the packages need a public repository of their own.

Setup, once, by the owner on Windows: `powershell -ExecutionPolicy Bypass -File scripts\Nuove-Chiavi.ps1`. It creates the signing key on that PC and guides through the secret `TAURI_SIGNING_PRIVATE_KEY` and the variable `VIPERIUM_UPDATE_PUBKEY`. The secret `VIPERIUM_DISCORD_SERVER` holds the ID of the Discord server, so members never write it. Keep a copy of the key: installed apps accept no other. This key costs nothing and is not a Windows certificate, which the owner declined (2026-12-24): Windows says "Editore sconosciuto" at the first start.

To publish, run **Viperium package** on the wanted branch with mode `production`, `publish` = `trial` or `stable`, and `notes` with two short lines in Italian separated by ` / `. The run is the owner's approval. With `publish` = `check` it builds, signs and verifies the same files without publishing or keeping them. It creates one release `vX.Y.Z` with the two addon packages and their signatures (see [Two packages](#two-packages)), `Viperium-Installer.exe` and `latest.json`. Raise `version` in `desktop/Cargo.toml` when the app itself changes, or installed apps keep the old one. The app finds its new version alone and installs it when the user accepts in the window. The production package contains the guild digest and anybody can download it.

- **Version of the addon.** Raise it in `Viperium/Viperium.toc`, `Viperium/Base.lua`, `ViperiumDB/ViperiumDB.toc` and `ViperiumDB/Contents.lua`. The packager refuses different versions.
- **Novità in the game.** Add an entry on top of `L.releaseChanges` in `Viperium/LocaleReleases.lua`: one note for each thing a member notices, `{ page, kind, title, detail }` as its comment says. No advice to reload or reopen the game there; it goes in `notes`.
- **Before a release that changes the app** run **Viperium app update** with the published version and `over`: it installs this source over it, as the updater would, and publishes nothing.
- **After a release** run **Viperium app update** with the previous version: a Windows machine of GitHub installs it, presses the update button and checks that the new app opens.
- **Trial versions** are GitHub prereleases. Only who turned on "Ricevi anche le versioni di prova" gets them, except before the first stable version, when everybody does. To make one stable, edit the release and clear "Set as a pre-release".
- **Suspending a version**: edit the title of its release to `SOSPESA: motivo`. The apps stop installing it and, within fifteen minutes, tell the addon, which shows only a notice at the next login or `/reload` until a newer version arrives. Members without the app are not reached: for them raise the minimum version with the next release. There is no return to an older version (owner, 2026-12-24).

### Two packages

| Package | Folders | For |
|---|---|---|
| `Viperium-X.Y.Z.zip` | `Viperium`, with the game data inside | App up to 0.2.9, which refuses any other folder; `Install-Viperium.ps1`; an update while the game is open without `ViperiumDB` |
| `Viperium-X.Y.Z-split.zip` | `Viperium` and `ViperiumDB` | App from 0.2.10 |

The game finds a new addon folder only when it starts. The app therefore installs `ViperiumDB` for the first time with the game closed, and moves an install of the same version by itself. The first package can go once every app is 0.2.10 or later.

### Microsoft Store

The Store copy is the same program in an MSIX package, signed by Microsoft, so Windows shows no warning. The GitHub installer stays.

1. Run **Viperium package** on the wanted branch with mode `production` and `publish` = `store`. It publishes nothing: it packs the app, installs it on a Windows machine beside the last published app and again as a first installation, and keeps the artifact `Viperium-store` for 14 days.
2. The owner uploads `Viperium-Store.msix` in Partner Center. Texts, notes for certification and the reason for `runFullTrust` are in [desktop/store/SCHEDA.md](desktop/store/SCHEDA.md); the privacy policy is [docs/PRIVACY.md](docs/PRIVACY.md).

- The package version is the app version with the first number raised by one (0.2.7 becomes 1.2.7.0): the Store wants it above zero and keeps the fourth number. Every submission needs a higher app version.
- Windows does not replace an app that is running, and this one stays near the clock. So the app itself asks the Store for a newer version (`StoreContext`, every hour and when the window opens), offers it in the window and, where the Store may update apps without a question, installs it alone while the window is closed. This works from 0.3.8: an older copy waits for the Store.
- **Viperium app update** with `store` = `published` reads the public listing and tries the app that the Store gives today, on a clean Windows. With `store` = `update` it builds this source as an old version, which must find the published one and move to it. `from` = the ID of a run takes the package of that run as the old one. With `store` = `day` it uses the published app as a member does: installation, calendar, guides, no network, trials and back to the stable version, an update with the game open, and the installed addon that reads the data of the app. A program with the name of the game stands for the game.
- Addon updates reach Store users from the GitHub releases as for everybody. Only a change of the app needs a new submission.
- Keep `docs/PRIVACY.md` true when a feature changes what leaves the PC, and its address in Partner Center reachable.

## Internal 1.0 release candidate

For 3.0.0 the session plan is [TESTING.md › 3.0.0 client sessions](TESTING.md#300-client-sessions) and the tester guide is [docs/TESTER.md](docs/TESTER.md). Use the configured debug artifact for the consolidated acceptance session and export only the built-in report. Keep the final native client results, coexistence with World of Tools, clean installation and upgrade checks, and publication approval as explicit release gates. Production packaging comes from the same commit and removes the debug logger, probes, rehearsal transport and test report. Run the existing Windows installer fixture and check the same candidate on all participating clients.

## CurseForge
Confirm the unlisted workflow below before scheduling multi-client tests through CurseForge. Run the install and update trial after the owner approves distribution and reviews the license and [Blizzard addon policy][blizzard-policy]. For future automated publishing, use a restricted publishing token in GitHub Actions Secrets and a manually approved trigger. Verify the package and its download hash locally, then document the tested update procedure.

## Internal 0.1 review build

Use `bash scripts/check.sh` from the checkout root. Packaging now requires the guild digest: `VIPERIUM_GUILD_HASH=<hash> python3 scripts/package.py --mode debug` (or `--mode production`). For a local build that must never be distributed, `python3 scripts/package.py --mode debug --unconfigured`: it stays closed in the game. The digest itself comes from `/vm hash`. The workflow produces a review ZIP, and the [development guide](docs/DEVELOPMENT.md) describes the Windows installer and the pending Forever client checks. The project license and public distribution gate remain open.

### Draft setup for CurseForge App updates

- Create a World of Warcraft addon project named **Viperium** and select **WoW Forever** and the tested game version when submitting its file. Check the name and slug in the author dashboard.
- Suggested summary: “Strumenti di collaborazione in italiano per una gilda di World of Warcraft: Forever.”
- Suggested description: “Versione di prova di Viperium per WoW Forever. Apri la finestra con `/vm` o `/viperium`. Questa versione include verifica di appartenenza alla gilda, diagnostica e rilevamento degli altri client Viperium.”
- Verify the administrator's permission records on a second client (native leader and deputy authority was removed in 3.0.0) and the omission of the role preview and Diagnostics for non-administrators from production before submitting a CurseForge file.
- Confirm the project license, icon, and distribution visibility with the owner. GitHub Actions injects the expected guild hash from a repository secret and the archive exposes it to anyone who downloads it. Confirm distribution intent before uploading.
- An approved Beta or Release file is required for a new project to appear in the app. Submit the first approved candidate as Beta. For subsequent Alpha files, select the Alpha release type for Viperium on each test machine. Confirm the change in version on both installations and verify that the local configuration survives.
- CurseForge App updates the addon runtime. WoW SavedVariables remain per installation unless transferred separately.

See the [project creation guide][creation] and [file types and app eligibility][types].

### Unlisted app distribution check

Public evidence reviewed 2026-11-28. CurseForge documents Forever support in the app. The public TradeSkillMaster Forever file has an install page with a `curseforge://install` link containing the project and file IDs. The page and link were verified on the web. App execution and hidden-project behavior could not be verified from that public example. [Known issues for WoW Forever][known-issues] · [public Forever file][example-file] · [public install page][example-install].

The **Experimental** project setting hides a project from website searches and disables app sync. The **Alpha** file type controls which eligible files a user receives. CurseForge documents an approved Beta or Release as the starting point for app sync on a new project and lists subsequent uploads as **Under Review**. Initial approval does not guarantee that later files skip moderation. The reviewed WoW help and author documentation does not establish a project setting that combines hidden search, link-based app installation and later Alpha updates. [File submission and project types][types] · [WoW app FAQ][wow-faq].

Draft for CurseForge support

> Can a World of Warcraft: Forever addon be hidden from website and app discovery while a tester without a project role installs it from a direct link and receives subsequent Alpha updates in the CurseForge App? Which project setting and initial file type enable this? Does each subsequent file go through moderation?

If support confirms the workflow and the owner approves the trial, install candidate A from the direct link on a tester's computer using an account with no project role and select the Forever instance. Verify the project stays absent from search. After candidate B clears moderation, select Alpha for Viperium, use **Update**, and check the installed version and preserved SavedVariables. Verify rollback with candidate A.

Use the GitHub updater on the maintainer's PCs. It downloads the configured GitHub Actions artifact with repository access. Release downloads in the private repository also require access. For rotating testers without that access, keep one configured ZIP per consolidated session and use the Windows installer already documented. When two-client checks resume, group peer discovery, policy receipt, reload recovery, and 0.2 profile exchange. [GitHub updater](docs/DEVELOPMENT.md#update-directly-from-github) · [GitHub release access][github-releases].

[blizzard-policy]: https://us.forums.blizzard.com/en/wow/t/ui-add-on-development-policy/24534
[creation]: https://support.curseforge.com/support/solutions/articles/9000197241-creating-and-submitting-a-project
[types]: https://support.curseforge.com/support/solutions/articles/9000197242-file-project-types-and-additional-fields
[known-issues]: https://support.curseforge.com/support/solutions/articles/9000196615-curseforge-known-issues
[example-file]: https://www.curseforge.com/wow/addons/tradeskill-master/files/9718554
[example-install]: https://www.curseforge.com/wow/addons/tradeskill-master/install/9718554
[wow-faq]: https://support.curseforge.com/support/solutions/articles/9000198422-world-of-warcraft-addons-faq-and-troubleshooting
[github-releases]: https://docs.github.com/en/repositories/releasing-projects-on-github/about-releases
