#!/usr/bin/env python3
"""Offline audit of the R page modules: validate every fetch_data() call's flow key
and any literal dimension codes against data/catalog.json. No network. Mirrors the
spirit of ../../archive/js-edition/tools/audit_pages.py for the R port.

Catches: typo'd flow keys, codes that don't exist in a flow, and DIM names that aren't
dims of the flow. Skips codes given as R variables (e.g. AGE = age) — can't resolve those
statically. REF_AREA values are checked against the flow's areas.
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
FLOWS = json.load(open(ROOT / "data" / "catalog.json", encoding="utf-8"))["FLOWS"]

# fetch_data("flow", list( ... ) ...) — grab flow key + the list(...) filter block.
CALL = re.compile(r'fetch_data\(\s*"([A-Za-z0-9_]+)"\s*,\s*list\((.*?)\)\s*(?:,|\))', re.S)
# DIM = "CODE"  or  DIM = c("A", "B", ...)   (only literal strings are checked)
PAIR = re.compile(r'([A-Z_]+)\s*=\s*(c\([^)]*\)|"[^"]*")')

problems = []
calls = 0

for f in sorted((ROOT / "R" / "pages").glob("*.R")):
    text = f.read_text(encoding="utf-8")
    for m in CALL.finditer(text):
        calls += 1
        flow, filt = m.group(1), m.group(2)
        line = text[: m.start()].count("\n") + 1
        where = f"{f.name}:{line}"
        if flow not in FLOWS:
            problems.append(f"{where}  UNKNOWN FLOW '{flow}'")
            continue
        fmeta = FLOWS[flow]
        dims = set(fmeta["dims"])
        for dim, raw in PAIR.findall(filt):
            if dim not in dims:
                problems.append(f"{where}  flow '{flow}' has no dim '{dim}'")
                continue
            codes = [c.strip().strip('"') for c in re.findall(r'"([^"]*)"', raw)]
            allowed = set(fmeta["areas"]) if dim == "REF_AREA" else set(fmeta.get("codes", {}).get(dim, {}))
            # some code vars are also plain strings we injected; only flag clear literals
            for code in codes:
                if code and code not in allowed:
                    problems.append(f"{where}  flow '{flow}' dim '{dim}': code '{code}' not in catalog")

print(f"Scanned {calls} fetch_data() calls across R/pages/*.R")
if not problems:
    print("AUDIT CLEAN — every flow key, dim and literal code resolves against the catalog.")
else:
    print(f"{len(problems)} issue(s):")
    for p in problems:
        print("  -", p)
    sys.exit(1)
