#!/usr/bin/env python3
"""Copies screenshots, and the recording of a failed test, from an xcresult export under readable names."""
import json
import pathlib
import re
import shutil
import sys

source, target = map(pathlib.Path, sys.argv[1:])
target.mkdir(parents=True, exist_ok=True)
for test in json.loads((source / "manifest.json").read_text()):
    for attachment in test["attachments"]:
        # Xcode suggests "<name>_<index>_<uuid>.png".
        name = re.sub(r"_\d+_[0-9A-F-]{36}(?=\.)", "", attachment["suggestedHumanReadableName"])
        # A failed test also exports a debug text per second, under names the upload refuses.
        if not name.endswith((".png", ".mp4")):
            continue
        name = re.sub(r"[^\w. -]", "_", name)
        shutil.copy(source / attachment["exportedFileName"], target / name)
print("\n".join(sorted(path.name for path in target.iterdir())))
