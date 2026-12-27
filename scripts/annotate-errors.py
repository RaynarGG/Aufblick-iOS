#!/usr/bin/env python3
"""Turns xcodebuild errors into GitHub annotations, which agents can read through the checks API."""
import os
import re
import sys

ERROR = re.compile(r"^(?P<path>/[^:]+):(?P<line>\d+):(?:\d+:)? error: (?P<text>.*)$")
seen = []
for line in open(sys.argv[1], errors="replace"):
    line = line.rstrip()
    match = ERROR.match(line)
    if match:
        path = os.path.relpath(match["path"], os.getcwd())
        note = f"::error file={path},line={match['line']}::{match['text']}"
    elif re.search(r"(^|\s)(xcodebuild: )?error: ", line):
        note = f"::error::{line}"
    elif re.match(r"\d+\.\s+While ", line):
        # A crash of the compiler has no error line, only this trace of what it was working on.
        note = f"::error::Compiler crash: {line[:600]}"
    else:
        continue
    if note not in seen:
        seen.append(note)
# GitHub shows at most 10 error annotations per step.
print("\n".join(seen[:10]))
