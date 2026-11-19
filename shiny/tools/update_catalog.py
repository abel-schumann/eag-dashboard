#!/usr/bin/env python3
"""Resolve OECD's latest dataflow versions and regenerate their complete structures.

Uses the same public SDMX service as Data Explorer. Never changes an existing
catalog unless every requested flow has valid metadata. Run with --check to
detect version drift without writing; --refresh also refreshes unchanged versions.

Version changes that alter a flow's shape (dimension order, a single-code dimension
gaining codes, codes disappearing) are held on the current version until reviewed and
passed with --accept. A flow entry with "pinned_version" never moves; add one (plus a
"pin_reason") when OECD's latest version no longer carries what a page needs.
"""
import argparse
import json
import os
from pathlib import Path
import re
import time
import urllib.error
import urllib.request

APP = Path(__file__).resolve().parents[1]


class Client:
    def __init__(self):
        self.last = 0

    def get(self, url):
        for attempt in range(4):
            time.sleep(max(0, self.last + 2.2 - time.monotonic()))
            self.last = time.monotonic()
            request = urllib.request.Request(url, headers={
                "Accept": "application/vnd.sdmx.structure+json",
                "User-Agent": "Mozilla/5.0 (EAG dashboard metadata refresh)"})
            try:
                with urllib.request.urlopen(request, timeout=120) as response:
                    return json.load(response)["data"]
            except urllib.error.HTTPError as error:
                if error.code not in (429, 500, 502, 503, 504) or attempt == 3:
                    raise
                time.sleep(max(90, int(error.headers.get("Retry-After", "90"))))


def parse_structure(data, flow_id, version, agency):
    flows = [f for f in data["dataflows"] if f["id"] == flow_id and
             f["version"] == version and f["agencyID"] == agency]
    if len(flows) != 1:
        raise ValueError(f"Ambiguous metadata for {flow_id}/{version}")
    flow = flows[0]
    structures = [s for s in data["dataStructures"] if
                  flow["structure"].endswith(f"={s['agencyID']}:{s['id']}({s['version']})")]
    if len(structures) != 1:
        raise ValueError(f"Missing exact DSD for {flow_id}")
    raw_dims = sorted(structures[0]["dataStructureComponents"]["dimensionList"]["dimensions"],
                      key=lambda d: d["position"])
    codelists = {f"{c['agencyID']}:{c['id']}({c['version']})": c for c in data["codelists"]}
    # SDMX-JSON 1.0 calls these contentConstraints (type, isIncluded, string values);
    # SDMX-JSON 2.0, which OECD serves since late 2026, calls them dataConstraints
    # (role, include, {"value": code} objects). Accept both.
    constraints = data.get("contentConstraints") or data.get("dataConstraints") or []
    # A response scoped to one flow must have one actual content constraint.
    actual = [c for c in constraints
              if (c.get("type") or c.get("role") or "Actual").lower() == "actual"]
    if len(actual) != 1:
        raise ValueError(f"Expected one actual content constraint for {flow_id}")
    regions = actual[0].get("cubeRegions", [])
    if len(regions) != 1 or regions[0].get("isIncluded", regions[0].get("include", True)) is not True:
        raise ValueError(f"Unsupported content constraint for {flow_id}")
    present = {k["id"]: [v["value"] if isinstance(v, dict) else v for v in k["values"]]
               for k in regions[0]["keyValues"] if "values" in k}
    dims, codes, labels = [], {}, {}
    for dim in raw_dims:
        name = dim["id"]
        if name == "TIME_PERIOD":
            continue
        dims.append(name)
        urn = dim["localRepresentation"]["enumeration"]
        cl = codelists[urn.split("=", 1)[1]]
        all_codes = {c["id"]: c.get("names", {}).get("en", c.get("name", c["id"]))
                     for c in cl["codes"]}
        selected = present.get(name, list(all_codes))
        if not selected or any(c not in all_codes for c in selected):
            raise ValueError(f"Missing codes for {flow_id}/{name}")
        mapping = {c: all_codes[c] for c in selected}
        if name == "REF_AREA":
            labels = mapping
        else:
            codes[name] = mapping
    if not labels:
        raise ValueError(f"No reporting areas for {flow_id}")
    return dict(id=flow_id, version=version,
                name=flow.get("names", {}).get("en", flow.get("name", flow_id)),
                dims=dims, areas=sorted(labels), codes=codes), labels


