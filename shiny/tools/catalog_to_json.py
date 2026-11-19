#!/usr/bin/env python3
"""Convert the auto-generated js/catalog.js ES-module into shiny/data/catalog.json.

catalog.js exports four values: SDMX_BASE, AGENCY (strings) and AREA_NAMES, FLOWS
(object literals written as valid JSON — double-quoted keys/strings, no trailing
commas, no comments *inside* the braces). We locate each `export const NAME = <value>;`
and parse the value with json.loads (brace/bracket-matched for the objects).
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "archive" / "js-edition" / "js" / "catalog.js"
OUT = ROOT / "shiny" / "data" / "catalog.json"


def extract_value(text, start):
    """Given index at the start of a JSON value (string or object), return (value, end)."""
    # skip whitespace
    while text[start] in " \t\r\n":
        start += 1
    ch = text[start]
    if ch == '"':
        # string literal
        i = start + 1
        while True:
            if text[i] == "\\":
                i += 2
                continue
            if text[i] == '"':
                return json.loads(text[start:i + 1]), i + 1
            i += 1
    if ch in "{[":
        close = "}" if ch == "{" else "]"
        depth = 0
        i = start
        in_str = False
        while i < len(text):
            c = text[i]
            if in_str:
                if c == "\\":
                    i += 2
                    continue
                if c == '"':
                    in_str = False
            else:
                if c == '"':
                    in_str = True
                elif c in "{[":
                    depth += 1
                elif c in "}]":
                    depth -= 1
                    if depth == 0:
                        return json.loads(text[start:i + 1]), i + 1
            i += 1
    raise ValueError(f"Unrecognised value at index {start}: {text[start:start+40]!r}")


def main():
    if "--import-archive" not in sys.argv:
        sys.exit("Legacy importer: use update_catalog.py to refresh OECD metadata. Pass --import-archive only to restore the archived catalog.")
    text = SRC.read_text(encoding="utf-8")
    out = {}
    for name in ("SDMX_BASE", "AGENCY", "AREA_NAMES", "FLOWS"):
        m = re.search(rf"export const {name}\s*=\s*", text)
        if not m:
            sys.exit(f"could not find export: {name}")
        value, _ = extract_value(text, m.end())
        out[name] = value

    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps(out, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"wrote {OUT}")
    print(f"  AREA_NAMES: {len(out['AREA_NAMES'])} areas")
    print(f"  FLOWS: {len(out['FLOWS'])} flows")


if __name__ == "__main__":
    main()
