#!/usr/bin/env python3
"""Prints what measure-scrolling.sh found: python3 scripts/summarize-scrolling.py OUTPUT_FOLDER"""
import collections
import pathlib
import re
import sys

out = pathlib.Path(sys.argv[1])


def seconds(cputime):
    # "1:02.34" or "1:01:02.34"
    total = 0.0
    for part in cputime.split(":"):
        total = total * 60 + float(part)
    return total


# While nobody touches the screen, not even while the start button fills, the app may use this share of a core. A clock that made SwiftUI draw the
# whole screen again for every frame took more than 50 %.
MOST_AT_REST = 15
UNTOUCHED = (".idle", ".wait")
restless = []

print("== Processor time per phase (100 % = one core)")
rows = [line.split() for line in (out / "cpu.txt").read_text().splitlines() if len(line.split()) == 4]
for (start, phase, before, app), (end, _, after, next_app) in zip(rows, rows[1:]):
    if not phase.endswith((".idle", ".scroll", ".wait")):
        continue
    if app != next_app:
        # Every scene starts the app again. Without a last look at the old one, its time can't be told.
        print(f"{phase:24} lost, because the app was gone before the last look at it")
        if phase.endswith(UNTOUCHED):
            sys.exit(f"error: {phase} wasn't measured, so nobody knows whether the app rests")
    elif int(end) > int(start):
        used, length = seconds(after) - seconds(before), int(end) - int(start)
        share = 100 * used / length
        print(f"{phase:24} {used:6.2f} s in {length:3} s = {share:5.1f} %")
        if phase.endswith(UNTOUCHED) and share > MOST_AT_REST:
            restless.append(phase)

print("\n== Views that were built again, per phase")
phase, counts = "start", collections.defaultdict(collections.Counter)
for line in (out / "swiftui.log").read_text(errors="replace").splitlines():
    if found := re.search(r"PHASE (\S+)", line):
        phase = found[1]
    elif found := re.search(r"\b(\w+(?:<.*?>)?): (.*changed.*|unchanged.*)$", line):
        counts[phase][f"{found[1][:40]}: {found[2][:90]}"] += 1
for phase, views in counts.items():
    if phase.endswith((".idle", ".scroll", ".wait")):
        print(f"-- {phase}: {sum(views.values())}")
        for view, count in views.most_common(12):
            print(f"   {count:5} {view}")

print("\n== What the threads were doing (samples of 5 s, one every 2 ms)")
for file in sorted(out.glob("*.sample.txt")):
    text = file.read_text(errors="replace")
    print(f"-- {file.name}")
    main = re.search(r"^\s+(\d+) Thread_\w+.*main-thread.*$", text, re.M)
    print("   " + (main[0].strip() if main else "no main thread found"))
    # Everything in our own code, with the number of samples that saw it.
    ours = collections.Counter()
    for count, name in re.findall(r"(\d+) (.+?)  \(in Aufblick(?:\.debug\.dylib)?\)", text):
        ours[name[:110]] = max(ours[name[:110]], int(count))
    for name, count in ours.most_common(12):
        print(f"   {count:5} {name}")
    top = text.split("Sort by top of stack", 1)
    if len(top) == 2:
        print("   top of stack:")
        for line in top[1].split("Binary Images")[0].splitlines()[1:16]:
            print("     " + line.strip()[:130])

if restless:
    sys.exit(f"error: too much work while nobody touches the screen: {', '.join(restless)}")
if not any(phase.endswith(".idle") for _, phase, _, _ in rows):
    sys.exit("error: nothing was measured")
