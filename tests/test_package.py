import importlib.util
from pathlib import Path
import shutil
import tempfile
import unittest
import zipfile

PROJECT = Path(__file__).resolve().parents[1]
SPEC = importlib.util.spec_from_file_location("viperium_package", PROJECT / "scripts" / "package.py")
PACKAGE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(PACKAGE)


class PackagingTests(unittest.TestCase):
    def test_archive_uses_manifest_only_and_is_reproducible(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            runtime = root / "Viperium"
            shutil.copytree(PACKAGE.ROOT, runtime)
            (runtime / "Local.lua").write_text("Private fixture\n", encoding="utf-8")
            (runtime / "Draft.tga").write_bytes(b"Unlisted asset")
            zip_a = PACKAGE.package(runtime, root / "a")
            zip_b = PACKAGE.package(runtime, root / "b")
            self.assertEqual(zip_a.read_bytes(), zip_b.read_bytes())
            with zipfile.ZipFile(zip_a) as archive:
                self.assertIsNone(archive.testzip())
                _, entries = PACKAGE.manifest(runtime)
                self.assertEqual([f"Viperium/{name}" for name in entries], archive.namelist())
                self.assertIn(b"## Interface: 16001", archive.read("Viperium/Viperium.toc"))
                self.assertEqual(archive.read("Viperium/Emblem.tga"), (runtime / "Emblem.tga").read_bytes())
                self.assertEqual(archive.read("Viperium/MinimapIcon.tga"), (runtime / "MinimapIcon.tga").read_bytes())
                self.assertNotIn("Viperium/Local.lua", archive.namelist())
                self.assertNotIn("Viperium/Draft.tga", archive.namelist())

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
                self.assertNotIn(b"DebugRole.lua", toc)
                self.assertNotIn(b"ViperiumTestReport", toc)
                self.assertNotIn(b"LiveChecks.lua", toc)
                self.assertNotIn("Viperium/LiveChecks.lua", production.namelist())
                self.assertNotIn("Viperium/LiveCheckModels.lua", production.namelist())
                self.assertNotIn("Viperium/LiveCheckNetwork.lua", production.namelist())
                self.assertNotIn("Viperium/LiveSurfaceChecks.lua", production.namelist())
            with self.assertRaises(ValueError):
                PACKAGE.package(PACKAGE.ROOT, output, mode="invalid")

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
                shutil.copytree(PACKAGE.ROOT, runtime)
                with (runtime / PACKAGE.TOC).open("a", encoding="utf-8") as stream:
                    stream.write(f"{entry}\n")
                with self.assertRaises(ValueError):
                    PACKAGE.package(runtime, runtime.parent / "dist")

    def test_manifest_rejects_link_to_external_file(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            runtime = root / "Viperium"
            shutil.copytree(PACKAGE.ROOT, runtime)
            outside = root / "External.lua"
            outside.write_text("return {}\n", encoding="utf-8")
            (runtime / "Alias.lua").symlink_to(outside)
            with (runtime / PACKAGE.TOC).open("a", encoding="utf-8") as stream:
                stream.write("Alias.lua\n")
            with self.assertRaises(ValueError):
                PACKAGE.manifest(runtime)
