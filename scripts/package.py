#!/usr/bin/env python3
"""Build deterministic archives from the declared addon runtime.

Viperium-X.Y.Z.zip has everything in the folder Viperium: the only layout that
the desktop app accepts up to 0.2.9. Viperium-X.Y.Z-split.zip has the folders
Viperium and ViperiumDB, as in this repository."""
from pathlib import Path
import argparse
import base64
import json
import os
import re
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1] / "Viperium"
TOC = "Viperium.toc"
DATA = "ViperiumDB"
CONTENTS = "Contents.lua"
APP = "App.lua"
# The guides for the desktop app, from its own copy. No TOC names the file, so the
# game does not load it.
GUIDES = "AppGuides.lua"
APP_GUIDES = Path(__file__).resolve().parents[1] / "desktop/ui/guides.json"
LUA_FILE = re.compile(r"[A-Za-z][A-Za-z0-9_]*\.lua")
# The line with which every file takes the table of its addon.
TABLE_LINE = re.compile(rb"(?m)^local \w+, addon = \.\.\.$")
TEXTURE_PATH = re.compile(r"Interface\\AddOns\\Viperium\\([A-Za-z][A-Za-z0-9_]*\.(?:tga|blp))")
# Every member downloads the package at each version: 18 MB instead of 36. Every
# version of the desktop app and the PowerShell installer read it.
COMPRESSION = zipfile.ZIP_DEFLATED
ADMINISTRATOR = re.compile(r"[^\W\d_]{2,24} [^\W\d_]{2,24}")
ADMINISTRATOR_MARKER = 'addon.administratorName = "Muzio Visconti"'
VERSION = re.compile(r"([1-9][0-9]{0,3})\.(0|[1-9][0-9]{0,3})\.(0|[1-9][0-9]{0,3})")


def version_parts(text: str) -> tuple[int, int, int]:
    match = VERSION.fullmatch(text)
    if not match:
        raise ValueError(f"Expected a numeric major.minor.patch version, got {text!r}")
    major, minor, patch = map(int, match.groups())
    return major, minor, patch


def check_floor(version: str, minimum: str) -> None:
    current, floor = version_parts(version), version_parts(minimum)
    if floor[0] != current[0] or floor > current:
        raise ValueError("Minimum version must be in the same major and no newer than the build")


def check_administrator(name: str) -> str:
    """Validate an administrator character name in the "First Surname" form."""
    if not ADMINISTRATOR.fullmatch(name) or not all(part[0].isupper() for part in name.split(" ")):
        raise ValueError("Expected the administrator as 'First Surname' with capitalized letters only")
    return name


def data_manifest(folder: Path, version: str) -> list[str]:
    """The files of ViperiumDB, in load order, with its TOC first."""
    toc = folder / f"{DATA}.toc"
    if not toc.is_file() or toc.is_symlink():
        raise ValueError(f"Invalid manifest: {toc}")
    text = toc.read_text(encoding="utf-8")
    if f"## Version: {version}" not in text.splitlines():
        raise ValueError(f"{DATA} and Viperium have different versions")
    entries = [toc.name]
    for line in text.splitlines():
        line = line.strip()
        texture = re.fullmatch(r"## IconTexture: Interface\\AddOns\\ViperiumDB\\([A-Za-z][A-Za-z0-9_]*\.tga)", line)
        name = texture[1] if texture else line
        if not line or line.startswith("#") and not texture:
            continue
        path = folder / name
        if not texture and not LUA_FILE.fullmatch(name) or name in entries:
            raise ValueError(f"Invalid or duplicate manifest entry: {line!r}")
        if not path.is_file() or path.is_symlink():
            raise ValueError(f"Invalid runtime file: {path}")
        entries.append(name)
    contents = (folder / CONTENTS).read_text(encoding="utf-8")
    if contents.splitlines().count(f'addon.databaseVersion = "{version}"') != 1 or APP not in entries:
        raise ValueError(f"The version or the files of {DATA} are inconsistent")
    return entries


def app_guides() -> bytes:
    """As desktop/core/src/guides.rs reads them: one line, a comment for the game."""
    text = APP_GUIDES.read_text(encoding="utf-8").strip()
    guides = json.loads(text)
    if not isinstance(guides, dict) or len(text.splitlines()) != 1:
        raise ValueError(f"Invalid guides: {APP_GUIDES}")
    if pictures := guides.get("pictures"):
        # An app that is older than a picture has no file for it: they travel inside.
        folder = APP_GUIDES.parent / "img/pictures"
        pictures["files"] = [base64.b64encode((folder / name).read_bytes()).decode("ascii") for name in pictures["files"]]
        text = json.dumps(guides, ensure_ascii=False, separators=(",", ":"))
    return f"-- The guides for the desktop app; the game does not load this file.\n--{text}\n".encode("utf-8")


