#!/usr/bin/env python3
"""Copies screenshots, crash logs and the recording of a failed test from an xcresult export under readable names."""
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
        if not name.endswith((".png", ".mp4", ".ips")):
            continue
        name = re.sub(r"[^\w. -]", "_", name)
        if name.endswith(".ips"):
            # Tests can pass although the app crashed, for example while an audit was looking at it.
            print(f"::error::The app crashed around {test.get('testIdentifier', 'a test')}, see {name}")
        shutil.copy(source / attachment["exportedFileName"], target / name)
# Every step with its time, to find out why a test failed or takes so long.
log = pathlib.Path("xcodebuild.log")
if log.exists():
    steps = [line for line in log.read_text(errors="replace").splitlines() if re.match(r"\s+t = |Test Case ", line)]
    (target / "test-steps.txt").write_text("\n".join(steps) + "\n")
print("\n".join(sorted(path.name for path in target.iterdir())))
