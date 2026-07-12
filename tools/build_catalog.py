"""
build_catalog.py — fetches OECD SDMX structure for EAG education dataflows and
emits js/catalog.js as an ES module.

Usage: python tools/build_catalog.py   (run from the project root)
stdlib only: urllib.request, json, time, re, os, sys, datetime
"""

import json
import time
import urllib.request
import urllib.error
import re
import os
import sys
from datetime import date

# ---------------------------------------------------------------------------
# Dataflow catalogue
# ---------------------------------------------------------------------------
FLOWS = {
    # Attainment & labour-market outcomes (LSO)
    "attainment":        ("DSD_EAG_LSO_EA@DF_LSO_NEAC_DISTR_EA", "1.0"),
    "attainment_field":  ("DSD_EAG_LSO_EA@DF_LSO_NEAC_DISTR_EA_FIELD", "1.0"),
    "attainment_migr":   ("DSD_EAG_LSO_EA@DF_LSO_NEAC_DISTR_EA_MIGR", "1.0"),
    "emp_rate":          ("DSD_EAG_LSO_EA@DF_LSO_NEAC_EMP", "1.0"),
    "emp_rate_field":    ("DSD_EAG_LSO_EA@DF_LSO_NEAC_EMP_FIELD", "1.0"),
    "unemp_rate":        ("DSD_EAG_LSO_EA@DF_LSO_NEAC_UNEMP", "1.0"),
    "lf_rate":           ("DSD_EAG_LSO_EA@DF_LSO_NEAC_LF", "1.0"),
    "inactivity":        ("DSD_EAG_LSO_EA@DF_LSO_NEAC_INAC", "1.0"),
    "neet":              ("DSD_EAG_LSO_EA@DF_LSO_TRANS", "1.0"),
    "earn_rel":          ("DSD_EAG_LSO_EA@DF_LSO_EARN_REL_UPPER", "1.0"),
    "earn_gender":       ("DSD_EAG_LSO_EA@DF_LSO_EARN_REL_MALE", "1.0"),
    "earn_distr":        ("DSD_EAG_LSO_EA@DF_LSO_EARN_DISTR_MEDIAN", "1.0"),
    "earn_field":        ("DSD_EAG_LSO_EA@DF_LSO_EARN_FIELD", "1.0"),
    "earn_native":       ("DSD_EAG_LSO_EA@DF_LSO_EARN_REL_NATIVE", "1.0"),
    "neet_migr":         ("DSD_EAG_LSO_EA@DF_LSO_TRANS_MIGR", "1.0"),
    "unemp_duration":    ("DSD_EAG_LSO_EA@DF_LSO_NEAC_DISTR_DURUNEMP", "1.0"),
    "unemp_field":       ("DSD_EAG_LSO_EA@DF_LSO_NEAC_UNEMP_FIELD", "1.0"),
    # Students / participation (UOE non-fin)
    "enrol_rate":        ("DSD_EAG_UOE_NON_FIN_STUD@DF_UOE_NF_ENRL_RATE", "1.0"),
    "vet_dist":          ("DSD_EAG_UOE_NON_FIN_STUD@DF_UOE_NF_DIST_VET", "1.0"),
    "vet_share":         ("DSD_EAG_UOE_NON_FIN_STUD@DF_UOE_NF_SHARE_VET", "1.0"),
    "field_share":       ("DSD_EAG_UOE_NON_FIN_STUD@DF_UOE_NF_SHARE_FIELD", "1.0"),
    "gender_share":      ("DSD_EAG_UOE_NON_FIN_STUD@DF_UOE_NF_SHARE_GENDER", "1.0"),
    "mobile_share":      ("DSD_EAG_UOE_NON_FIN_STUD@DF_UOE_NF_SHARE_MOB", "1.0"),
    "mobile_origin":     ("DSD_EAG_UOE_NON_FIN_STUD@DF_UOE_NF_SHARE_MOB_ORG", "1.0"),
    "mobile_dest":       ("DSD_EAG_UOE_NON_FIN_STUD@DF_UOE_NF_SHARE_MOB_DEST", "1.0"),
    "grad_field":        ("DSD_EAG_UOE_NON_FIN_STUD@DF_UOE_NF_DIST_FIELD", "1.0"),
    "students_abroad":   ("DSD_EAG_UOE_NON_FIN_STUD@DF_UOE_NF_NAT_MOB", "1.0"),
    "first_time_tert":   ("DSD_EAG_UOE_NON_FIN_STUD@DF_UOE_NF_SHARE_FIRST", "1.0"),
    "ptft_share":        ("DSD_EAG_UOE_NON_FIN_STUD@DF_UOE_NF_SHARE_PT_FT", "1.0"),
    "inst_share":        ("DSD_EAG_UOE_NON_FIN_STUD@DF_UOE_NF_SHARE_INST", "1.0"),
    "repeaters":         ("DSD_EAG_UOE_NON_FIN_STUD@DF_UOE_NF_SHARE_RPTR", "1.0"),
    "mean_age":          ("DSD_EAG_UOE_NON_FIN_STUD@DF_UOE_NF_MEAN_AGE", "1.0"),
    # Raw counts — denominators for derived shares (true VET share of a level;
    # true destination distribution of outbound mobile students)
    "enrol_counts":      ("DSD_EAG_UOE_NON_FIN_STUD@DF_UOE_NF_STUD_TOTALS", "1.0"),
    "mobile_counts":     ("DSD_EAG_UOE_NON_FIN_STUD@DF_UOE_NF_RAW_MOB", "1.0"),
    # Finance (UOE fin)
    "exp_per_student":   ("DSD_EAG_UOE_FIN@DF_UOE_INDIC_FIN_PERSTUD", "3.1"),
    "exp_gdp":           ("DSD_EAG_UOE_FIN@DF_UOE_INDIC_FIN_GDP", "1.0"),
    "fund_source":       ("DSD_EAG_UOE_FIN@DF_UOE_FIN_SOURCE_GV_PR_NDOM", "3.1"),
    "gov_exp_share":     ("DSD_EAG_UOE_FIN@DF_UOE_FIN_INDIC_SHARE_EDU_GOV", "3.1"),
    "exp_staff":         ("DSD_EAG_UOE_FIN@DF_UOE_FIN_NATURE_STAFF", "3.1"),
    "exp_cur_cap":       ("DSD_EAG_UOE_FIN@DF_UOE_FIN_NATURE_CUR_CAP", "3.1"),
    # Teachers / personnel
    "stu_teacher_ratio": ("DSD_EAG_UOE_NON_FIN_PERS@DF_UOE_NF_PERS_STR", "1.0"),
    "class_size":        ("DSD_EAG_UOE_NON_FIN_PERS@DF_UOE_NF_PERS_CLS", "1.0"),
    "teacher_gender":    ("DSD_EAG_UOE_NON_FIN_PERS@DF_UOE_NF_PERS_SEX", "1.0"),
    "teacher_age":       ("DSD_EAG_UOE_NON_FIN_PERS@DF_UOE_NF_PERS_AGE", "1.0"),
    # Salaries
    "sal_statutory":     ("DSD_EAG_SAL_STA@DF_TCH", "2.1"),
    "sal_sta_rel":       ("DSD_EAG_SAL_STA@DF_TCH_REL", "2.1"),
    "sal_sta_change":    ("DSD_EAG_SAL_STA@DF_TCH_CHG", "2.1"),
    "sal_actual":        ("DSD_EAG_SAL_ACT@DF_TCH", "2.1"),
    "sal_act_rel":       ("DSD_EAG_SAL_ACT@DF_TCH_REL", "2.1"),
    "sal_head_sta":      ("DSD_EAG_SAL_STA@DF_SCH", "2.1"),
    "sal_head_act":      ("DSD_EAG_SAL_ACT@DF_SCH", "2.1"),
    "sal_trend_sta":     ("DSD_EAG_SAL_TREND@DF_TCH_STA", "2.1"),
    "sal_trend_act":     ("DSD_EAG_SAL_TREND@DF_TCH_ACT", "2.1"),
    # Working & instruction time
    "teach_time_sta":    ("DSD_EAG_WT@DF_STA_TCH", "2.0"),
    "teach_time_act":    ("DSD_EAG_WT@DF_ACT_TCH", "2.0"),
    "teach_time_trend":  ("DSD_EAG_WT_TREND@DF_ALL", "2.0"),
    "instr_time":        ("DSD_EAG_IT@DF_EAG_IT_ISCED", "1.1"),
    "instr_time_subj":   ("DSD_EAG_IT@DF_EAG_IT_SUBJ_ISCED", "1.1"),
    "school_org":        ("DSD_EAG_IT@DF_EAG_IT_ORG", "1.1"),
}