def counted(files: dict[str, bytes]) -> dict[str, bytes]:
    """The files of one addon, where the first one that runs says how many others
    there are and each of them takes itself off: Main.lua starts nothing while one
    is left (addon.complete, in Base.lua). The desktop app rewrites App.lua."""
    names = [name for name in files if name.endswith(".lua") and name != APP]
    result = dict(files)
    for name in names:
        left = f"(addon.files or 0) + {len(names) - 1}" if name == names[0] else "addon.files - 1"
        result[name], found = TABLE_LINE.subn(rb"\g<0>; addon.files = " + left.encode("ascii"), files[name])
        if found != 1:
            raise ValueError(f"{name} does not take the table of the addon on one line of its own")
    return result


def write_archive(destination: Path, files: list[tuple[str, bytes]]) -> None:
    temporary = None
    try:
        with tempfile.NamedTemporaryFile(dir=destination.parent, suffix=".zip", delete=False) as stream:
            temporary = Path(stream.name)
            with zipfile.ZipFile(stream, "w") as archive:
                for name, content in files:
                    entry = zipfile.ZipInfo(name, date_time=(1980, 1, 1, 0, 0, 0))
                    entry.external_attr = 0o100644 << 16
                    archive.writestr(entry, content, COMPRESSION)
        temporary.replace(destination)
    finally:
        if temporary is not None:
            temporary.unlink(missing_ok=True)


def manifest(runtime: Path) -> tuple[str, list[str]]:
    toc = runtime / TOC
    if not toc.is_file() or toc.is_symlink():
        raise ValueError(f"Invalid manifest: {toc}")
    entries = [TOC]
    seen = {TOC.casefold()}
    version = None
    minimum = None
    project = False
    for line in toc.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if line.startswith("## Version:"):
            version = line.split(":", 1)[1].strip()
        elif line.startswith("## X-Viperium-Minimum-Version:"):
            minimum = line.split(":", 1)[1].strip()
        elif line == "## X-Viperium-Project: Viperium":
            project = True
        elif line.startswith(("## IconTexture:", "## X-Viperium-Texture:")):
            texture = TEXTURE_PATH.fullmatch(line.split(":", 1)[1].strip())
            if not texture:
                raise ValueError(f"Invalid manifest texture: {line!r}")
            name = texture[1]
            path = runtime / name
            if name.casefold() in seen or not path.is_file() or path.is_symlink():
                raise ValueError(f"Invalid or duplicate manifest texture: {path}")
            entries.append(name)
            seen.add(name.casefold())
        elif line and not line.startswith("#"):
            if not LUA_FILE.fullmatch(line) or line.casefold() in seen:
                raise ValueError(f"Invalid or duplicate manifest entry: {line!r}")
            path = runtime / line
            if not path.is_file() or path.is_symlink():
                raise ValueError(f"Invalid runtime file: {path}")
            entries.append(line)
            seen.add(line.casefold())
    # The client loads Bindings.xml from the addon folder without a TOC entry.
    bindings = runtime / "Bindings.xml"
    if bindings.exists():
        if not bindings.is_file() or bindings.is_symlink():
            raise ValueError(f"Invalid runtime file: {bindings}")
        entries.append("Bindings.xml")
    if not project or not version or not minimum:
        raise ValueError("Missing project metadata or invalid version")
    check_floor(version, minimum)
    base = (runtime / "Base.lua").read_text(encoding="utf-8")
    if (
        "Base.lua" not in entries or len(entries) < 3
        or base.splitlines().count(f'addon.version = "{version}"') != 1
        or base.splitlines().count(f'addon.minimumVersion = "{minimum}"') != 1
    ):
        raise ValueError("Version or load order is inconsistent")
    return version, entries


