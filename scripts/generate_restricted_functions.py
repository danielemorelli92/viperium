#!/usr/bin/env python3
"""Write the lists of what an addon may not freely call in WoW Forever.

    python3 scripts/generate_restricted_functions.py SOURCE API

SOURCE is a checkout of the `forever` branch of Gethe/wow-ui-source, the interface
that Blizzard ships with the client; API is Resources/GlobalAPI.lua of the `forever`
branch of Ketho/BlizzardInterfaceResources, the functions the client has. Run it
after each update of the game, then scripts/check_restricted_functions.py."""
import argparse
import json
from pathlib import Path
import re
import subprocess

ROOT = Path(__file__).resolve().parents[1]
CATALOGUES = ROOT / "catalogues"
DOCUMENTS = "Interface/AddOns/Blizzard_APIDocumentationGenerated"


def documented(folder: Path) -> tuple[dict[str, list[str]], dict[str, list[str]]]:
    """The functions Blizzard marks HasRestrictions, and the methods of a frame it
    marks IsProtectedFunction. Each with the system that documents it."""
    restricted, protected = {}, {}
    for path in sorted(folder.glob("*.lua")):
        text = path.read_text(encoding="utf-8")
        head = dict(re.findall(r'^\t(Name|Type|Namespace) = "([^"]*)"', text, re.M))
        methods = head.get("Type") == "ScriptObject"
        for block in re.findall(r"\n\t\t\{\n(.*?)\n\t\t\},", text, re.S):
            fields = dict(re.findall(r'^\t\t\t(Name|Namespace) = "([^"]*)"', block, re.M))
            space = fields.get("Namespace", head.get("Namespace", ""))
            name = f":{fields['Name']}" if methods else f"{space}.{fields['Name']}" if space else fields.get("Name")
            for flag, target in (("HasRestrictions", restricted), ("IsProtectedFunction", protected)):
                if re.search(rf"^\t\t\t{flag} = true", block, re.M):
                    target.setdefault(name, []).append(head["Name"])
    return restricted, protected


def interface_functions(folder: Path) -> list[str]:
    """Every function written in Lua by Blizzard that an addon can reach by name.
    Calling one runs the client's code as the addon's."""
    names = set()
    for path in folder.rglob("*.lua"):
        if "APIDocumentationGenerated" not in str(path):
            source = path.read_text(encoding="utf-8", errors="replace")
            names.update(re.findall(r"^function ([A-Za-z_]\w*(?:[.:]\w+)?)\s*\(", source, re.M))
    return sorted(name.replace(":", ".") for name in names if "Mixin" not in name)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("source", type=Path)
    parser.add_argument("api", type=Path)
    options = parser.parse_args()
    restricted, protected = documented(options.source / DOCUMENTS)
    client = set(re.findall(r'^\t"([^"]+)"', options.api.read_text(encoding="utf-8"), re.M))
    wiki = {
        name
        for line in (CATALOGUES / "restricted_functions_wiki.txt").read_text(encoding="utf-8").splitlines()
        if not line.startswith("#")
        for name in line.split()
    }
    revision, build = subprocess.run(
        ["git", "-C", options.source, "log", "-1", "--format=%H%n%s"], check=True, capture_output=True, text=True
    ).stdout.splitlines()[:2]
    if not restricted or not protected or len(client) < 1000:
        raise ValueError("The sources do not have the expected form")
    result = {
        "build": build,
        "source": f"https://github.com/Gethe/wow-ui-source/tree/{revision}/{DOCUMENTS}",
        # Blizzard's own flags for this build.
        "restricted": restricted,
        "protectedMethods": protected,
        # From the wiki, on Forever but without a flag there: retail may be stricter.
        "wikiOnly": sorted((wiki & client) - set(restricted)),
    }
    text = json.dumps(result, indent=1, ensure_ascii=False, sort_keys=False)
    # One function on each line.
    text = re.sub(r"\[\n\s+(\"[^\n]*\")\n\s+\]", r"[\1]", text)
    (CATALOGUES / "restricted_functions.json").write_text(text + "\n", encoding="utf-8")
    names = interface_functions(options.source / "Interface/AddOns")
    header = f"# {build}: functions of Blizzard's own interface, in Lua. See docs/ADDON-RULES.md.\n"
    (CATALOGUES / "interface_functions.txt").write_text(header + "\n".join(names) + "\n", encoding="utf-8")
    print(f"{len(restricted)} restricted, {len(protected)} protected methods, "
          f"{len(result['wikiOnly'])} from the wiki, {len(names)} of the interface")


if __name__ == "__main__":
    main()
