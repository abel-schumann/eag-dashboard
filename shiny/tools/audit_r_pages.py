#!/usr/bin/env python3
"""Offline audit of the R page modules: validate every fetch_data() call's flow key
and any literal dimension codes against data/catalog.json. No network.

Catches: typo'd flow keys, codes that don't exist in a flow, DIM names that aren't
dims of the flow, and multi-code dimensions a query leaves unpinned. An unpinned
multi-code dim is a wildcard: the API returns one row per code and a chart that shows
one value per country then picks one arbitrarily. Deliberate wildcards (a chart that
splits by that dimension) must be declared in a comment within the three lines above
the call:   # audit-wildcard: ORIGIN (one bar per origin country)

Codes given as R variables (e.g. AGE = age) count as pinned but cannot be resolved
statically. Calls whose flow or filters are variables (e.g. the profile's indicator
table) are not scanned. REF_AREA values are checked against the flow's areas.
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
FLOWS = json.load(open(ROOT / "data" / "catalog.json", encoding="utf-8"))["FLOWS"]

# Dimensions build_key() pins by default when a query leaves them out (R/sdmx.R).
SDMX_R = (ROOT / "R" / "sdmx.R").read_text(encoding="utf-8")
DEFAULTS = set(re.findall(r"([A-Z_]+)\s*=", re.search(r"DIM_DEFAULTS <- list\((.*?)\)", SDMX_R).group(1)))

CALL = re.compile(r'fetch_data\(\s*"([A-Za-z0-9_]+)"\s*,\s*list\(')
# DIM = "CODE"  or  DIM = c("A", "B", ...)   (only literal strings are checked)
PAIR = re.compile(r'([A-Z][A-Z0-9_]*)\s*=\s*(c\([^)]*\)|"[^"]*")')
KEY = re.compile(r'\b([A-Z][A-Z0-9_]*)\s*=(?!=)')
WILDCARD = re.compile(r'#\s*audit-wildcard:\s*([A-Z0-9_ ,]+)')


def filter_block(text, start):
    """Return the text inside list( ... ) starting at `start`, honouring nested parens."""
    depth, i = 1, start
    while depth and i < len(text):
        depth += {"(": 1, ")": -1}.get(text[i], 0)
        i += 1
    return text[start:i - 1]


problems = []
calls = 0

for f in sorted((ROOT / "R" / "pages").glob("*.R")):
    text = f.read_text(encoding="utf-8")
    lines = text.splitlines()
    for m in CALL.finditer(text):
        calls += 1
        flow, filt = m.group(1), filter_block(text, m.end())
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
            for code in codes:
                if code and code not in allowed:
                    problems.append(f"{where}  flow '{flow}' dim '{dim}': code '{code}' not in catalog")
        pinned = set(KEY.findall(filt)) | DEFAULTS
        declared = set()
        for prior in lines[max(0, line - 4): line]:
            for group in WILDCARD.findall(prior):
                declared |= {d.strip() for d in re.split(r"[ ,]+", group) if d.strip()}
        for dim, codes in fmeta.get("codes", {}).items():
            if len(codes) > 1 and dim not in pinned and dim not in declared:
                problems.append(f"{where}  flow '{flow}' leaves multi-code dim '{dim}' unpinned "
                                f"({len(codes)} codes); pin it or declare '# audit-wildcard: {dim}'")
        for dim in declared - dims:
            problems.append(f"{where}  audit-wildcard names '{dim}', which is not a dim of '{flow}'")

print(f"Scanned {calls} fetch_data() calls across R/pages/*.R")
if not problems:
    print("AUDIT CLEAN — every flow key, dim and literal code resolves against the catalog, "
          "and every multi-code dim is pinned or declared.")
else:
    print(f"{len(problems)} issue(s):")
    for p in problems:
        print("  -", p)
    sys.exit(1)
