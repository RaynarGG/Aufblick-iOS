#!/usr/bin/env python3
"""Copies the screenshots from an xcresult export under the names the UI tests gave them."""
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
        shutil.copy(source / attachment["exportedFileName"], target / name)
print("\n".join(sorted(path.name for path in target.iterdir())))
