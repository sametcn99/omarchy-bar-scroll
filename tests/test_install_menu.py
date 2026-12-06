import json
import runpy
import tempfile
import unittest
from pathlib import Path

SCRIPT = runpy.run_path(str(Path(__file__).resolve().parents[1] / "scripts/install-menu.py"))
add_entry = SCRIPT["add_entry"]
install = SCRIPT["install"]
ENTRY_ID = SCRIPT["ENTRY_ID"]
ENTRIES = SCRIPT["ENTRIES"]
GESTURES_ID = SCRIPT["GESTURES_ID"]


class InstallMenuTest(unittest.TestCase):
    def test_missing_file_is_created_and_second_install_is_a_noop(self):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "extensions" / "menu.jsonc"

            self.assertEqual(install(path), (True, None))
            self.assertEqual(json.loads(path.read_bytes()), ENTRIES)
            before = path.stat()
            self.assertEqual(install(path), (False, None))
            self.assertEqual(path.stat().st_ino, before.st_ino)
            self.assertEqual(path.stat().st_mtime_ns, before.st_mtime_ns)

    def test_comment_only_file_preserves_its_header(self):
        source = "// My menu"
        result = add_entry(source)
        self.assertTrue(result.startswith(source + "\n{\n"))
        self.assertEqual(json.loads(result.split("\n", 1)[1]), ENTRIES)

    def test_comments_trailing_commas_and_crlf_are_preserved(self):
        source = (
            '{\r\n  // A note about my existing action\r\n'
            '  "editor": {"action": "run a ,} string"},\r\n'
            '  // End of my entries\r\n}\r\n'
        )
        result = add_entry(source)
        self.assertTrue(result.startswith(source[:-3]))
        self.assertNotIn("\n", result.replace("\r\n", ""))
        self.assertEqual(add_entry(result), result)

    def test_comma_is_added_before_the_last_comment(self):
        source = '{\n  "notes": {"action": "true"}\n  // Before the brace\n}\n'
        result = add_entry(source)
        self.assertIn('"notes": {"action": "true"},\n  // Before the brace\n', result)
        cleaned = "\n".join(line for line in result.splitlines() if not line.strip().startswith("//"))
        self.assertEqual(json.loads(cleaned), {"notes": {"action": "true"}, **ENTRIES})

    def test_wrapped_menu_uses_items_without_changing_other_keys(self):
        source = '{"schemaVersion":1,"items":{"first":{"action":"true"}},"metadata":{"label":"End"}}'
        result = json.loads(add_entry(source))
        self.assertEqual(result["items"], {"first": {"action": "true"}, **ENTRIES})
        self.assertEqual(result["metadata"], {"label": "End"})
        self.assertEqual(result["schemaVersion"], 1)

    def test_custom_existing_shortcut_is_preserved_when_adding_the_gesture_list(self):
        custom = {"label": "My scroll menu", "action": "my-settings"}
        source = json.dumps({ENTRY_ID: custom})
        result = add_entry(source)
        self.assertEqual(json.loads(result), {ENTRY_ID: custom, GESTURES_ID: ENTRIES[GESTURES_ID]})
        self.assertEqual(add_entry(result), result)

    def test_linked_menu_keeps_the_link_permissions_and_original_backup(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            target = root / "settings.jsonc"
            shortcut = root / "menu.jsonc"
            original = b'{\n  // Keep this comment\n}\n'
            target.write_bytes(original)
            target.chmod(0o640)
            shortcut.symlink_to(target)

            installed, backup = install(shortcut)

            self.assertTrue(installed)
            self.assertTrue(shortcut.is_symlink())
            self.assertEqual(shortcut.read_bytes(), add_entry(original.decode()).encode())
            self.assertEqual(target.stat().st_mode & 0o777, 0o640)
            self.assertEqual(backup.read_bytes(), original)
            self.assertEqual(install(shortcut), (False, None))
            self.assertEqual(list(root.glob("*.bak")), [backup])

    def test_invalid_or_conflicting_files_are_left_untouched(self):
        sources = ('{"items":', '[]', '{"notJson":NaN}', json.dumps({ENTRY_ID: None}),
                   json.dumps({GESTURES_ID: None}))
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "menu.jsonc"
            for source in sources:
                with self.subTest(source=source):
                    path.write_text(source, encoding="utf-8")
                    with self.assertRaises(ValueError):
                        install(path)
                    self.assertEqual(path.read_text(encoding="utf-8"), source)
                    self.assertEqual(list(path.parent.iterdir()), [path])


if __name__ == "__main__":
    unittest.main()