def shape_changes(old, new):
    """Differences between versions that can silently change what an existing query
    returns. Reporting areas are excluded: pages fetch every area and filter in R."""
    problems = []
    if old.get("dims") != new["dims"]:
        problems.append("dimension order changed")
    for dim, codes in new["codes"].items():
        before = set(old.get("codes", {}).get(dim, {}))
        if len(before) == 1 and len(codes) > 1:
            problems.append(f"{dim} gained codes {sorted(set(codes) - before)}; "
                            "queries that relied on the single code would now mix them")
        lost = before - set(codes)
        if lost:
            problems.append(f"{dim} lost {len(lost)} of {len(before)} codes "
                            f"(e.g. {', '.join(sorted(lost)[:5])})")
    return problems


def apply_pins(catalog, source):
    """Make `catalog`'s version pins match `source` (the catalog bundled with the
    code). The worker starts from the published generation's catalog, so without
    this a pin added or removed in the code would never reach a running deployment."""
    for key, flow in catalog["FLOWS"].items():
        src = source.get("FLOWS", {}).get(key, {})
        for field in ("pinned_version", "pin_reason"):
            if field in src:
                flow[field] = src[field]
            else:
                flow.pop(field, None)


def update(catalog, client, refresh=False, accept=()):
    """Move flows to OECD's latest versions. A flow with `pinned_version` stays on that
    version. A version change that alters the flow's shape (see shape_changes) is held
    on the current version and reported unless its key is in `accept`; held updates are
    recorded in catalog["HELD_UPDATES"] so the worker can surface them."""
    base, agency = catalog["SDMX_BASE"], catalog["AGENCY"]
    listing = client.get(f"{base}/dataflow/{agency}/all/latest?references=none")
    latest = {f["id"]: f for f in listing["dataflows"] if f["agencyID"] == agency}
    changes, held = [], []
    for key, old in list(catalog["FLOWS"].items()):
        if old["id"] not in latest:
            raise ValueError(f"Published dataflow disappeared: {key}")
        newest = latest[old["id"]]["version"]
        pinned = old.get("pinned_version")
        version = pinned or newest
        if not re.fullmatch(r"\d+(?:\.\d+)+", version):
            raise ValueError(f"Unexpected version: {version}")
        if pinned and newest != pinned:
            held.append(dict(flow=key, current=pinned, latest=newest,
                             reasons=[f"pinned: {old.get('pin_reason', 'no reason recorded')}"]))
        if not (refresh or old["version"] != version):
            continue
        print(f"Refreshing {key}: {old['version']} -> {version}", flush=True)
        data = client.get(f"{base}/dataflow/{agency}/{old['id']}/{version}?references=all")
        entry, areas = parse_structure(data, old["id"], version, agency)
        if old["version"] != version:
            # Moving to a pinned version is itself the reviewed decision; never hold it.
            problems = [] if pinned else shape_changes(old, entry)
            if problems and key not in accept:
                print(f"Holding {key} on {old['version']}: " + "; ".join(problems), flush=True)
                held.append(dict(flow=key, current=old["version"], latest=version, reasons=problems))
                continue
            changes.append(dict(flow=key, previous=old["version"], latest=version))
        for field in ("pinned_version", "pin_reason"):
            if field in old:
                entry[field] = old[field]
        catalog["FLOWS"][key] = entry
        catalog["AREA_NAMES"].update(areas)
    catalog["HELD_UPDATES"] = held
    return changes, held


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--refresh", action="store_true")
    parser.add_argument("--catalog", type=Path, default=APP / "data/catalog.json")
    parser.add_argument("--accept", nargs="*", default=[], metavar="FLOW_KEY",
                        help="apply these flows' version changes even if their shape changed "
                             "(after checking every page query that uses them)")
    parser.add_argument("--pins-from", type=Path, default=None, metavar="CATALOG",
                        help="take pinned_version/pin_reason from this catalog (the worker "
                             "passes the bundled data/catalog.json)")
    args = parser.parse_args()
    catalog = json.loads(args.catalog.read_text(encoding="utf-8"))
    if args.pins_from:
        apply_pins(catalog, json.loads(args.pins_from.read_text(encoding="utf-8")))
    changes, held = update(catalog, Client(), refresh=args.refresh, accept=set(args.accept))
    print(json.dumps({"checked": len(catalog["FLOWS"]), "version_changes": changes,
                      "held_updates": held}, indent=2))
    if args.check:
        raise SystemExit(1 if changes or held else 0)
    body = json.dumps(catalog, ensure_ascii=False, indent=1) + "\n"
    if body != args.catalog.read_text(encoding="utf-8"):
        tmp = args.catalog.with_suffix(".json.tmp")
        tmp.write_text(body, encoding="utf-8")
        os.replace(tmp, args.catalog)


if __name__ == "__main__":
    main()
