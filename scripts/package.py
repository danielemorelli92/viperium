#!/usr/bin/env python3
"""Build a deterministic review archive from the declared addon runtime."""
from pathlib import Path
import argparse
import os
import re
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1] / "Viperium"
TOC = "Viperium.toc"
LUA_FILE = re.compile(r"[A-Za-z][A-Za-z0-9_]*\.lua")
TEXTURE_PATH = re.compile(r"Interface\\AddOns\\Viperium\\([A-Za-z][A-Za-z0-9_]*\.tga)")


def manifest(runtime: Path) -> tuple[str, list[str]]:
    toc = runtime / TOC
    if not toc.is_file() or toc.is_symlink():
        raise ValueError(f"Invalid manifest: {toc}")
    entries = [TOC]
    seen = {TOC.casefold()}
    version = None
    project = False
    for line in toc.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if line.startswith("## Version:"):
            version = line.split(":", 1)[1].strip()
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
    if not project or not version or not re.fullmatch(r"\d+\.\d+\.\d+(?:-[A-Za-z0-9.]+)?", version):
        raise ValueError("Missing project metadata or invalid version")
    base = (runtime / "Base.lua").read_text(encoding="utf-8")
    if "Base.lua" not in entries or len(entries) < 3 or f'addon.version = "{version}"' not in base:
        raise ValueError("Version or load order is inconsistent")
    return version, entries


def package(runtime: Path, output: Path, guild_hash: str | None = None, mode: str = "debug") -> Path:
    version, files = manifest(runtime)
    if mode not in {"debug", "production"}:
        raise ValueError("Expected debug or production mode")
    base = (runtime / "Base.lua").read_bytes()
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
    if mode == "production":
        base = base.replace(b"addon.debugBuild = true", b"addon.debugBuild = false")
        toc = (runtime / TOC).read_text(encoding="utf-8")
        toc = toc.replace("## X-Viperium-Mode: debug", "## X-Viperium-Mode: production")
        toc = toc.replace(
            "## SavedVariables: ViperiumDB, ViperiumDebugLog, ViperiumTestReport", "## SavedVariables: ViperiumDB"
        )
        debug_files = (
            "DebugLog.lua", "DebugRole.lua", "LiveCheckNetwork.lua",
            "LiveSurfaceChecks.lua", "LiveChecks.lua",
        )
        for name in debug_files:
            toc = toc.replace(f"\n{name}\n", "\n")
            files.remove(name)
        overrides[TOC] = toc.encode("utf-8")
    overrides["Base.lua"] = base
    output.mkdir(parents=True, exist_ok=True)
    destination = output / f"Viperium-{version}.zip"
    temporary = None
    try:
        with tempfile.NamedTemporaryFile(dir=output, suffix=".zip", delete=False) as stream:
            temporary = Path(stream.name)
            with zipfile.ZipFile(stream, "w", zipfile.ZIP_STORED) as archive:
                for name in files:
                    entry = zipfile.ZipInfo(f"Viperium/{name}", date_time=(1980, 1, 1, 0, 0, 0))
                    entry.external_attr = 0o100644 << 16
                    content = overrides[name] if name in overrides else (runtime / name).read_bytes()
                    archive.writestr(entry, content)
        temporary.replace(destination)
    finally:
        if temporary is not None:
            temporary.unlink(missing_ok=True)
    return destination


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=ROOT.parent / "dist")
    parser.add_argument("--mode", choices=("debug", "production"), default="debug")
    args = parser.parse_args()
    print(package(ROOT, args.output, os.getenv("VIPERIUM_GUILD_HASH"), args.mode))
