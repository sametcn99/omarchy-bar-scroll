import json
import os
import re
import runpy
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = runpy.run_path(str(ROOT / "scripts/install-menu.py"))
install = SCRIPT["install"]
ENTRIES = SCRIPT["ENTRIES"]


class InstallMenuTest(unittest.TestCase):
    def setUp(self):
        directory = self.enterContext(tempfile.TemporaryDirectory())
        self.root = Path(directory)
        self.path = self.root / "omarchy-menu.jsonc"

    def test_creates_missing_parent_and_menu_once(self):
        path = self.root / "extensions" / self.path.name

        self.assertTrue(install(path))
        self.assertEqual(json.loads(path.read_bytes()), ENTRIES)
        before = path.stat()
        self.assertFalse(install(path))
        self.assertEqual(path.stat().st_ino, before.st_ino)
        self.assertEqual(path.stat().st_mtime_ns, before.st_mtime_ns)
        self.assertEqual(list(path.parent.iterdir()), [path])

    def test_leaves_every_existing_file_untouched(self):
        for content in (b"", b"// Omarchy template\n", b'{"items":', b"\xff",
                        b'{"setup.plugin.bar-scroll-settings":{"action":"custom"}}'):
            with self.subTest(content=content):
                self.path.write_bytes(content)
                before = self.path.stat()
                self.assertFalse(install(self.path))
                self.assertEqual(self.path.read_bytes(), content)
                self.assertEqual(self.path.stat().st_ino, before.st_ino)
                self.assertEqual(self.path.stat().st_mtime_ns, before.st_mtime_ns)
                self.assertEqual(list(self.root.iterdir()), [self.path])

    def test_preserves_live_and_dangling_symlinks(self):
        target = self.root / "theme-menu.jsonc"
        target.write_text("// my dotfiles\n", encoding="utf-8")
        self.path.symlink_to(target)
        self.assertFalse(install(self.path))
        self.assertEqual(target.read_text(encoding="utf-8"), "// my dotfiles\n")

        target.unlink()
        self.assertFalse(install(self.path))
        self.assertEqual(self.path.readlink(), target)
        self.assertFalse(target.exists())

    def test_does_not_open_a_special_file_at_the_menu_path(self):
        os.mkfifo(self.path)
        self.assertFalse(install(self.path))
        self.assertTrue(self.path.is_fifo())

    def test_missing_menu_under_a_linked_config_directory_is_created(self):
        directory = self.root / "dotfiles"
        directory.mkdir()
        linked = self.root / "extensions"
        linked.symlink_to(directory, target_is_directory=True)
        self.assertTrue(install(linked / self.path.name))
        self.assertEqual(list(directory.iterdir()), [directory / self.path.name])

    def test_concurrent_creation_wins_and_no_staging_file_is_left(self):
        link = Path.hardlink_to

        def create_first(path, staged):
            path.write_bytes(b"// created by another writer\n")
            link(path, staged)

        with patch.object(Path, "hardlink_to", create_first):
            self.assertFalse(install(self.path))

        self.assertEqual(self.path.read_bytes(), b"// created by another writer\n")
        self.assertEqual(list(self.root.iterdir()), [self.path])

    def test_failed_write_leaves_no_partial_menu_or_staging_file(self):
        def fail_during_write(entries, staged, *, indent):
            staged.write("{")
            raise OSError("disk full")

        with patch.object(json, "dump", fail_during_write):
            with self.assertRaisesRegex(OSError, "disk full"):
                install(self.path)
        self.assertEqual(list(self.root.iterdir()), [])

    def test_failed_link_leaves_no_menu_or_staging_file(self):
        with patch.object(Path, "hardlink_to", side_effect=PermissionError("link denied")):
            with self.assertRaisesRegex(PermissionError, "link denied"):
                install(self.path)
        self.assertEqual(list(self.root.iterdir()), [])

    def test_readme_example_matches_the_installer(self):
        readme = (ROOT / "README.md").read_text(encoding="utf-8")
        menu_section = readme.split("### Add the menu shortcuts\n", 1)[1]
        example = re.search(r"```json\n(.*?)\n```", menu_section, re.DOTALL)
        self.assertIsNotNone(example)
        self.assertEqual(json.loads(example.group(1)), ENTRIES)


if __name__ == "__main__":
    unittest.main()
