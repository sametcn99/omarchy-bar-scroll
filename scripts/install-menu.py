#!/usr/bin/env python3
"""Add Bar Scroll settings and gesture shortcuts to the user's Omarchy menu."""

import argparse
import json
import re
import stat
import sys
import tempfile
from pathlib import Path

ENTRY_ID = "setup.plugin.bar-scroll-settings"
GESTURES_ID = "learn.bar-scroll-gestures"
ENTRIES = {
    ENTRY_ID: {
        "label": "Bar Scroll Settings",
        "description": "Configure mouse-wheel gestures",
        "action": "omarchy-shell shell summon sametcn99.bar-scroll '{}'",
    },
    GESTURES_ID: {
        "label": "Bar Scroll Gestures",
        "description": "See the current mouse-wheel shortcuts for the bar",
        "action": "omarchy-shell shell summon sametcn99.bar-scroll '{\"view\":\"shortcuts\"}'",
    },
}

COMMENTS = re.compile(r"^[ \t]*//[^\r\n]*", re.MULTILINE)
STRINGS_OR_TRAILING_COMMAS = re.compile(r'"(?:\\.|[^"\\])*"|,(?=\s*[}\]])')
WHITESPACE = re.compile(r"\s*")


def invalid_constant(value):
    raise ValueError(f"Invalid JSON constant: {value}")


def add_entry(text):
    # Leave comments and removed commas the same width to retain source offsets.
    without_comments = COMMENTS.sub(lambda match: " " * len(match.group()), text)
    clean = STRINGS_OR_TRAILING_COMMAS.sub(
        lambda match: " " if match.group() == "," else match.group(), without_comments
    )
    newline = "\r\n" if "\r\n" in text else "\n"
    if not clean.strip():
        prefix = newline if text and not text.endswith("\n") else ""
        rendered = json.dumps(ENTRIES, indent=2)
        return text + prefix + rendered.replace("\n", newline) + newline

    decoder = json.JSONDecoder(parse_constant=invalid_constant)
    root = decoder.decode(clean)
    if not isinstance(root, dict):
        raise ValueError("Expected an Omarchy menu object")

    entries = root
    close = len(clean.rstrip()) - 1
    if isinstance(root.get("items"), dict):
        # Omarchy also accepts a menu wrapped in an "items" object.
        entries = root["items"]
        offset = len(clean) - len(clean.lstrip()) + 1
        while clean[WHITESPACE.match(clean, offset).end()] != "}":
            key, end = decoder.raw_decode(clean, WHITESPACE.match(clean, offset).end())
            colon = WHITESPACE.match(clean, end).end()
            _, end = decoder.raw_decode(clean, WHITESPACE.match(clean, colon + 1).end())
            if key == "items":
                close = end - 1
            offset = WHITESPACE.match(clean, end).end()
            if clean[offset] != ",":
                break
            offset += 1

    missing = {}
    for entry_id, entry in ENTRIES.items():
        if entry_id not in entries:
            missing[entry_id] = entry
            continue
        existing = entries[entry_id]
        if not isinstance(existing, dict) or not (existing.get("action") or existing.get("target")):
            raise ValueError(f"Menu ID {entry_id} is already in use")
    if not missing:
        return text
    rendered = json.dumps(missing, indent=2)

    # Append ahead of the closing brace without relocating existing comments.
    meaningful_end = len(without_comments[:close].rstrip())
    separator = "," if entries and without_comments[meaningful_end - 1] != "," else ""
    line_start = text.rfind("\n", 0, close) + 1
    closing_line = text[line_start:close]
    on_own_line = not closing_line.strip()
    insert_at = line_start if on_own_line else close
    base_indent = closing_line if on_own_line else ("  " if entries is not root else "")
    row = newline.join(base_indent + line for line in rendered.splitlines()[1:-1])

    return (
        text[:meaningful_end] + separator + text[meaningful_end:insert_at]
        + ("" if on_own_line else newline)
        + row + newline + ("" if on_own_line else base_indent) + text[insert_at:]
    )


def install(path):
    path = path.resolve()
    try:
        original = path.read_bytes()
    except FileNotFoundError:
        original = None
    text = "" if original is None else original.decode("utf-8")
    updated = add_entry(text)
    if updated == text:
        return False, None

    path.parent.mkdir(parents=True, exist_ok=True)
    backup = None
    with tempfile.NamedTemporaryFile(dir=path.parent, prefix=f".{path.name}.", delete=False) as staged:
        staging_path = Path(staged.name)

    try:
        staging_path.write_bytes(updated.encode("utf-8"))
        if original is not None:
            staging_path.chmod(stat.S_IMODE(path.stat().st_mode))
            if path.read_bytes() != original:
                raise ValueError("Menu file changed during installation. Run the script again.")
            with tempfile.NamedTemporaryFile(dir=path.parent, prefix=f"{path.name}.", suffix=".bak",
                                             delete=False) as saved:
                saved.write(original)
                backup = Path(saved.name)
            if path.read_bytes() != original:
                raise ValueError("Menu file changed during installation. Run the script again.")
            staging_path.replace(path)
        else:
            # An exclusive link publishes the complete file without replacing
            # a menu created after our initial read.
            path.hardlink_to(staging_path)
    finally:
        staging_path.unlink(missing_ok=True)

    return True, backup


def main():
    argparse.ArgumentParser(description=__doc__).parse_args()
    path = Path.home() / ".config/omarchy/extensions/omarchy-menu.jsonc"
    try:
        installed, backup = install(path)
    except (OSError, ValueError) as error:
        print(f"Could not add Bar Scroll shortcuts to {path}: {error}", file=sys.stderr)
        return 1

    if backup:
        print(f"Saved a copy of the previous menu at {backup}")
    if installed:
        print("Bar Scroll shortcuts are ready under Setup → Plugins and Learn.")
    else:
        print("Bar Scroll shortcuts already exist in the menu.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
