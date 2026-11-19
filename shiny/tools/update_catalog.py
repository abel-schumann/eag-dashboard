#!/usr/bin/env python3
"""Resolve OECD's latest dataflow versions and regenerate their complete structures.

Uses the same public SDMX service as Data Explorer. Never changes an existing
catalog unless every requested flow has valid metadata. Run with --check to
detect version drift without writing; --refresh also refreshes unchanged versions.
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
    constraints = data.get("contentConstraints", [])
    # A response scoped to one flow must have one actual content constraint.
    actual = [c for c in constraints if c.get("type", "Actual").lower() == "actual"]
    if len(actual) != 1:
        raise ValueError(f"Expected one actual content constraint for {flow_id}")
    regions = actual[0].get("cubeRegions", [])
    if len(regions) != 1 or regions[0].get("isIncluded", True) is not True:
        raise ValueError(f"Unsupported content constraint for {flow_id}")
    present = {k["id"]: k["values"] for k in regions[0]["keyValues"] if "values" in k}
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


def update(catalog, client, refresh=False):
    base, agency = catalog["SDMX_BASE"], catalog["AGENCY"]
    listing = client.get(f"{base}/dataflow/{agency}/all/latest?references=none")
    latest = {f["id"]: f for f in listing["dataflows"] if f["agencyID"] == agency}
    changes = []
    for key, old in list(catalog["FLOWS"].items()):
        if old["id"] not in latest:
            raise ValueError(f"Published dataflow disappeared: {key}")
        version = latest[old["id"]]["version"]
        if not re.fullmatch(r"\d+(?:\.\d+)+", version):
            raise ValueError(f"Unexpected version: {version}")
        if old["version"] != version:
            changes.append(dict(flow=key, previous=old["version"], latest=version))
        if refresh or old["version"] != version:
            print(f"Refreshing {key}: {old['version']} -> {version}", flush=True)
            data = client.get(f"{base}/dataflow/{agency}/{old['id']}/{version}?references=all")
            entry, areas = parse_structure(data, old["id"], version, agency)
            catalog["FLOWS"][key] = entry
            catalog["AREA_NAMES"].update(areas)
    return changes


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--refresh", action="store_true")
    parser.add_argument("--catalog", type=Path, default=APP / "data/catalog.json")
    args = parser.parse_args()
    catalog = json.loads(args.catalog.read_text(encoding="utf-8"))
    changes = update(catalog, Client(), refresh=args.refresh)
    print(json.dumps({"checked": len(catalog["FLOWS"]), "version_changes": changes}, indent=2))
    if args.check:
        raise SystemExit(1 if changes else 0)
    body = json.dumps(catalog, ensure_ascii=False, indent=1) + "\n"
    if body != args.catalog.read_text(encoding="utf-8"):
        tmp = args.catalog.with_suffix(".json.tmp")
        tmp.write_text(body, encoding="utf-8")
        os.replace(tmp, args.catalog)


if __name__ == "__main__":
    main()