AGENCY = "OECD.EDU.IMEP"
SDMX_BASE = "https://sdmx.oecd.org/public/rest"
ACCEPT = "application/vnd.sdmx.structure+json"
USER_AGENT = "Mozilla/5.0 (compatible; EAG-dashboard-catalog-builder/1.0)"


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

def get_name(obj):
    """Return English name from SDMX JSON name field (string or dict)."""
    if obj is None:
        return ""
    if isinstance(obj, str):
        return obj
    if isinstance(obj, dict):
        return obj.get("en") or next(iter(obj.values()), "")
    return str(obj)


def parse_codelist_urn(urn):
    """
    Parse a codelist URN like:
      urn:sdmx:org.sdmx.infomodel.codelist.Codelist=OECD:CL_SEX(1.0)
    Returns (agency, cl_id, version).  Any component may be "" if not found.
    """
    m = re.search(r'Codelist=([^:]+):([^(]+)\(([^)]+)\)', urn)
    if m:
        return m.group(1), m.group(2), m.group(3)
    m = re.search(r'Codelist=([^:]+):([^(]+)', urn)
    if m:
        return m.group(1), m.group(2), ""
    # Last-ditch: grab last colon-segment, strip version
    parts = urn.rsplit(':', 1)
    cl_part = parts[-1].split('(')[0] if parts else urn
    return "", cl_part, ""


