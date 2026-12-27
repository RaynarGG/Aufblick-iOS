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


print("== Processor time per phase (100 % = one core)")
rows = [line.split() for line in (out / "cpu.txt").read_text().splitlines() if len(line.split()) == 3]
for (start, phase, before), (end, _, after) in zip(rows, rows[1:]):
    if phase.endswith((".idle", ".scroll")) and int(end) > int(start):
        used, length = seconds(after) - seconds(before), int(end) - int(start)
        print(f"{phase:24} {used:6.2f} s in {length:3} s = {100 * used / length:5.1f} %")

print("\n== Views that were built again, per phase")
phase, counts = "start", collections.defaultdict(collections.Counter)
for line in (out / "swiftui.log").read_text(errors="replace").splitlines():
    if found := re.search(r"PHASE (\S+)", line):
        phase = found[1]
    elif found := re.search(r"\b(\w+(?:<.*?>)?): (.*changed.*|unchanged.*)$", line):
        counts[phase][f"{found[1][:40]}: {found[2][:90]}"] += 1
for phase, views in counts.items():
    if phase.endswith((".idle", ".scroll")):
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
