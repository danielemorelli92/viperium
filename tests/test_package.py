import importlib.util
import json
from pathlib import Path
import re
import shutil
import tempfile
import unittest
from unittest import mock
import zipfile

PROJECT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location("viperium_package", PROJECT / "scripts" / "package.py")
PACKAGE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(PACKAGE)
# Compressing takes a second for each archive, so only the test about it does.
COMPRESSION, PACKAGE.COMPRESSION = PACKAGE.COMPRESSION, zipfile.ZIP_STORED


def copy_sources(runtime):
    shutil.copytree(PACKAGE.ROOT, runtime)
    shutil.copytree(PACKAGE.ROOT.parent / PACKAGE.DATA, runtime.parent / PACKAGE.DATA)


class PackagingTests(unittest.TestCase):
    def test_archive_uses_manifest_only_and_is_reproducible(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            runtime = root / "Viperium"
            copy_sources(runtime)
            (runtime / "Local.lua").write_text("Private fixture\n", encoding="utf-8")
            (runtime / "Draft.tga").write_bytes(b"Unlisted asset")
            zip_a = PACKAGE.package(runtime, root / "a")
            zip_b = PACKAGE.package(runtime, root / "b")
            self.assertEqual(zip_a.read_bytes(), zip_b.read_bytes())
            with zipfile.ZipFile(zip_a) as archive:
                self.assertIsNone(archive.testzip())
                _, entries = PACKAGE.manifest(runtime)
                data = PACKAGE.data_manifest(root / PACKAGE.DATA, PACKAGE.manifest(runtime)[0])
                facts = [name for name in data if name.endswith(".lua") and name != "App.lua"]
                self.assertEqual([f"Viperium/{name}" for name in entries + facts], archive.namelist())
                self.assertIn(b"## Interface: 16001, 16002\n", archive.read("Viperium/Viperium.toc"))
                self.assertEqual(archive.read("Viperium/Emblem.tga"), (runtime / "Emblem.tga").read_bytes())
                self.assertEqual(archive.read("Viperium/MinimapIcon.tga"), (runtime / "MinimapIcon.tga").read_bytes())
                for texture in ("InterfaceIcons.tga", "SectionIcons.tga", "Disc.tga"):
                    self.assertEqual(archive.read(f"Viperium/{texture}"), (runtime / texture).read_bytes())
                self.assertNotIn("Viperium/Local.lua", archive.namelist())
                self.assertNotIn("Viperium/Draft.tga", archive.namelist())

    def test_the_package_is_compressed(self):
        with tempfile.TemporaryDirectory() as directory, mock.patch.object(PACKAGE, "COMPRESSION", COMPRESSION):
            single = PACKAGE.package(PACKAGE.ROOT, Path(directory))
            for path in (single, single.with_name(f"{single.stem}-split.zip")):
                with self.subTest(archive=path.name), zipfile.ZipFile(path) as archive:
                    self.assertIsNone(archive.testzip())
                    self.assertEqual({entry.compress_type for entry in archive.infolist()}, {zipfile.ZIP_DEFLATED})
                    # The paintings are compressed on their own (scripts/blp.py): the rest shrinks.
                    code = [entry for entry in archive.infolist() if entry.filename.endswith(".lua")]
                    self.assertLess(sum(entry.compress_size for entry in code), sum(entry.file_size for entry in code) / 2)

    def test_the_installed_apps_accept_every_entry(self):
        # As in desktop/core/src/release.rs: they refuse the whole package otherwise.
        known = re.compile(r"(Viperium|ViperiumDB)/[A-Za-z0-9_][A-Za-z0-9_.]*\.(lua|tga|blp|toc|xml)")
        with tempfile.TemporaryDirectory() as directory:
            for mode in ("debug", "production"):
                single = PACKAGE.package(PACKAGE.ROOT, Path(directory) / mode, "a" * 64, mode)
                for path in (single, single.with_name(f"{single.stem}-split.zip")):
                    with self.subTest(archive=path.name, mode=mode), zipfile.ZipFile(path) as archive:
                        names = archive.namelist()
                        self.assertEqual([name for name in names if not known.fullmatch(name)], [])
                        self.assertEqual(len({name.casefold() for name in names}), len(names))
                        self.assertLess(path.stat().st_size, 128 * 1024 * 1024)
                        self.assertLess(max(entry.file_size for entry in archive.infolist()), 16 * 1024 * 1024)
                        self.assertLess(sum(entry.file_size for entry in archive.infolist()), 256 * 1024 * 1024)

    def test_the_two_layouts_load_the_same_files(self):
        with tempfile.TemporaryDirectory() as directory:
            single = PACKAGE.package(PACKAGE.ROOT, Path(directory), version="3.77.1")
            split = single.with_name("Viperium-3.77.1-split.zip")

            def loaded(archive, folder):
                toc = archive.read(f"{folder}/{folder}.toc").decode("utf-8")
                return [line for line in toc.splitlines() if line.endswith(".lua")]

            with zipfile.ZipFile(single) as one, zipfile.ZipFile(split) as two:
                # The desktop app up to 0.2.9 refuses any other folder.
                self.assertEqual({name.split("/")[0] for name in one.namelist()}, {"Viperium"})
                self.assertEqual({name.split("/")[0] for name in two.namelist()}, {"Viperium", "ViperiumDB"})
                facts = [name for name in loaded(two, "ViperiumDB") if name != "App.lua"]
                program = loaded(two, "Viperium")
                self.assertEqual(program[:2], ["Base.lua", "Database.lua"])
                self.assertEqual(loaded(one, "Viperium"), ["Base.lua", *facts, *program[1:]])
                for name in facts:
                    self.assertEqual(one.read(f"Viperium/{name}"), two.read(f"ViperiumDB/{name}"))
                version = b'addon.databaseVersion = "3.77.1"'
                self.assertIn(version, two.read("ViperiumDB/Contents.lua"))
                self.assertIn(b"## Version: 3.77.1\n", two.read("ViperiumDB/ViperiumDB.toc"))
                self.assertIn("ViperiumDB/Database.tga", two.namelist())

    def test_the_files_of_a_package_count_themselves(self):
        # Viperium/Base.lua, addon.complete: none is left when all of them have run.
        line = re.compile(r"(?m)^local \w+, addon = \.\.\.; addon\.files = (.+)$")

        def left(archive, folder):
            count = 0
            toc = archive.read(f"{folder}/{folder}.toc").decode("utf-8")
            for name in toc.splitlines():
                if name.endswith(".lua") and name != "App.lua":
                    counts = line.findall(archive.read(f"{folder}/{name}").decode("utf-8"))
                    self.assertEqual(len(counts), 1, name)
                    first = counts[0].removeprefix("(addon.files or 0) + ")
                    count += int(first) if first != counts[0] else -1
                    self.assertTrue(first != counts[0] or counts[0] == "addon.files - 1", name)
                    self.assertGreaterEqual(count, 0)
            return count

        with tempfile.TemporaryDirectory() as directory:
            for mode in ("debug", "production"):
                single = PACKAGE.package(PACKAGE.ROOT, Path(directory) / mode, "a" * 64, mode)
                with zipfile.ZipFile(single) as one, zipfile.ZipFile(single.with_name(f"{single.stem}-split.zip")) as two:
                    self.assertEqual([left(one, "Viperium"), left(two, "Viperium"), left(two, "ViperiumDB")], [0, 0, 0])
        with self.assertRaises(ValueError):
            PACKAGE.counted({"Base.lua": b"local _, addon = ...\n", "Other.lua": b"return 1\n"})

    def test_the_guides_of_the_app_travel_without_loading_in_the_game(self):
        with tempfile.TemporaryDirectory() as directory:
            single = PACKAGE.package(PACKAGE.ROOT, Path(directory))
            with zipfile.ZipFile(single) as one, zipfile.ZipFile(single.with_name(f"{single.stem}-split.zip")) as two:
                note, guides = two.read("ViperiumDB/AppGuides.lua").decode("utf-8").splitlines()
                self.assertTrue(note.startswith("-- "))
                carried, source = json.loads(guides.removeprefix("--")), json.loads(PACKAGE.APP_GUIDES.read_text(encoding="utf-8"))
                self.assertEqual(carried.pop("pictures", {}).get("names"), source.pop("pictures", {}).get("names"))
                self.assertEqual(carried, source)
                self.assertNotIn(b"AppGuides", two.read("ViperiumDB/ViperiumDB.toc"))
                self.assertNotIn("Viperium/AppGuides.lua", one.namelist())

    def test_the_pictures_travel_inside_the_guides(self):
        with tempfile.TemporaryDirectory() as directory:
            guides = Path(directory) / "guides.json"
            guides.write_text('{"pictures":{"files":["onyxia.webp"],"names":{"Onyxia":0}},"format":1}\n', encoding="utf-8")
            (guides.parent / "img/pictures").mkdir(parents=True)
            (guides.parent / "img/pictures/onyxia.webp").write_bytes(b"RIFF")
            with mock.patch.object(PACKAGE, "APP_GUIDES", guides):
                text = PACKAGE.app_guides().decode("utf-8")
        self.assertIn('--{"pictures":{"files":["UklGRg=="],"names":{"Onyxia":0}},"format":1}\n', text)

    def test_the_data_need_the_version_of_the_addon(self):
        with tempfile.TemporaryDirectory() as directory:
            runtime = Path(directory) / "Viperium"
            copy_sources(runtime)
            contents = runtime.parent / PACKAGE.DATA / "Contents.lua"
            text = contents.read_text(encoding="utf-8")
            contents.write_text(text.replace("databaseVersion = \"", "databaseVersion = \"9"), encoding="utf-8")
            with self.assertRaises(ValueError):
                PACKAGE.package(runtime, Path(directory) / "dist")

    def test_configured_archive_embeds_only_a_valid_digest(self):
        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory)
            digest = "A" * 64
            archive = PACKAGE.package(PACKAGE.ROOT, output, digest)
            with zipfile.ZipFile(archive) as zipped:
                self.assertIn(digest.lower().encode("ascii"), zipped.read("Viperium/Base.lua"))
            self.assertIn("addon.configuredGuildHash = nil", (PACKAGE.ROOT / "Base.lua").read_text())
            with self.assertRaises(ValueError):
                PACKAGE.package(PACKAGE.ROOT, output, "invalid")

    def test_deploy_selects_one_mode_from_the_same_source(self):
        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory)
            default = PACKAGE.package(PACKAGE.ROOT, output / "default")
            with zipfile.ZipFile(default) as debug:
                self.assertIn(b"addon.debugBuild = true", debug.read("Viperium/Base.lua"))
                self.assertIn(b"ViperiumDebugLog", debug.read("Viperium/Viperium.toc"))
                self.assertIn("Viperium/DebugLog.lua", debug.namelist())
                self.assertIn(b"ViperiumTestReport", debug.read("Viperium/Viperium.toc"))
                self.assertIn("Viperium/LiveChecks.lua", debug.namelist())
                self.assertNotIn("Viperium/LiveCheckModels.lua", debug.namelist())
                self.assertIn("Viperium/LiveCheckNetwork.lua", debug.namelist())
                self.assertIn("Viperium/LiveSurfaceChecks.lua", debug.namelist())
                self.assertIn("Viperium/LiveCheckShare.lua", debug.namelist())
                self.assertIn("Viperium/ForeverProbe.lua", debug.namelist())
            prod = PACKAGE.package(PACKAGE.ROOT, output / "prod", "a" * 64, "production")
            self.assertEqual(default.name, prod.name)
            with zipfile.ZipFile(prod) as production:
                self.assertIn(b"addon.debugBuild = false", production.read("Viperium/Base.lua"))
                toc = production.read("Viperium/Viperium.toc")
                self.assertIn(b"## X-Viperium-Mode: production", toc)
                self.assertNotIn(b"ViperiumDebugLog", toc)
                self.assertNotIn(b"DebugLog.lua", toc)
                self.assertNotIn("Viperium/DebugLog.lua", production.namelist())
                self.assertNotIn("Viperium/DebugRole.lua", production.namelist())
                for name in (
                    "DiagnosticsReport", "DiagnosticsDualSpec", "DiagnosticsEquipment",
                    "DiagnosticsBattlegrounds",
                ):
                    self.assertNotIn(f"Viperium/{name}.lua", production.namelist())
                    self.assertNotIn(f"{name}.lua".encode("ascii"), toc)
                self.assertNotIn(b"DebugRole.lua", toc)
                self.assertNotIn(b"ViperiumTestReport", toc)
                self.assertIn(b"## SavedVariables: ViperiumDB, ViperiumExport\n", toc)
                self.assertNotIn(b"LiveChecks.lua", toc)
                self.assertNotIn("Viperium/LiveChecks.lua", production.namelist())
                self.assertNotIn("Viperium/LiveCheckModels.lua", production.namelist())
                self.assertNotIn("Viperium/LiveCheckNetwork.lua", production.namelist())
                self.assertNotIn("Viperium/LiveSurfaceChecks.lua", production.namelist())
                self.assertNotIn("Viperium/LiveCheckShare.lua", production.namelist())
                self.assertNotIn(b"LiveCheckShare.lua", toc)
                self.assertNotIn(b"ForeverProbe.lua", toc)
                self.assertNotIn("Viperium/ForeverProbe.lua", production.namelist())
            with self.assertRaises(ValueError):
                PACKAGE.package(PACKAGE.ROOT, output, mode="invalid")

    def test_deploy_embeds_the_release_and_its_compatibility_floor(self):
        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory)
            package = PACKAGE.package(
                PACKAGE.ROOT, output, version="2.55.67", minimum_version="2.55.67"
            )
            self.assertEqual(package.name, "Viperium-2.55.67.zip")
            with zipfile.ZipFile(package) as archive:
                self.assertIn(b'addon.version = "2.55.67"', archive.read("Viperium/Base.lua"))
                self.assertIn(b'addon.minimumVersion = "2.55.67"', archive.read("Viperium/Base.lua"))
                self.assertIn(
                    b"## X-Viperium-Minimum-Version: 2.55.67", archive.read("Viperium/Viperium.toc")
                )
            major = PACKAGE.package(PACKAGE.ROOT, output, version="3.5.1")
            with zipfile.ZipFile(major) as archive:
                self.assertIn(b'addon.minimumVersion = "3.0.0"', archive.read("Viperium/Base.lua"))
            for version, floor in (
                ("2.1a.1", "2.0.0"), ("02.1.1", "2.0.0"), ("2.1.1", "2.1.10"), ("3.5.1", "2.55.67"),
            ):
                with self.subTest(version=version, floor=floor), self.assertRaises(ValueError):
                    PACKAGE.package(PACKAGE.ROOT, output, version=version, minimum_version=floor)

    def test_manifest_rejects_external_files_and_duplicate_entries(self):
        for entry in (
            "../AGENTS.md", "Base.lua", "BASE.lua", "Missing.lua",
            r"## IconTexture: Interface\AddOns\Viperium\..\External.tga",
            r"## IconTexture: Interface\AddOns\Viperium\Emblem.tga",
            r"## X-Viperium-Texture: Interface\AddOns\Viperium\..\External.tga",
            r"## X-Viperium-Texture: Interface\AddOns\Viperium\Emblem.tga",
        ):
            with self.subTest(entry=entry), tempfile.TemporaryDirectory() as directory:
                runtime = Path(directory) / "Viperium"
                copy_sources(runtime)
                with (runtime / PACKAGE.TOC).open("a", encoding="utf-8") as stream:
                    stream.write(f"{entry}\n")
                with self.assertRaises(ValueError):
                    PACKAGE.package(runtime, runtime.parent / "dist")

    def test_manifest_rejects_link_to_external_file(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            runtime = root / "Viperium"
            copy_sources(runtime)
            outside = root / "External.lua"
            outside.write_text("return {}\n", encoding="utf-8")
            (runtime / "Alias.lua").symlink_to(outside)
            with (runtime / PACKAGE.TOC).open("a", encoding="utf-8") as stream:
                stream.write("Alias.lua\n")
            with self.assertRaises(ValueError):
                PACKAGE.manifest(runtime)

    def test_command_line_refuses_an_unconfigured_archive(self):
        import os
        import subprocess
        import sys
        environment = {key: value for key, value in os.environ.items() if key != "VIPERIUM_GUILD_HASH"}
        with tempfile.TemporaryDirectory() as directory:
            command = [sys.executable, str(PROJECT / "scripts" / "package.py"), "--output", directory]
            refused = subprocess.run(command, env=environment, capture_output=True, text=True)
            self.assertNotEqual(refused.returncode, 0)
            self.assertIn("VIPERIUM_GUILD_HASH", refused.stderr)
            self.assertEqual(list(Path(directory).iterdir()), [])
            allowed = subprocess.run(command + ["--unconfigured"], env=environment, capture_output=True, text=True)
            self.assertEqual(allowed.returncode, 0, allowed.stderr)

    def test_administrator_override_is_validated(self):
        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory)
            default = PACKAGE.package(PACKAGE.ROOT, output / "default", "a" * 64)
            with zipfile.ZipFile(default) as archive:
                self.assertIn(b'addon.administratorName = "Muzio Visconti"', archive.read("Viperium/Base.lua"))
            named = PACKAGE.package(PACKAGE.ROOT, output / "named", "a" * 64, administrator="Àlda Núñez")
            with zipfile.ZipFile(named) as archive:
                base = archive.read("Viperium/Base.lua").decode("utf-8")
                self.assertIn('addon.administratorName = "Àlda Núñez"', base)
                self.assertNotIn("Muzio Visconti", base)
            for name in ("muzio visconti", "Muzio", "Muzio  Visconti", 'Mu"zio Visconti', "Muzio-Visconti", "Muzio V2"):
                with self.subTest(name=name), self.assertRaises(ValueError):
                    PACKAGE.package(PACKAGE.ROOT, output / "bad", "a" * 64, administrator=name)

    def test_command_line_rejects_an_invalid_administrator(self):
        import os
        import subprocess
        import sys
        environment = dict(os.environ, VIPERIUM_GUILD_HASH="a" * 64, VIPERIUM_ADMINISTRATOR="nobody")
        with tempfile.TemporaryDirectory() as directory:
            command = [sys.executable, str(PROJECT / "scripts" / "package.py"), "--output", directory]
            refused = subprocess.run(command, env=environment, capture_output=True, text=True)
            self.assertNotEqual(refused.returncode, 0)
            self.assertIn("VIPERIUM_ADMINISTRATOR", refused.stderr)
            self.assertEqual(list(Path(directory).iterdir()), [])
