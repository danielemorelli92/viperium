# Viperium 0.1 development

The alpha targeted WoW Forever 1.60.1, build 71139, Interface 16001, Camelot project 18. The live client is now 1.60.1.71542 (observed 2026-12-18, [build log](research/engineering/builds/forever-build-log.md)); the 3.0.0 TOC still declares Interface 16001, to be confirmed on 71542 in session 0 of [TESTER.md](TESTER.md). Client-source evidence and the status of each API are in [FOREVER-API.md](FOREVER-API.md).

## Local checks and archive

Use x86-64 Linux, including WSL on Windows, with Bash, `cc`, GNU Make, curl, tar, unzip, coreutils and Python 3.10 or later. Start these commands at the checkout root.

```sh
bash scripts/check.sh
python3 scripts/package.py
```

The bootstrap caches verified files in `.tools/` using the script digest. It pins Lua 5.1.5, Lua BitOp 1.0.3, Luacheck 1.2.0, LuaFileSystem 1.8.0, argparse 0.7.1 and StyLua 2.3.1. The bootstrap uses TLS and checks each SHA-256 before extraction. Run `bash scripts/check.sh --format` to apply the Lua format. Checks require no credentials.

`scripts/check.sh` runs its parts side by side, one for each processor (`JOBS=2` for fewer), and shows the output of a part that fails: two to three minutes on four processors. `bash scripts/check.sh tests` runs only the parts with that text in their name. `tests/run.lua` holds the list of the test files: a new file goes into that list, and starts with `local addon, World, equal, test = ...`. While working on one area, run only its files or only some tests, with `LUA_CPATH` set as `check.sh` does:

```sh
export LUA_CPATH="$(echo .tools/*/lib)/?.so"
.tools/*/bin/lua tests/run.lua calendar calendar_pages
.tools/*/bin/lua tests/run.lua --only "role"
```

A test that needs the window starts the whole addon with `tests/game.lua`: `Game.start(addon, World, { guild = true })` loads the files of the TOC on the simulated client, logs the player in and waits for the login preload; its head lists the options and what the game it returns can do (`tick`, `fire`, `press`, `type`, `resize`). `tests/preview_world.lua` does it with the window open. A test that runs by itself takes `addon` and `World` from `Game.library()`.

`scripts/check.sh` also replays the handoff fixtures in `checks/`. They were written for texlua (Lua 5.3); `scripts/run_checks.lua` supplies the few 5.3 functions they use (`table.unpack`, `load` with a string chunk, `bit32`) and runs each one under the pinned Lua 5.1. Replay one by hand with `.tools/*/bin/lua scripts/run_checks.lua checks/<fixture>.lua Viperium [mode]`; set `LUA_CPATH` to `.tools/*/lib/?.so` as `check.sh` does. texlua is no longer needed. A fixture names the files of the addon that it loads: when one of these is divided, list its pieces in `divided` at the top of `scripts/run_checks.lua`. `checks/history/` stays outside the runner.

Configure the `VIPERIUM_GUILD_HASH` repository secret once for GitHub Actions. Packaging runs only from the manual **Viperium package** workflow (`package.yml`), separate from the checks in `check.yml`, and always injects the expected guild digest into the ZIP. The optional `VIPERIUM_ADMINISTRATOR` repository variable ("First Surname") replaces the administrator named in `Base.lua`. Every distributed archive must embed the digest: `python3 scripts/package.py` refuses to build without `VIPERIUM_GUILD_HASH` in the environment. `--unconfigured` builds a local development archive that uses the manual authorization path; never share it. The configured ZIP contains the digest, which the client compares with the guild digest computed at runtime. Both `/vm` and `/viperium` invoke the same commands.