def package(
    runtime: Path, output: Path, guild_hash: str | None = None, mode: str = "debug",
    *, version: str | None = None, minimum_version: str | None = None,
    administrator: str | None = None,
) -> Path:
    source_version, files = manifest(runtime)
    version = source_version if version is None else version
    base = (runtime / "Base.lua").read_bytes()
    toc = (runtime / TOC).read_text(encoding="utf-8")
    source_floor = re.search(r"(?m)^## X-Viperium-Minimum-Version:[ \t]*([0-9.]+)[ \t]*$", toc)[1]
    if minimum_version is None:
        major = version_parts(version)[0]
        minimum_version = source_floor if major == version_parts(source_version)[0] else f"{major}.0.0"
    check_floor(version, minimum_version)
    floor, baseline = version_parts(minimum_version), version_parts(source_floor)
    if floor[0] == baseline[0] and floor < baseline:
        raise ValueError("A package cannot lower the source minimum version")
    toc = re.sub(r"(?m)^## Version:.*$", f"## Version: {version}", toc)
    toc = re.sub(
        r"(?m)^## X-Viperium-Minimum-Version:.*$",
        f"## X-Viperium-Minimum-Version: {minimum_version}", toc,
    )
    base = base.replace(
        f'addon.version = "{source_version}"'.encode("ascii"),
        f'addon.version = "{version}"'.encode("ascii"),
    ).replace(
        f'addon.minimumVersion = "{source_floor}"'.encode("ascii"),
        f'addon.minimumVersion = "{minimum_version}"'.encode("ascii"),
    )
    if mode not in {"debug", "production"}:
        raise ValueError("Expected debug or production mode")
    if base.count(b"addon.debugBuild = true") != 1:
        raise ValueError("Missing or ambiguous debug marker")
    overrides = {}
    if guild_hash:
        if not re.fullmatch(r"[0-9a-fA-F]{64}", guild_hash):
            raise ValueError("Expected a 64-character SHA-256 guild digest")
        marker = b"addon.configuredGuildHash = nil"
        if base.count(marker) != 1:
            raise ValueError("Missing or ambiguous guild digest placeholder")
        base = base.replace(marker, f'addon.configuredGuildHash = "{guild_hash.lower()}"'.encode("ascii"))
    if administrator:
        marker = ADMINISTRATOR_MARKER.encode("ascii")
        if base.count(marker) != 1:
            raise ValueError("Missing or ambiguous administrator placeholder")
        name = check_administrator(administrator)
        base = base.replace(marker, f'addon.administratorName = "{name}"'.encode("utf-8"))
    if mode == "production":
        base = base.replace(b"addon.debugBuild = true", b"addon.debugBuild = false")
        toc = toc.replace("## X-Viperium-Mode: debug", "## X-Viperium-Mode: production")
        toc = toc.replace(
            "## SavedVariables: ViperiumDB, ViperiumExport, ViperiumDebugLog, ViperiumTestReport",
            "## SavedVariables: ViperiumDB, ViperiumExport"
        )
        debug_files = (
            "DebugLog.lua", "DebugRole.lua", "LiveCheckNetwork.lua",
            "LiveSurfaceChecks.lua", "LiveChecks.lua", "LiveCheckShare.lua", "ForeverProbe.lua",
            "DiagnosticsReport.lua", "DiagnosticsDualSpec.lua", "DiagnosticsEquipment.lua",
            "DiagnosticsBattlegrounds.lua",
        )
        for name in debug_files:
            toc = toc.replace(f"\n{name}\n", "\n")
            files.remove(name)
    overrides[TOC] = toc.encode("utf-8")
    overrides["Base.lua"] = base
    output.mkdir(parents=True, exist_ok=True)
    destination = output / f"Viperium-{version}.zip"
    program = counted({name: overrides.get(name) or (runtime / name).read_bytes() for name in files})
    folder = runtime.parent / DATA
    data = {name: (folder / name).read_bytes() for name in data_manifest(folder, source_version)}
    data[f"{DATA}.toc"] = data[f"{DATA}.toc"].replace(
        f"## Version: {source_version}".encode("ascii"), f"## Version: {version}".encode("ascii"))
    data[CONTENTS] = data[CONTENTS].replace(
        f'"{source_version}"'.encode("ascii"), f'"{version}"'.encode("ascii"))
    data = counted(data)
    write_archive(
        output / f"Viperium-{version}-split.zip",
        [(f"Viperium/{name}", content) for name, content in program.items()]
        + [(f"{DATA}/{name}", content) for name, content in data.items()]
        + [(f"{DATA}/{GUIDES}", app_guides())],
    )
    # One folder: the same data files, loaded by Viperium itself. What the app
    # writes stays in the addon of its own that such an app knows.
    facts = [name for name in data if name.endswith(".lua") and name != APP]
    twice = {name.casefold() for name in facts} & {name.casefold() for name in program}
    if twice:
        raise ValueError(f"Files with the same name in Viperium and {DATA}: {sorted(twice)}")
    program[TOC] = program[TOC].replace(
        b"\nDatabase.lua\n", "\n".join(["", *facts, "Database.lua", ""]).encode("ascii"))
    write_archive(
        destination,
        [(f"Viperium/{name}", content) for name, content in program.items()]
        + [(f"Viperium/{name}", data[name]) for name in facts],
    )
    return destination


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=ROOT.parent / "dist")
    parser.add_argument("--mode", choices=("debug", "production"), default="debug")
    parser.add_argument("--version", help="Override the build's numeric version")
    parser.add_argument("--minimum-version", help="Oldest compatible version in the same major")
    parser.add_argument(
        "--unconfigured", action="store_true",
        help="Build without the guild digest for local development only; never distribute it",
    )
    args = parser.parse_args()
    guild_hash = os.getenv("VIPERIUM_GUILD_HASH")
    if not guild_hash and not args.unconfigured:
        parser.error("Set VIPERIUM_GUILD_HASH: distributed archives always embed the guild digest")
    try:
        administrator = os.getenv("VIPERIUM_ADMINISTRATOR") or None
        if administrator:
            check_administrator(administrator)
    except ValueError as error:
        parser.error(f"VIPERIUM_ADMINISTRATOR: {error}")
    print(package(
        ROOT, args.output, guild_hash, args.mode,
        version=args.version, minimum_version=args.minimum_version,
        administrator=administrator,
    ))
