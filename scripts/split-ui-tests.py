#!/usr/bin/env python3
"""Deals the UI tests to several Macs, so that a build takes minutes instead of most of an hour.

split-ui-tests.py 1 3        prints the arguments with which xcodebuild runs the first of three parts
split-ui-tests.py 1 3 LOG    fails unless every test of that part ran and passed, according to LOG
"""
import pathlib
import re
import sys


def all_tests():
    tests = []
    for file in sorted(pathlib.Path("UITests").glob("*.swift")):
        name = None
        for line in file.read_text().splitlines():
            if found := re.match(r"(?:\w+ )*(?:class|extension|struct|enum) (\w+)(.*)", line):
                name = found[1] if "XCTestCase" in found[2] else None
            elif found := re.match(r"\s*(?:@?\w+ )*func (test\w*)\(\)", line):
                # It would never run, and nobody would notice.
                if not name:
                    sys.exit(f"error: {file}: {found[1]} isn't inside the class of its tests")
                tests.append(f"{name}/{found[1]}")
    return tests


part, parts = int(sys.argv[1]), int(sys.argv[2])
# Like cards. The slow ones stand next to each other in the files, so every part gets some.
mine = all_tests()[part - 1::parts]
if len(sys.argv) == 3:
    print("\n".join(f"-only-testing:AufblickUITests/{test}" for test in mine))
else:
    log = pathlib.Path(sys.argv[3]).read_text(errors="replace")
    passed = {"/".join(test) for test in re.findall(r"Test Case '-\[AufblickUITests\.(\w+) (\w+)\]' passed", log)}
    if missing := [test for test in mine if test not in passed]:
        sys.exit("error: didn't pass or didn't run: " + ", ".join(missing))
    print(f"{len(mine)} tests passed")
