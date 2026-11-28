# Viperium — development environment and release

## Initial setup (owner)
1. Create a private GitHub repository `Viperium`, default branch `main`. Initialize with README if needed, then replace with supplied README. Do not choose an arbitrary license: original-code project license is still undecided. Restrict repository access to collaborators. Enable 2FA on GitHub.
2. Clone locally using GitHub Desktop, Git CLI or VS Code. Extract the design package into repository root so AGENTS.md, PROMPT.md and SPECIFICATION.md are at root, not nested. Commit `docs: initialize Viperium project specification` and push. Do not add WoW installation files, real SavedVariables, secrets or downloaded reference addon source.
3. Connect GitHub to Codex and select only this repository. Create an environment for Viperium if using cloud Codex. Start with default Linux image/automatic setup, no environment secrets, no release credentials. Allow internet only for reference and dependency downloads (prefer domain allowlist for GitHub/raw.githubusercontent.com, package registries and official docs as needed; allow more only after review). Do not grant broad network access permanently. Setup scripts should install pinned tools, not publish. Start with empty/default setup if repo only contains docs; ask agent to create reproducible setup script and CI in 0.1. Cloud cannot run the Windows WoW client; manual tests locally.
4. For Windows local development: Git, VS Code (optional LuaLS extension), Codex local/IDE if preferred. Keep repo outside game folder (e.g. C:\Dev\Viperium). Use PowerShell. Install Lua/test tools after agent confirms compatible Lua runtime and pins versions. No need to install a backend or database. In Battle.net use Show in Explorer for the actual Forever client and locate Interface\AddOns. Do not assume folder name. `/run print(GetBuildInfo())` and `/console scriptErrors 1` in game. Agent should supply a deploy script with configurable AddOns path, safety checks and copy of only Viperium runtime; use reload or restart as needed.
5. Give Codex PROMPT.md and review milestone 0.1 output before continuing. For diagnostics gather build, relevant error messages and redacted test outputs, not real SavedVariables. Keep credentials in local protected store/GitHub Secrets only when needed.

## GitHub workflow
Main protected where supported; feature branches and reviewed PRs, required lint/test checks. Agent creates .gitignore (runtime data, local config, reference downloads, build artifacts), .editorconfig, formatter and static checks, test runner, reproducible package command. GitHub Actions install pinned dependencies, test, build ZIP and upload artifact for review; no auto-publish until approved. Git tags SemVer, changelog, rollback by previous artifact. Add contribution guide and license notices before external distribution. Do not publish private repository contents as addon archive.

## Release packaging
Archive root `Viperium/` with correctly named TOC and runtime modules, approved icon converted to client-supported format, localization, bundled licensed dependencies and notices. Exclude docs, AGENTS, tests, source references, CI, local config, SavedVariables and secrets. Ensure no explicit guild name in package or metadata. Confirm target Interface/build, install on clean client and run tests. Keep project name availability provisional until slug registered.

## CurseForge
Confirm WoW-specific support for an unlisted project with direct-link installation and updates before scheduling multi-client tests. CurseForge documents Experimental projects as hidden from site searches and excluded from app sync. The Alpha release type controls file selection, and a new project needs an approved Beta or Release to appear in the app. Run trial with a small approved build; validate install on a second client, update from A to B via app, persistence and rollback. If not supported, consider GitHub release/private distribution or another compliant updater; discuss with owner. Unlisted is not private. No guarantee of update or exclusive access. Do not publish until owner approval and Blizzard policy/license checks. If API supported, create restricted publishing token in GitHub Actions Secrets only and use manual approval/tag trigger. Never commit or echo credentials. Verify packaging and download hash locally. Document the user-facing update procedure.

## Internal 0.1 review build

Use `bash scripts/check.sh` and `python3 scripts/package.py` from the checkout root. The workflow produces a review ZIP, and the [development guide](docs/DEVELOPMENT.md) describes the Windows installer and the pending Forever client checks. The project license and public distribution gate remain open.

### Draft setup for CurseForge App updates

- Create a World of Warcraft addon project named **Viperium** and select **WoW Forever** and the tested game version when submitting its file. Check the name and slug in the author dashboard.
- Suggested summary: “Strumenti di collaborazione in italiano per una gilda di World of Warcraft: Forever.”
- Suggested description: “Versione di prova di Viperium per WoW Forever. Apri la finestra con `/vm` o `/viperium`. Questa versione include verifica di appartenenza alla gilda, diagnostica e rilevamento degli altri client Viperium.”
- Remove the private alpha's temporary character authority and retest native leader/deputy permissions before submitting a CurseForge file.
- Confirm the project license, icon, and distribution visibility with the owner. GitHub Actions injects the expected guild hash from a repository secret and the archive exposes it to anyone who downloads it. Confirm distribution intent before uploading.
- An approved Beta or Release file is required for a new project to appear in the app. Submit the first approved candidate as Beta. For subsequent Alpha files, select the Alpha release type for Viperium on each test machine. Confirm the change in version on both installations and verify that the local configuration survives.
- CurseForge App updates the addon runtime. WoW SavedVariables remain per installation unless transferred separately.

Sources: [Project creation](https://support.curseforge.com/support/solutions/articles/9000197241-creating-and-submitting-a-project) and [file types and app eligibility](https://support.curseforge.com/support/solutions/articles/9000197242-file-project-types-and-additional-fields).

### Unlisted app distribution check

The public documentation does not establish a WoW Forever path that combines an unlisted project, direct-link installation, and app-managed updates. Confirm that combination with CurseForge before creating a submission for this testing workflow. Retain the private GitHub artifact as the single-client test build.

Suggested support question: “Can a World of Warcraft: Forever addon be hidden from search and discovery while still allowing testers to install it from a direct link in the CurseForge App and receive subsequent Alpha updates? Which project setting and initial file type enable this?”

CurseForge documents an Under Review step when submitting a file, with publishing after moderation or on a scheduled date. Initial project approval does not provide a guarantee that later files skip review. [File submission and project types](https://support.curseforge.com/support/solutions/articles/9000197242-file-project-types-and-additional-fields).

Use the [GitHub updater](docs/DEVELOPMENT.md#update-directly-from-github) on the maintainer's PCs. Pause live multi-client checks while rotating testers are unavailable. When the sessions resume, group peer discovery, policy receipt and reload recovery in a single test candidate and give each invited tester its configured addon ZIP. Keep single-client and automated checks on the development cadence.