`dist/` receives two ZIPs: `Viperium-X.Y.Z.zip` has the single folder `Viperium` with the game data inside, `Viperium-X.Y.Z-split.zip` has `Viperium` and `ViperiumDB` (see [Two packages](../RELEASE.md#two-packages)). Both hold the TOC and the files named in it. Entry order, times and permissions are fixed for reproducible bytes. The concept artwork remains a design asset until the icon is approved and tested in game. GitHub Actions runs the checks and retains a review artifact with the addon ZIP and Windows installer. Share build-specific testing instructions with the owner in chat. The Windows job exercises the installer in a temporary directory. Workflows have read-only repository permissions and have no release or CurseForge step.

## Offline preview of the window

`bash scripts/preview.sh [view ...]` draws the addon window without the game. `tests/preview.lua` starts the real addon (`tests/game.lua`) on the simulated client of `tests/preview_client.lua` with the fixture guild of `tests/preview_fixtures.lua` (the administrator, 18 members of several classes, crafting orders, calendar events, groups, a competition, a tournament, an announcement). It opens every page and sub-view at 1120×720 and at the 724×542 minimum, writes `build/preview/<view>.json` (every visible region: rectangle, paint order, color, texture, text lines, font size, scroll clip) and prints the layout lint per view. `scripts/render_preview.py` turns each dump into HTML and a PNG with the preinstalled Playwright Chromium (through Node; no browser download). `PREVIEW_SCALE=1.25` renders at the owner's UI scale. View names are in `Fixtures.views` (`home`, `progressione-equipaggiamento@min`, `home-hover-rail` with a hovered rail item, and so on).

The client mock resolves anchors with all nine points, offsets, relative regions, `SetAllPoints`, explicit and implicit sizes, scroll children and clipping, and refuses circular anchors like the game. It keeps strata, frame level, draw layer and sublevel, alpha, color, gradient and vertex color, draws the addon's own `.tga` art (the icon atlas with its texture coordinates) and placeholders for client art, fires `OnShow`, `OnHide`, `OnSizeChanged` and `OnUpdate`, and runs `C_Timer` callbacks. Text uses DejaVu Sans advance widths, which match Friz Quadrata within a few percent; the title font is taken as 11% narrower. Word wrap, ellipsis truncation, maximum lines, spacing and justification follow the client rules as far as they are known. HIGHLIGHT layers draw only for a hovered control. Font rendering, native templates (scroll bars, dropdowns, check buttons) and anything drawn outside the window are approximations: confirm a layout in game before release.

The lint reports visible text overlapping text or controls of another group (`overlap`), text or controls outside the window or wider than their scroll area (`outside`), visible buttons without text or icon (`empty`), regions of another page still shown (`leftover`) and Lua errors raised while a view is built (`error`). `scripts/check.sh` runs `tests/preview.lua --lint`: a finding missing from `tests/preview_allowlist.txt` fails, and so does an allowlisted finding that no longer occurs. The same lint runs a second time with `--wide`, the menu with its names that a new installation starts with (normal window only, the smallest has no room for it). `--cut` prints every text the page cuts: compare the lists with and without `--wide` after a change of the menu. After fixing a page, or to accept an intended change, run `bash scripts/preview.sh --update-allowlist` and review the diff.

## In-game rehearsals

Diagnostica › Prove lets the owner see in the game what is hard to wait for: a notice, a race window, a crowded or empty page. A rehearsal runs the real services, notices, windows and sounds on a sandbox core (`Rehearsal.lua`): an invented guild whose members have the surname Prova, a copy of the player's settings and a platform that cannot send. Nothing reaches the guild or the saved data. A case of `notices` closes the main window and runs two seconds later; the strip comes when nothing is left on screen, so list a new floating window in `Rehearsal:visible` and `Rehearsal:hide`. A new kind of record goes in `stores`, which Cancella le prove counts.

**When you add a notice, a floating window or a page state, add its rehearsal in the same change:**

1. In the file of its area (`RehearsalGroups`, `RehearsalEvents`, `RehearsalRaces`, `RehearsalDungeons`, `RehearsalGuild`, `RehearsalCharacter`, or `RehearsalCases` for the addon itself), call `add("notices", "myCase", function(stage) ... end)`, or `"scenes"` for a page, and put `"myCase"` in `Rehearsal.order` (`RehearsalCases.lua`) where the page should show it. Feed the record to the real service as if it had arrived (`stage.core.groups:acceptSnapshot(...)`), so the real rules decide the notice. Call `stage.core:notify(...)` only when the event cannot be built. Useful parts: `stage.guests` (GUIDs of the invented members), `stage:after(seconds, action)` for the next steps, `stage:openPage(page, key)` for a page, `stage.message` for a line on the final strip, and the helpers of `RehearsalCases.lua` (`signal`, `calendarEvent`, `race`, `enrol`, `points`, `announce`). A fourth argument of `add` sets how many members to invent (12 by default).
2. In `LocaleDiagnostics.lua`, add `rehearsalCases.myCase = { title, what happens and what to look at }`, in Italian.
3. If it shows something other than a plain notice card (`toast`), say what in `wanted` or `expected` of `tests/rehearsals.lua`. That test runs every rehearsal and fails on an error, a sent message or a change of the saved data.

A service or a page the sandbox does not have yet needs its own instance in `Rehearsal.new` and `services`, or a line in `pages` and `makeView` of `RehearsalWindow.lua`. Without its own instance the sandbox would reach the real service, which can send.

## Functions the client refuses

[ADDON-RULES.md](ADDON-RULES.md) has Blizzard's rules for addons, the functions an addon cannot freely call and how the checks use the list.

## Architecture and operating constraints

- `Main` binds client events and the slash command. `Platform` reads Forever APIs and handles restricted/absent values. `Core` gates domain calls and discards its session queues when authorization is lost. The native window is built on first use.
- `Store` opens an account-wide `ViperiumDB` at schema 2. The migration from the prototype schema 1 moves private settings without dropping guild partitions. The only schema 1 inputs so far are test fixtures. An unrecognized or future root stays intact and the addon locks writes. Partitions key on project, region and guild club ID. A guild-name mismatch locks the partition. Confirmed departure retires the current character, clears its attributed guild policy/audit data, and removes the partition when no known authorized character remains.
- The hash is an access filter. The owner can obtain it locally from `/viperium hash`. The implementation trims ASCII spaces, tabs and line breaks from the ends, lowercases ASCII A–Z, and hashes the remaining UTF-8 bytes. Other characters and internal spacing are kept as entered by the game. No command sets it: a copy made from the source stays closed until it is packaged with `VIPERIUM_GUILD_HASH`. A digest saved by an earlier version still counts. A same-named guild still receives a distinct native partition. Copied data or a modified client are outside this trust model.
- When the roster verifies the leader and all six native ranks, Viperium uses the native order for its default roles. Saved policy mappings take precedence. Only the addon administrator (the character named in `Base.lua`, resolved in the roster) saves a mapping or changes a capability, widening or narrowing it. A native rank binding contains a digest of the observed order and name. Changes to either require review of the mapping. Leader records saved by 2.x builds are discarded; the defaults apply until the administrator publishes. Current roster evidence is required at each client to apply a policy or use a privilege. An unknown or unbound rank keeps basic member access.
- `Sync` announces each session with one `HELLO` on `GUILD`. Peers answer once with a `WELCOME` whisper tied to the HELLO nonce, or with one guild beacon during a login wave; departures come from the native roster. Frames have independent protocol and storage versions, a strict 224-byte budget, and bounded queues, retries and expiry. Discovery with no confirmed peers is reported as waiting.
- Policy announcements carry one bounded operation. The direct sender is the actor, even for recovery via `WELCOME`. The administrator's record wins by revision and is the only policy record. Previous policies are reused on reload. A client with no local policy must contact the current author to obtain it. There is no authority from forwarded/claimed identity. There are no profile, inventory, private order, analytics or note payloads in protocol 1.
- Notification history is per character and bounded to 20 entries and 30 days. Repeat technical notices observe a local cooldown. The popup is deferred during combat. Diagnostic output contains versions, state and aggregate counts, with guild details limited by capability.

## Installer for the client phase

The review artifact also includes `Install-Viperium.ps1`. In Downloads, keep it next to the Viperium ZIPs and run it with WoW closed. It chooses the highest version across alpha, beta, release candidate and stable builds, and supports both standalone addon ZIPs and the enclosing GitHub Actions download. The default destination is the Forever client under `C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns`. Use `-ZipPath` to select a specific download and `-AddOnsPath` for a different install. Windows may require an elevated PowerShell for Program Files.

Open the Forever installation through Battle.net’s **Show in Explorer** and identify its existing `Interface\AddOns` directory. Use an ordinary checkout outside the game directory. Run from its root in PowerShell.

```powershell
.\scripts\Install-Viperium.ps1 -AddOnsPath 'C:\Games\World of Warcraft\<Forever client>\Interface\AddOns' -WhatIf
.\scripts\Install-Viperium.ps1 -AddOnsPath 'C:\Games\World of Warcraft\<Forever client>\Interface\AddOns'
```

Replace the example path with the real directory. Alternatively, extract the review ZIP to the AddOns directory and confirm that the resulting file is `Interface\AddOns\Viperium\Viperium.toc`. The installer stages the manifest files before swapping the directory. After a successful swap it deletes the previous runtime directory. A failed swap restores the recognized installation. The installer refuses to overwrite an unrecognized installation and keeps the `WTF` directory intact. Use the installer supplied with the current candidate.

### Update directly from GitHub

On the maintainer's own test PCs, install [GitHub CLI](https://cli.github.com/). Once per installation, run `gh auth login --hostname github.com --web` using an account with access to the private repository. Keep the latest copy of `Install-Viperium.ps1` in Downloads. With WoW closed, run:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Install-Viperium.ps1 -FromGitHub
```

The installer fetches the configured ZIP from the latest successful run of `package.yml` on `main`. It skips an equal version in the same mode or a newer installation. Updates use the same staged replacement as offline installations. For an invited tester without repository access, give them the configured inner addon ZIP for their specific session. They can install it with the offline ZIP mode or extract it manually. Keep GitHub CLI credentials on the maintainer's own machines. GitHub Actions artifacts expire, so refresh the artifact when needed.

## Single-client checks on the private alpha

1. Open Administration on the authorized test character and leave it open through roster refreshes for at least one minute. The mapped ranks and capability values stay visible. Editing pauses while the roster is being verified.
2. Note the policy revisions in `/vm diagnosi`, run `/reload`, reopen Administration and compare the mapping and revisions. For logout persistence, sign out to character selection and log back in on the same client. The saved mapping and revisions are expected to match.
3. If the account already has a QA alt outside the authorized guild, log into that alt and verify that shared access and Administration are unavailable. Return to the authorized character and verify that the mapping still loads. No guild membership change is needed.
4. Check the native minimap shortcut, window size and window position after reload. For the rest of this checklist, use a single client until a suitable installer and updater distribution path has been verified.

## Single-client checks for 0.2.0-alpha.3

Install the configured review ZIP once and verify `0.2.0-alpha.3` under `/vm diagnosi`. Enable Lua errors with `/console scriptErrors 1` and open **Membri** on an authorized character.

1. Type a fragment of a first name or surname in **Cerca nome** and check that the results and page count update. Try a term that yields zero results. Clear the text and cycle **Tutti gli stati**, **Solo online**, and **Solo offline**. Compare one offline member's relative age with the native guild roster when it shows an age.
2. Click a member and compare class, race, level, guild rank and presence with available native data. **Torna ai membri** restores the search and filter. On an available ordinary alt, verify that roster-only rows stay hidden.
3. Open the current character's row and compare the profession names and skill ranks with the native professions pane. Opening that pane can load skills. If a skill rises during normal gameplay, check that the new rank appears after the skill event. Buying or unlearning a profession is unnecessary for this check.
4. Click **Equipaggiamento**, compare both pages with the native character pane, and verify an empty slot if available. Out of combat, temporarily swap an item or unequip it and verify the refreshed slot. Restore the original item.
5. Run `/reload` and reopen the current character's profile. Compare the restored values. If a second authorized alt is available on this installation, verify its own profile and switch back to the first character to check isolation.

Record the outcome per step and any Lua error. This checklist uses one client. Profile transmission and live peer exchanges have their own checks.

## Single-client checks for 0.2.0-alpha.4

Update the addon on the installation used to run alpha.3 and verify `0.2.0-alpha.4` with `/vm diagnosi`.

1. In **Membri**, check the **Nome** heading and the full character names in the rows. Click **Nome**, **Grado in gilda**, and **Stato** twice each to verify ascending and descending order. Rank uses guild hierarchy. Presence groups the rows by status. Unavailable ranks and statuses appear at the end. Try sorting with a search or status filter active.
2. Open a previously scanned character's profile from another authorized character on the same installation. Expect **Professioni salvate su questo PC**, **Equipaggiamento salvato su questo PC** and each section's original **Ultima rilevazione**. Gear and profession values should match the previous character's last reading.
3. Optionally swap a gear piece on one character, verify it in Viperium and log out normally. Open that character's profile from the other character and compare the updated slot. Restore the original gear when done. Repeat in the other direction if both characters are available.

## Single-client checks for 0.2.0-alpha.5

Check the version in `/vm diagnosi`. In **Membri**, compare **Livello** and **Classe** with the native roster for an online and an offline member. Verify that **Grado** shows their native guild ranks. Click **Livello** twice to check numeric ordering in both directions and **Classe** twice to check name ordering. Resize the window to its minimum width and check that the headings remain accessible.

## Single-client checks for 0.2.0-alpha.6

Check `/vm diagnosi` for `0.2.0-alpha.6` and turn on Lua errors with `/console scriptErrors 1`.

1. Open **Membri** and select a class and a native rank from the two menus. Type a level range under **Livello da/a** and combine it with a name or presence filter. Verify the rows satisfy every selection. Try an inverted range, then clear the numbers and select **Tutte le classi** and **Tutti i gradi** to restore the full list.
2. Open your row and select **Talenti**. Compare the displayed talents and ranks with the active configuration in WoW. Use **Avanti** for additional pages if present. Record whether the view shows `Non rilevato`, an empty confirmed list, or IDs in place of names.
3. If you change talents during normal play, compare the panel before and after applying the change. The pending edit should leave the last snapshot visible. Optionally switch to the other specialization group if it is unlocked and verify the configuration number and talents update.
4. Log out normally and switch to another authorized character on the same installation. Open the first character's **Talenti** and compare the saved snapshot and original observation date.

## Combined single-client checks for 0.2.0-alpha.7

Install only `0.2.0-alpha.7` and run the [alpha.6 checklist](#single-client-checks-for-020-alpha6) on that version. Use two authorized characters on one installation for the character-switch steps. Confirm `0.2.0-alpha.7` with `/vm diagnosi`.

1. Open **Membri** and choose **Tutte le professioni** to see the available profession filters. Pick a saved profession and combine it with a name or class filter. Clear the selections after checking the rows.
2. In one character's Viperium profile, open **Ricette**. Open a profession on that character in WoW and wait for its recipes to load. Compare several learned recipes, including one near the end of the list if it spans pages. Open another owned profession with learned recipes and verify that entries from the first are still present. After a normal logout, view the saved list from the other character if available.
3. On your first character's overview, use **Personaggio indipendente** to select **Personaggio principale**. On the second, select **Secondario di <name>**. Reopen both profiles and check the displayed relationship. On the linked secondary, choose **Personaggio principale** to reverse the relationship. Check that the previous main now appears as secondary and both profiles retain their own data. Restore the main through the same menu if desired.

## Consolidated checks for 0.2

Use `0.2.0-alpha.9` throughout. Run the [alpha.6](#single-client-checks-for-020-alpha6) and [alpha.7](#combined-single-client-checks-for-020-alpha7) scenarios with this version. For recipe and combat checks, compare a learned recipe's output with WoW, look up the recipe by name or output item ID, change your combat role and filter the roster by it. The profile's **Talenti** section also shows available weapon skill ranks. Open personal bags and the character bank during normal play and use `/played` once. The addon stores these results privately in SavedVariables, with no statistics screen. Capture only errors and observations about behavior.

Use the [read-only armor and recipe probes](FOREVER-RESEARCH.md#milestone-02-profiles) in the same session when checking those APIs. The armor probe assesses a possible API for later use. The recipe probe compares the candidate list across loading and filters.

### Live profile exchange gate

1. Log into an authorized character on each of two Forever clients running alpha.9. On one client, open the other character's member profile. The received equipment, talents, professions and sampled recipes should appear with separately labeled observation and receipt times. Longer catalogs can arrive in multiple pages.
2. On the source installation, record the source character's gear and observation date, then log that character out normally. Log into a second authorized character on that installation. On the receiving installation, open that active character's profile first, then select the previous character. A new receipt must preserve the original observation date. For a clean gate, use a recipient that has yet to read the original profile directly or record the new receipt time when requesting it again.
3. Switch to an unguilded character and verify the member directory is hidden. Return to the authorized character and confirm the previously received profile remains readable. Record any missing section and the result of `/vm diagnosi` with character and guild identifiers redacted.

## Client verification checklist for the next phase

Use two consenting Forever players from the same test guild for transport and a native guild leader for policy. Use separate QA characters for guild departure and rank changes.

| Step | Expected observation |
|---|---|
| Client identification | `/run local v,b,d,i=GetBuildInfo();print(v,b,i,WOW_PROJECT_ID)` matches the recorded version, build, Interface and project. Capture any difference before proceeding. |
| Load and UI | Turn on Lua errors with `/console scriptErrors 1`. Log in with Viperium enabled. Use `/viperium` and the minimap shortcut. The shell opens in Italian without a Lua error. Resize it, reload with `/reload`, and check the bounds. Enable World of Tools for the coexistence check. |
| Access gate | The private alpha verifies membership on login. On the intended guild, each client reports authorization, roster confirmation and a registered prefix. |
| Two-way discovery | On both ordinary clients use `/viperium sincronizza` and wait about a minute. Each shows a recent confirmed peer and sends nothing to visible chat. Use a third consenting client if available for concurrent login. Use `/viperium diagnosi` on each client for counts. |
| Policy | Verify automatic role assignment in Overview. On Muzio, set a manual mapping with `/viperium rango <2–6> <native order>` and widen a capability with `/viperium permesso eventi 6`. Check that the guild leader's and an ordinary member's attempts leave the policy unchanged and that they do not see the Administration page. Set `/viperium minimo <version>` and lower it again; check the revision on another client. Log in to a fresh authorized client after an edit and check recovery while Muzio is online. |
| Isolation and reload | Reload same-guild QA characters and confirm settings and policy survive. Log into an unrelated QA alt and confirm it cannot read or send shared data. Use a disposable QA guild/character to exercise departure and reload. Verify that other authorized characters on the account retain access. |
| Restricted states | Try in a restricted activity only after baseline tests. Verify that limited APIs pause affected operations and that technical popups wait until combat ends. |

Record expected and actual results for the tested build and addon version. Share the diagnostic lines and any Lua error with character, realm and guild identifiers redacted. Keep settings files, raw roster output and SavedVariables local.

## Combined client checks for 0.3.0-alpha.2

Use a configured 0.3.0-alpha.2 review ZIP on all test installations and confirm the version with `/vm diagnosi`. Open the addon with `/vm`. Reuse the [0.2 consolidated scenarios](#consolidated-checks-for-020) on this build, including the [direct and alt exchange](#live-profile-exchange-gate) once a second installation is available.

### One client

1. Open a character's native professions, wait for the recipe list, and use **Artigianato → Catalogo ricette** to search by name, profession, recipe ID or output ID. Compare the observation date, output quantity and any ingredients and requirements shown for a learned recipe. Open **Profili artigiano**, register that profession, reload and check that its registration persists. In **Membri**, try **Solo artigiani** in the profession filter. Remove the registration and verify the recipe stays visible in the catalog.
2. Open **Nuovo ordine** with a transferable output. Try leaving both recipe and profession blank. Use quantity 2, a short reason and a test material row in `itemID:needed:promised` format such as `2589:4:2`. Save, reopen, and check the duration, delivery preference and material totals. Extend and cancel a disposable public order from **Azioni**. Reload and verify cancellation survives.
3. An unguilded character should have no Crafting tab and no access to earlier records. Return to the authorized one and check that its draft test history is still present.

### Combined two-client session

1. Both clients open **Artigianato** and finish reading the same relevant profile before testing claims. Client A creates a public order. Client B registers for the matching profession, selects the order, and chooses **Proponiti**. B should see **Provvisorio** until A opens the order and chooses **Assegna al candidato**. Where a third client is available, try a competing claim and verify only one assignment is confirmed.
2. Using the same order, B chooses **Metti in attesa materiali**, then records a partial receipt with the quantity and material row number. Test **Rinuncia** before any delivery. A should see the material holder and the outstanding quantity. Record its return only when agreed, then reclaim and confirm the next assignment.
3. Repeat with a personal order using B's member profile or catalog recipe. Check that a third party cannot list the order, even with an officer rank. Log out A, submit a claim from B, and re-enter A. A should receive the still-current claim and be able to confirm it. The prefix advertises only a general presence query to the guild. The personal content and any delivery confirmations use verified whispers.
4. Trade a small amount once, then stage and cancel another trade. If the client exposes the completion signal, open **Azioni** and confirm the observation marked **scambio** in the chosen order. Open **Registro consegne** as A and check its source and quantity. If two orders match, confirm the observation in one and check that the other can no longer use it. The cancelled attempt should leave all totals unchanged. Manual confirmation remains available.
5. For mail, B may copy **Riferimento posta** and paste it into the native subject field. Use test items and verify a send, pickup or return. Confirm the associated action in **Azioni**. Verify that recording only a send shows **Spedito**, and then confirm pickup separately as A. The native hints depend on build-specific event order, partner and attachment data. When a hint is unavailable or ambiguous, use manual reconciliation. Check that the order and material state survive a reload.

Report the client build, addon version, observed state and any Lua error. Redact character names, mail subjects and identifiers from screenshots. Keep CurseForge and release publication separate from this private workflow.

## Consolidated Forever client session

Use 0.5.0-alpha.1 to group the outstanding checks at the owner's request. Verify the same candidate and game build with `/vm diagnosi` on all test installations. The earlier checklists describe the expected results and can be run on that candidate.

1. On one PC, reuse the outstanding [0.2 profile checks](#consolidated-checks-for-020) and the [0.3 order checks](#combined-client-checks-for-030-alpha2) that need a single character. On the **Migliorie** tab, compare a positively usable item, a higher-level restricted item, two rings or trinkets and a pair of one-handed weapons against a two-handed item. Check the replaced slots, signed stat changes and model label. Swap equipment or change the active role or talent setup with the panel open, then compare the new result. Record any effect or restriction shown differently by WoW.
2. During the paired session, recover the remaining [policy and discovery checks](#client-verification-checklist-for-the-next-phase), the [direct and alt profile exchanges](#live-profile-exchange-gate), and the [order and delivery cases](#combined-client-checks-for-030-alpha2). Reopen the maker's native profession so the current candidate can observe recipe requirements. In **Migliorie → Dagli artigiani**, select a known improvement and open the personal order draft. Confirm its recipient and output before saving.
3. With known profiles and no matching active assignment, craft a small amount of transferable equipment in your profession. Open **Migliorie → Oggetti creati** and compare the potential members against the expected slot. Verify that the weakest observed gear appears first and that a known ineligible member is omitted. Confirm that a repeat craft groups locally and that an existing order suppresses the post-crafting opportunity.
4. In **Migliorie**, compare a regular bag, a specialty bag and a reagent bag, then check the proposed slot, capacity and occupied spaces against WoW. Compare two concrete gear variants with and without a permanent modification. In **Effetti e rinforzi**, verify the observed text, any readable native stat difference, the active temporary weapon enhancement and a set piece count. Open the same comparison from a member's profile and confirm it uses that member's observed gear.
5. Follow the [recipe exchange checks](#recipe-exchange-checks-for-050-alpha1) in the same session. Record each result with character names and identifiers redacted.

The upgrade comparison is an estimate. Validate weapon tooltip values, native usability and talent behavior in the selected client before calibration. The bag adapter compares equipped capacities. A concrete enchant stat difference is displayed when the native data supports it. Temporary enhancements, set piece counts and unsupported effect values are informational. Availability of hypothetical reforging or rank-changing actions on Camelot remains unverified.


### Recipe exchange checks for 0.5.0-alpha.1

1. On one character with a profession, open **Scambio ricette → Nelle borse**. Acquire a transferable physical recipe and a separate crafted product. The recipe should appear after the bag update with a recent badge and in the notification center. A crafted product should stay out of the list. Open the recipe and compare the skill threshold, minimum level or specialization wording with its native tooltip.
2. On a character without a prior bank scan, use **Cerca per link o ID** for an unlearned recipe in one of that character's professions. **Pubblica richiesta** should require a bank check. Open the personal bank and wait for the date to appear in the panel. Try publishing while an equivalent copy is in the bank or bags, then test with an unowned recipe whose requirement is above the current skill. An equivalent item or already learned spell should block a duplicate. A low skill should permit a request. Check the duration selector and cancel one test request.
3. Publish two requests, then obtain a physical copy for one and learn the other at a trainer or from a recipe. The own rows should show **Acquisita** and **Appresa** when the client supplies the respective evidence. If you acquire and learn the same item, the first observed closure can remain in the record. Reload the UI and confirm the closed rows stay closed. For a cached bank observation at least a day old, check that the panel shows its date and asks you to reopen the bank if items moved.
4. On a second client running the same alpha, open **Scambio ricette → Richieste** and look for the active request from the first client. On the donor, open the matching item in **Nelle borse**. The requesting player should lead the suggestions when compatible. For available known examples, compare fresh artisan and ordinary members, and check that a learned or fulfilled request removes the member from the suggestions.
5. With **Avvisa chi cerca** off, acquiring a recipe should notify only the donor. Choose **Offri per 7 giorni** to make one transferable copy available and check the match notification on the requester. Check that an unrelated item remains absent. Use another matching recipe with **Avvisa chi cerca** enabled and verify that the requester gets a private hint without a guild availability row. Reload a client and revisit both panels to check author recovery. Remove the offered copy from the donor's bags or cancel it and confirm that it disappears from the other client's availability list.

If metadata remains unreadable after the item loads, record the recipe's item ID and the requirement text shown by the native tooltip. Report whether the recipe was recognized, whether a bank date appeared, and whether the expected row or notification arrived. Keep the consolidated gate pending until the actual results are recorded.


### Calendar checks for 0.6.0-alpha.3

1. Install 0.6.0-alpha.3 on both PCs and confirm the version with `/vm diagnosi`. On an Armigero or another permitted organizer, open **Calendario**. Check **Mese**, **Settimana**, **Lista** and **Oggi**. Create an ordinary event with a description and meeting location. Enter the UTC date and time in `GG/MM/AAAA hh:mm`. Enter a different signup deadline, a level range, two places and a one-healer quota. Set two weekly occurrences. Verify that both entries show the same UTC time, seven days apart, and that editing one leaves the other unchanged.
2. On a Novizio, check that **Nuovo evento** is unavailable and that all four signup statuses are offered for an event whose level rules the character meets. For a waitlist test, have two eligible characters choose the same role with a quota of one. One of them can be the organizer. Both clients should show one confirmed healer and one waiting. Promote the waiting member from **Iscritti**, then withdraw that member to check the other response returns to a confirmed seat. Try signing up after the deadline and verify that withdrawal remains available until the event ends.
3. With a Capitano or authorized co-organizer, edit an existing event and cancel it using **Annulla evento**. A different Armigero who lacks the appointment should have no edit controls on that event. Watch the cancellation on the participant, then reload both clients. A new or stale client can request recovery when the owner or editor is online. Check the known restrictions using a custom title explicitly naming a raid or tournament. Dedicated raid and competition buttons should be absent.
4. Set the event about 20 minutes in the future. Have one member enroll and leave another unregistered. Check that the closest applicable reminder appears only for the enrolled character, then wait for the 15-minute reminder. Verify that a reload keeps the notification from repeating and that the **Promemoria** control can switch to center only or off. Run the corresponding 24-hour window with a future date or note it as pending.
5. With a confirmed roster member online and both players outside combat, deliberately click **Invita** from **Iscritti**. Report whether Forever opened or delivered the native invitation. Check that signup and promotion alone send no invitation. If the native call is unavailable, use the native guild roster and note the result. Confirm that an invitation or signup does not imply verified attendance.

6. Open an edit form on one PC. Save a change to the same occurrence with another permitted character and allow that change to arrive. Submitting from the original form should show the conflict message and preserve the newer edit.

7. Create two events with the same title and start times within a few minutes. Enroll in both and check for two reminder entries in **Notifiche**. On the second client choose **Riserva**, then move that member to **In attesa** from the organizer's lineup. Verify the member can be promoted or restored to reserve with **Ordine automatico**.

Report versions, game build, the visible UTC time and actual outcomes for each checked case. Redact private character names. Reuse the [consolidated Forever session](#consolidated-forever-client-session) for outstanding checks from earlier versions.

On `0.8.0-alpha.3` and later, enter and compare dates and times as shown by the forms. Existing saved dates keep their scheduled instant. Create two weekly occurrences across a clock change to verify the same local hour. Leave an authorized page and edit form open through routine roster updates. Verify the current page and draft stay usable, then confirm a real rank change takes effect. Compare central traffic and feature backlog separately in **Diagnostica**.

### Debug export and deployment mode

The current deployment defaults to `debug`. Build one configured archive from this checkout with `VIPERIUM_GUILD_HASH=<digest> python3 scripts/package.py`, and select production with `--mode production`. In GitHub Actions, run the **Viperium package** workflow on `main` and choose the mode, version and minimum version. It uploads one installable archive and its installer as `Viperium-review-configured`, which the GitHub updater downloads. Reinstalling the configured archive applies a mode change, even at the same version.

In a debug build, run `/vm log` and press Ctrl+C in the export window. Paste into a text file or directly into the report. `/viperiumlog` is also available when startup reaches the logger but fails before the main command is registered. Run `/vm log prova` to add one synthetic error and verify the export. It should show the addon version, a startup entry and an `ERROR` row. Run `/reload` once and check that the synthetic entry is still available under `/vm log`.

The logger retains up to 160 rows and prioritizes errors over routine events. It stores selected source locations, error categories and the addon version that recorded each entry. The native handler still receives the original error, which may contain details omitted from the export. WoW saves the debug records with the addon's SavedVariables during a normal logout or reload. Copy the live export before replacing a debug build. The stored debug table can share a file with private game data. Share the exported text only. A hard client crash or an error before the logger loads can leave recent entries unavailable.


### Live checks on 0.8.0-alpha.5

1. Install the same configured debug ZIP on each participating client. Open `/vm diagnosi` and click **Avvia collaudo**. The report opens immediately and 20 isolated cases run one at a time as the Viperium ticker runs. Close the report to continue playing. The same button becomes **Esporta collaudo** and shows completed cases when reopened. Start a fresh 45-minute capture with `/vm collaudo nuovo`.
2. On one client, leave an authorized view and an unfinished form open through ordinary roster refreshes. Open a profession and the bank, change equipment, create a calendar listing and register for it. If fishing is available, open a fishing loot window and take one item. The report separates readable client state, observed native events, and updates applied by Viperium. A normal reload preserves the local report.
3. For the three-client test, start capture on exactly three authorized characters in the same guild. Wait in **Diagnostica** for roles A, B and C to appear. The clients discover one another over guild addon chat and confirm private request/response exchanges before selecting roles. Two clients can complete the private exchanges while waiting for the third.
4. Only when A shows **Client A: puoi disconnettere il personaggio**, return A to the character-selection screen. Leave B and C in game. When C observes A offline in the roster, it requests the synthetic record from B, validates the fragments and acknowledges receipt. C shows **recupero riuscito** and B shows **conferma di recupero ricevuta**. Then A may return and export the original report. Run a fresh capture on all three clients for another attempt. The exercise uses a reserved debug prefix, follows the normal send budget and keeps its records out of guild storage.
5. For separate verification of real operations, publish a test order normally. Have the other character place a claim and check issuer reconciliation. Then use **Prepara spedizione**, attach the intended item and send from the native UI. Let the recipient take it or exercise both a completed and a cancelled manual trade. For event, group, recipe and competition changes, the receiving client's report records successfully applied updates. The synthetic relay test does not enable third-peer recovery of real orders or events.
6. Click **Esporta collaudo**, press Ctrl+C and save the selected report as a text file. Share one report per participant. Share only the exported reports because the raw SavedVariables file can contain private game data.

When exposed by Forever, `debugprofilestop` samples the Viperium ticker and includes timing for the local test cases while they run. The report does not measure entire client frame time. Native event markers establish observations. User actions are required to reproduce changes in gameplay. The report retains bounded counters and a recent timeline.

### Groups and assistance checks for 0.7.0-alpha.2

1. Confirm `0.7.0-alpha.2` and debug mode with `/vm diagnosi`. On a Novizio, open **Gruppi e aiuto** and publish a group listing with level limits, one specified role and a short expiry. Check that it appears in **Gruppi** and **Tutti**. Add a quest ID or link from the native log and look for the matching suggestion with an eligible character. Edit the description and compare the updated entry on both clients.
2. On a second client, apply with the requested role and check that **In attesa** changes to **Accettata** when the owner chooses **Accetta**. Repeat with automatic approval and insufficient space, then free a slot. Check the observed party count and compare free places after accepting and again after the member joins. Select **Invita** deliberately to verify the native prompt. Verify that a signup or approval alone sends no native invite.
3. Post an **Assistenza** request lasting at least 12 hours, then log out the requester after the second client sees it. Apply from the second client while the requester is offline, relog the requester and check the recovered application. Select the current zone on a second help listing and verify the local suggestion while in the same map.
4. Post a help request for an active quest. Turn it in natively and check completion on both clients. Try a previously completed quest and a general help request to exercise manual completion. Verify that a Capitano can cancel another public listing and a Novizio can cancel their own.
5. Leave an edit form open while a native party member joins or leaves. A count-only update should allow saving. Edit the actual description in a different form and confirm that submitting the old content now shows a conflict. Change a listing from healer to damage after an application. The application should stay visible with **Requisiti cambiati** until the required role is restored. Once a confirmed applicant joins, clicking **Invita** again should show that they are already in the party.
6. Follow the [calendar checks](#calendar-checks-for-060-alpha3) and the [consolidated earlier checks](#consolidated-forever-client-session) in the same installation. Use `/vm log` to copy the local debug report if a client error occurs.

Record the actual observation, game build and addon version. Native invitation, quest turn-in timing and group occupancy behavior remain live validation targets.


### Competition checks for 0.8.0-alpha.2

1. Confirm `0.8.0-alpha.2` and debug mode with `/vm diagnosi`. Create a competition as Signore or Vicario. Check the matching entry in **Calendario**, click it, and use **Duplica** to seed a new draft. A Novizio can enroll and should see no creation action. Verify one level restriction, a team choice before start, and the displayed map, UTC time and rule weights.
2. Choose **Pesca** or **Raccolta**, add a rule like `<itemID>:<points>` and enter a confirmed manual result within the event interval and selected zone. Move, buy, mail or trade a matching item and verify that it contributes zero automatic points. Try the wrong zone and a time outside the interval in the score form. Use **Correggi punteggio** to enter a signed adjustment with a reason and read the result in **Registro**.
3. For **Caccia** use a creature ID confirmed in the Forever client and test one positively player-credited kill, one kill by another member and movement outside the competition zone. Disconnect the organizer after enrollment, make a counted action on the other client, reconnect the organizer and check that it reaches the register once.
4. For **Duelli** enter `1:10` as the victory rule. Confirm the winner and opponent from the native duel, then enter one victory. Reversing the same pair must be rejected as a duplicate. Use a real duel for checking the hint, and verify the score changes only after confirmation.
5. Run two teams with the same top score. After the end choose a shared win or explicitly name the winning team with a reason. Verify the provisional and final states on both clients. Keep a second competition hidden and verify that its score and correction texts remain visible only to the organizer. No prize transfer occurs through Viperium.
6. Open **Storico gare** after finalizing. The archive should show participation and winners according to the original visibility. Repeat with a second authorized character on the organizer's installation. Check that this character sees public results and the organizer alone can see hidden results. If a score is still pending when sealed, wait for the organizer to reconnect and verify the status changes to confirmed or excluded according to the final register.
7. Reuse the [0.7 groups and assistance checks](#groups-and-assistance-checks-for-070-alpha2) and follow their calendar and earlier links in the same session. Export the debug log from `/vm log` if any step fails.

On `0.8.0-alpha.3`, verify that six actual scoring rules survive publish, duplication and receipt by another installation. Wait 30 seconds after a competition ends before finalizing. For archived public results, open **Storico gare** on a fresh installation while the organizer is online, then use **Cerca nello storico di gilda** to request a further page if needed. Check that hidden results stay with the organizer.