def fetch_json(url, retries=1):
    """Fetch JSON from URL with Accept header. Retry once on failure."""
    req = urllib.request.Request(url, headers={
        "Accept": ACCEPT,
        "User-Agent": USER_AGENT,
    })
    for attempt in range(retries + 1):
        try:
            with urllib.request.urlopen(req, timeout=60) as resp:
                raw = resp.read()
            return json.loads(raw.decode("utf-8"))
        except Exception as exc:
            if attempt < retries:
                print(f"\n    [retry] {exc} — waiting 10 s …", end=" ", flush=True)
                time.sleep(10)
            else:
                raise


def build_codelist_index(codelists):
    """
    Returns:
      index : { cl_id -> [(agency, version, {code: label}), ...] }
      flat  : { cl_id -> {code: label} }  (first occurrence per id)
    """
    index = {}
    flat  = {}
    for cl in codelists:
        cl_id      = cl.get("id", "")
        cl_agency  = cl.get("agencyID", "")
        cl_version = cl.get("version", "")
        codes_dict = {c["id"]: get_name(c.get("name", c["id"])) for c in cl.get("codes", [])}
        index.setdefault(cl_id, []).append((cl_agency, cl_version, codes_dict))
        if cl_id not in flat:
            flat[cl_id] = codes_dict
    return index, flat


def resolve_codelist(cl_id, cl_agency, cl_version, index, flat):
    """Look up codes preferring exact (agency, version) match, then agency, then first."""
    entries = index.get(cl_id, [])
    if not entries:
        return {}
    # Exact
    for (a, v, codes) in entries:
        if a == cl_agency and v == cl_version:
            return codes
    # Agency-only
    if cl_agency:
        for (a, v, codes) in entries:
            if a == cl_agency:
                return codes
    # First
    return flat.get(cl_id, {})


