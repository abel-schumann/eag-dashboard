"""
build_chat_catalog.py — builds the FULL education-data catalogue for the chat data-finder.

Unlike build_catalog.py (curated subset for the dashboard pages), this discovers EVERY
dataflow of the education agencies (OECD.EDU.IMEP = Education at a Glance database,
OECD.EDU.ECS = TALIS survey) and writes v3/data/chat_catalog.json with, per flow:
ordered dims, per-dim allowed codes + labels (from content constraints), areas, names.

Usage: python tools/build_chat_catalog.py   (from the project root; takes several minutes)
"""
import json
import os
import re
import sys
import time
import urllib.request
import xml.etree.ElementTree as ET
from datetime import date

from build_catalog import process_flow, SDMX_BASE, USER_AGENT

AGENCIES = ["OECD.EDU.IMEP", "OECD.EDU.ECS"]
OUT_PATH = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
                        "v3", "data", "chat_catalog.json")

SNS = "{http://www.sdmx.org/resources/sdmxml/schemas/v2_1/structure}"
CNS = "{http://www.sdmx.org/resources/sdmxml/schemas/v2_1/common}"
XML = "{http://www.w3.org/XML/1998/namespace}"

# Broad, deterministic topic buckets keyed on DSD prefix (used by the bot's
# "what's available" browser).
TOPIC_RULES = [
    ("DSD_EAG_LSO_EA@DF_LSO_EARN",  "Earnings & returns to education"),
    ("DSD_EAG_LSO_EA@DF_LSO_TRANS", "Transition from school to work (NEET)"),
    ("DSD_EAG_LSO_EA",              "Educational attainment & labour market"),
    ("DSD_EAG_UOE_NON_FIN_STUD",    "Students: enrolment, entry, graduation & mobility"),
    ("DSD_EAG_UOE_NON_FIN_PERS",    "Teachers & school staff (counts, ratios, class size)"),
    ("DSD_EAG_UOE_FIN",             "Education finance & expenditure"),
    ("DSD_EAG_SUBNAT",              "Subnational education finance"),
    ("DSD_EAG_SAL",                 "Teacher & school-head salaries"),
    ("DSD_EAG_WT",                  "Teaching & working time"),
    ("DSD_EAG_IT",                  "Instruction time & school organisation"),
    ("DSD_TALIS_PQ",                "TALIS survey: school principals"),
    ("DSD_TALIS",                   "TALIS survey: teachers"),
]


def topic_for(flow_id):
    for prefix, topic in TOPIC_RULES:
        if flow_id.startswith(prefix):
            return topic
    return "Other education data"


def discover_flows(agency):
    """Return [(flow_id, version, name)] for every dataflow of an agency."""
    url = f"{SDMX_BASE}/dataflow/{agency}"
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(req, timeout=120) as resp:
        root = ET.fromstring(resp.read())
    out = []
    for f in root.iter(SNS + "Dataflow"):
        if f.get("agencyID") != agency:
            continue
        name = ""
        for nm in f.findall(CNS + "Name"):
            if nm.get(XML + "lang") == "en":
                name = nm.text or ""
        out.append((f.get("id"), f.get("version"), name))
    return out


def main():
    flows_out, failed = {}, []
    for agency in AGENCIES:
        discovered = discover_flows(agency)
        print(f"{agency}: {len(discovered)} dataflows")
        # monkey-patch the module-level agency used by process_flow's URL
        import build_catalog
        build_catalog.AGENCY = agency
        for i, (fid, ver, name) in enumerate(discovered):
            for attempt in range(3):
                try:
                    entry = process_flow(fid, fid, ver)
                    flows_out[fid] = {
                        "agency":  agency,
                        "id":      fid,
                        "version": ver,
                        "name":    name or entry["name"],
                        "topic":   topic_for(fid),
                        "dims":    entry["dims"],
                        "areas":   entry["areas"],
                        "codes":   entry["codes"],
                    }
                    break
                except Exception as exc:
                    msg = str(exc)
                    if "429" in msg and attempt < 2:
                        print(f"    429 — backing off 90 s ({fid})")
                        time.sleep(90)
                        continue
                    print(f"  FAILED {fid}: {exc}")
                    failed.append((fid, msg))
                    break
            time.sleep(0.6)

    # merged area labels across all flows (for country-name matching in the bot)
    area_names = {}
    import build_catalog
    # process_flow stores labels under _area_labels; re-derive from stored entries is
    # not possible here, so collect from a second pass over flows_out is skipped —
    # the dashboard's AREA_NAMES already covers display; the bot ships its own merge:
    print(f"\n{len(flows_out)} flows OK, {len(failed)} failed")

    os.makedirs(os.path.dirname(OUT_PATH), exist_ok=True)
    payload = {
        "generated": date.today().isoformat(),
        "agencies": AGENCIES,
        "flows": flows_out,
        "failed": [f for f, _ in failed],
    }
    with open(OUT_PATH, "w", encoding="utf-8") as f:
        json.dump(payload, f, ensure_ascii=False, separators=(",", ":"))
    size = os.path.getsize(OUT_PATH)
    print(f"Wrote {OUT_PATH}  ({size/1024:.0f} KB)")
    if failed:
        sys.exit(1)


if __name__ == "__main__":
    main()
