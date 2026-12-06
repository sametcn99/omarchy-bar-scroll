#!/usr/bin/env python3
"""Create the Omarchy menu extension with Bar Scroll shortcuts if it is missing."""

import argparse
import json
import sys
import tempfile
from pathlib import Path

ENTRIES = {
    "setup.plugin.bar-scroll-settings": {
        "label": "Bar Scroll Settings",
        "description": "Configure mouse-wheel gestures",
        "action": "omarchy-shell shell summon sametcn99.bar-scroll '{}'",
    },
    "learn.bar-scroll-gestures": {
        "label": "Bar Scroll Gestures",
        "description": "See the current mouse-wheel shortcuts for the bar",
        "action": "omarchy-shell shell summon sametcn99.bar-scroll '{\"view\":\"shortcuts\"}'",
    },
}

INSTRUCTIONS = "https://github.com/sametcn99/omarchy-bar-scroll#add-the-menu-shortcuts"


def install(path):
    # Resolve parent symlinks for staging, while treating a link at the menu
    # pathname itself as an existing entry even if its target is missing.
    path = path.parent.resolve() / path.name
    try:
        path.lstat()
    except FileNotFoundError:
        pass
    else:
        return False

    path.parent.mkdir(parents=True, exist_ok=True)
    staged_path = None
    try:
        with tempfile.NamedTemporaryFile(
            mode="w", encoding="utf-8", dir=path.parent,
            prefix=f".{path.name}.", delete=False,
        ) as staged:
            staged_path = Path(staged.name)
            json.dump(ENTRIES, staged, indent=2)
            staged.write("\n")

        # Publish a complete file exclusively, even if another writer created
        # the menu after the initial check.
        try:
            path.hardlink_to(staged_path)
        except FileExistsError:
            return False
    finally:
        if staged_path is not None:
            staged_path.unlink(missing_ok=True)
    return True


def main():
    argparse.ArgumentParser(description=__doc__).parse_args()
    path = Path.home() / ".config/omarchy/extensions/omarchy-menu.jsonc"
    try:
        installed = install(path)
    except OSError as error:
        print(f"Could not create {path}: {error}", file=sys.stderr)
        print(f"Add the shortcuts manually: {INSTRUCTIONS}", file=sys.stderr)
        return 1

    if installed:
        print("Bar Scroll shortcuts are ready under Setup → Plugins and Learn.")
    else:
        print(f"Kept the existing menu path at {path}.")
        print(f"To add missing shortcuts, follow {INSTRUCTIONS}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
