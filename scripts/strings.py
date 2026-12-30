#!/usr/bin/env python3
"""Edits and checks the string catalog without Xcode.

  strings.py add <key> <english> <german>   add or replace a text
  strings.py check                          every key has both languages and is used in the code

Keys are dotted ("focus.startSession"). Xcode turns them into symbols (`.focusStartSession`), so a
missing key fails the build. Named placeholders become parameters: "Until %(time)@" -> (time:).
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
CATALOG = ROOT / "App/Resources/Localizable.xcstrings"
# Stand in one line of a button, also on a small iPhone.
LONGEST_INSTEAD = 30
PLACEHOLDER = re.compile(r"%(?:\(\w+\))?(?:@|lld|lf)")


def load():
    if CATALOG.exists():
        return json.loads(CATALOG.read_text())
    return {"sourceLanguage": "en", "strings": {}, "version": "1.0"}


def save(catalog):
    catalog["strings"] = dict(sorted(catalog["strings"].items()))
    # The separators match Xcode's own formatting, which keeps diffs small.
    CATALOG.write_text(json.dumps(catalog, ensure_ascii=False, indent=2, separators=(",", " : ")) + "\n")


def add(key, english, german):
    catalog = load()
    catalog["strings"][key] = {
        "extractionState": "manual",
        "localizations": {
            language: {"stringUnit": {"state": "translated", "value": text}}
            for language, text in (("de", german), ("en", english))
        },
    }
    save(catalog)


def symbol(key):
    first, *rest = re.split(r"[._-]", key)
    return first + "".join(part[:1].upper() + part[1:] for part in rest)


def check():
    code = "\n".join(path.read_text() for path in ROOT.rglob("*.swift") if ".build" not in path.parts)
    problems, symbols = [], {}
    for key, entry in load()["strings"].items():
        texts = {}
        for language in ("en", "de"):
            unit = entry.get("localizations", {}).get(language, {})
            # Plural variations have no stringUnit at the top level; their texts are checked as one blob.
            texts[language] = unit.get("stringUnit", {}).get("value") or json.dumps(
                unit.get("variations") or "", ensure_ascii=False)
            if texts[language] == '""':
                problems.append(f"{key}: no text for '{language}'")
            # The shell passed on the letters instead of the character, and that's how people would read it.
            if re.search(r"\\[nu]", texts[language]):
                problems.append(f"{key}: '{language}' contains an escaped character")
            if "'" in texts[language]:
                problems.append(f"{key}: '{language}' contains a straight apostrophe instead of ’")
            if key.endswith(".instead") and len(texts[language]) > LONGEST_INSTEAD:
                problems.append(f"{key}: '{language}' is longer than {LONGEST_INSTEAD} characters")
        placeholders = [sorted(set(PLACEHOLDER.findall(text))) for text in texts.values()]
        if placeholders[0] != placeholders[1]:
            problems.append(f"{key}: placeholders differ between en and de")
        if other := symbols.get(symbol(key)):
            problems.append(f"{key}: same symbol as {other}")
        symbols[symbol(key)] = key
        if not re.search(rf"\.{re.escape(symbol(key))}\b", code):
            problems.append(f"{key}: never used in the code (.{symbol(key)})")
    for problem in problems:
        print(f"::error file={CATALOG.relative_to(ROOT)}::{problem}")
    print(f"{len(load()['strings'])} texts, {len(problems)} problems")
    return 1 if problems else 0


if __name__ == "__main__":
    if len(sys.argv) == 5 and sys.argv[1] == "add":
        add(*sys.argv[2:])
    elif sys.argv[1:] == ["check"]:
        sys.exit(check())
    else:
        sys.exit(__doc__)