# ---------------------------------------------------------------------------
# Per-flow processing
# ---------------------------------------------------------------------------

def process_flow(short_key, flow_id, version):
    """
    Fetch structure JSON for one dataflow and return a dict with:
      id, version, name, dims, areas, _area_labels, codes, _fallback
    """
    url = (
        f"{SDMX_BASE}/dataflow/{AGENCY}/{flow_id}/{version}"
        "?references=all"
    )
    print(f"  [{short_key}] {flow_id}/{version} …", end=" ", flush=True)
    data = fetch_json(url)["data"]

    # ---- Dataflow name ----
    dataflows = data.get("dataflows", [])
    flow_name = get_name(dataflows[0].get("name")) if dataflows else flow_id

    # ---- Dimensions (in position order, TIME_PERIOD excluded) ----
    dsc       = data["dataStructures"][0]["dataStructureComponents"]
    raw_dims  = dsc["dimensionList"]["dimensions"]
    raw_dims  = sorted(raw_dims, key=lambda d: d.get("position", 0))
    dims      = [d["id"] for d in raw_dims if d["id"] != "TIME_PERIOD"]

    # ---- Codelist index from this response ----
    cl_index, cl_flat = build_codelist_index(data.get("codelists", []))

    # Map dim_id -> (agency, cl_id, version)
    dim_to_cl = {}
    for d in raw_dims:
        dim_id = d["id"]
        if dim_id == "TIME_PERIOD":
            continue
        enum = (d.get("localRepresentation") or {}).get("enumeration")
        if enum:
            ag, cl_id, ver = parse_codelist_urn(enum)
        else:
            ag, cl_id, ver = "", dim_id, ""
        dim_to_cl[dim_id] = (ag, cl_id, ver)

    # ---- Content constraints ----
    constraints  = data.get("contentConstraints", [])
    fallback_used = not bool(constraints)
    dim_constraint = {}   # dim_id -> [code, ...]

    if not fallback_used:
        cube_regions    = constraints[0].get("cubeRegions", [])
        key_values_list = cube_regions[0].get("keyValues", []) if cube_regions else []
        for kv in key_values_list:
            kv_id   = kv["id"]
            kv_vals = [v for v in kv.get("values", []) if v]
            if kv_id == "TIME_PERIOD" or not kv_vals:
                continue
            dim_constraint[kv_id] = kv_vals

    # ---- Resolve each dimension ----
    areas       = []
    area_labels = {}
    codes       = {}

    for dim_id in dims:
        ag, cl_id, ver = dim_to_cl.get(dim_id, ("", dim_id, ""))
        full_codes     = resolve_codelist(cl_id, ag, ver, cl_index, cl_flat)

        if not fallback_used and dim_id in dim_constraint:
            present = dim_constraint[dim_id]
        else:
            # Dimension not in constraint OR full fallback → use all codelist codes
            present = list(full_codes.keys())

        label_map = {c: full_codes.get(c, c) for c in present}

        if dim_id == "REF_AREA":
            areas       = sorted(present)
            area_labels = label_map
        else:
            codes[dim_id] = label_map

    print(f"OK  dims={dims}")

    return {
        "id":            flow_id,
        "version":       version,
        "name":          flow_name,
        "dims":          dims,
        "areas":         areas,
        "_area_labels":  area_labels,
        "codes":         codes,
        "_fallback":     fallback_used,
    }


# ---------------------------------------------------------------------------
# Sanity checks
# ---------------------------------------------------------------------------

def assert_flow(short_key, entry):
    assert len(entry["dims"]) >= 1,        f"{short_key}: no dimensions found"
    assert "REF_AREA" in entry["dims"],    f"{short_key}: REF_AREA missing from dims"
    assert len(entry["areas"]) > 0,        f"{short_key}: areas list is empty"
    for d in entry["dims"]:
        if d != "REF_AREA":
            assert d in entry["codes"],    f"{short_key}: dim '{d}' missing from codes"


# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------

def main():
    project_root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    out_path     = os.path.join(project_root, "js", "catalog.js")
    os.makedirs(os.path.join(project_root, "js"), exist_ok=True)

    results       = {}   # short_key -> entry dict
    fallback_keys = []
    failed_keys   = []

    print(f"Building catalogue for {len(FLOWS)} flows …\n")

    for short_key, (flow_id, version) in FLOWS.items():
        try:
            entry = process_flow(short_key, flow_id, version)
            results[short_key] = entry
            if entry["_fallback"]:
                fallback_keys.append(short_key)
        except Exception as exc:
            print(f"\n  FAILED: {exc}")
            failed_keys.append((short_key, str(exc)))
        time.sleep(0.4)

    print(f"\nResults: {len(results)} succeeded, {len(failed_keys)} failed.")

    if failed_keys:
        print("FAILED flows:")
        for k, e in failed_keys:
            print(f"  {k}: {e}")

    if fallback_keys:
        print(f"Fallback (no contentConstraints) used for: {fallback_keys}")

    # ---- Sanity assertions ----
    print("\nRunning sanity assertions …")
    for short_key, entry in results.items():
        assert_flow(short_key, entry)
    print("All assertions passed.")

    # ---- Merge REF_AREA names across all flows ----
    area_names = {}
    for entry in results.values():
        for code, label in entry["_area_labels"].items():
            # Accept first non-trivial label (i.e. not just the bare code)
            if code not in area_names or area_names[code] == code:
                area_names[code] = label
    area_names = dict(sorted(area_names.items()))

    # ---- Build clean output dict ----
    out_flows = {}
    for short_key, entry in results.items():
        out_flows[short_key] = {
            "id":      entry["id"],
            "version": entry["version"],
            "name":    entry["name"],
            "dims":    entry["dims"],
            "areas":   entry["areas"],
            "codes":   entry["codes"],
        }

    # ---- Write catalog.js ----
    today = date.today().isoformat()

    js_parts = [
        f"// AUTO-GENERATED by tools/build_catalog.py on {today}. Do not edit by hand.",
        f'export const SDMX_BASE = {json.dumps(SDMX_BASE)};',
        f'export const AGENCY = {json.dumps(AGENCY)};',
        "",
        "// Merged REF_AREA code -> English label across all flows",
        "export const AREA_NAMES = "
            + json.dumps(area_names, ensure_ascii=False, indent=1)
            + ";",
        "",
        "export const FLOWS = "
            + json.dumps(out_flows, ensure_ascii=False, indent=1)
            + ";",
        "",   # trailing newline
    ]
    content = "\n".join(js_parts)

    with open(out_path, "w", encoding="utf-8", newline="\n") as f:
        f.write(content)

    size_bytes = os.path.getsize(out_path)
    print(f"\nWrote: {out_path}")
    print(f"  File size : {size_bytes:,} bytes  ({size_bytes / 1024:.1f} KB)")
    print(f"  Flows     : {len(out_flows)}")

    if "attainment" in out_flows:
        print(f"\n  attainment dims : {out_flows['attainment']['dims']}")

    # ---- JSON round-trip verification ----
    print("\nVerifying JSON round-trip …")
    for short_key, entry in out_flows.items():
        rt = json.loads(json.dumps(entry, ensure_ascii=False))
        assert rt["dims"]  == entry["dims"],  f"{short_key}: dims round-trip mismatch"
        assert rt["areas"] == entry["areas"], f"{short_key}: areas round-trip mismatch"
    print("JSON round-trip OK for all flows.")

    if failed_keys:
        print(f"\nWARNING: {len(failed_keys)} flow(s) FAILED and are absent from catalog.js")
        sys.exit(1)
    else:
        print("\nAll done — catalog.js is complete.")


if __name__ == "__main__":
    main()
